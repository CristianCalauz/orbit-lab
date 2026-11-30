type setup = { noise_ppm : int; visits : int; seed : int }

let max_seed = 999_999
let default = { noise_ppm = 3000; visits = 16; seed = 1 }

let make ~noise_ppm ~visits ~seed =
  if List.mem noise_ppm [ 0; 300; 1000; 3000 ]
     && List.mem visits [ 1; 4; 16 ] && seed >= 1 && seed <= max_seed
  then Some { noise_ppm; visits; seed }
  else None

let next_sample setup = { setup with seed = (setup.seed mod max_seed) + 1 }

type depth_fit =
  { depth_ppm : float; standard_error_ppm : float; fitted_flux : float array }

type depth_comparison = { first_depth : depth_fit; average_depth : depth_fit }

type result =
  { first : float array
  ; average : float array
  ; first_rms_ppm : float
  ; average_rms_ppm : float
  ; expected_rms_ppm : float
  ; depths : depth_comparison option
  }

(* Use a fixed integer generator so saved seeds reproduce the same visits in
   native OCaml and the browser. Box–Muller turns two uniforms into one draw. *)
let gaussian seed =
  let state = ref (Int64.of_int seed) in
  let uniform () =
    state := Int64.rem (Int64.mul !state 48271L) 2147483647L;
    Int64.to_float !state /. 2147483647.
  in
  fun () ->
    let u = uniform () in
    let v = uniform () in
    sqrt (-2. *. log u) *. cos (2. *. Float.pi *. v)

let compare_depths ~ideal ~first ~average ~sigma_ppm ~expected_rms_ppm =
  let peak = Array.fold_left (fun peak flux -> max peak (1. -. flux)) 0. ideal in
  if peak = 0. then None
  else
    let count = float_of_int (Array.length ideal) in
    let mean values = Array.fold_left ( +. ) 0. values /. count in
    let shape = Array.map (fun flux -> (1. -. flux) /. peak) ideal in
    let mean_shape = mean shape in
    let centered = Array.map (fun weight -> weight -. mean_shape) shape in
    let power = Array.fold_left (fun sum weight -> sum +. weight *. weight) 0. centered in
    if power = 0. then None
    else
      let fit samples noise_ppm =
        let mean_flux = mean samples in
        let cross = ref 0. in
        Array.iteri (fun index weight ->
          cross := !cross +. weight *. (mean_flux -. samples.(index))) centered;
        let depth = !cross /. power in
        let baseline = mean_flux +. depth *. mean_shape in
        { depth_ppm = 1e6 *. depth
        ; standard_error_ppm = noise_ppm /. sqrt power
        ; fitted_flux = Array.map (fun weight -> baseline -. depth *. weight) shape }
      in
      Some { first_depth = fit first sigma_ppm; average_depth = fit average expected_rms_ppm }

let observe setup ~flux =
  let count = Array.length flux in
  let sigma_ppm = float_of_int setup.noise_ppm and visits = float_of_int setup.visits in
  let first = Array.copy flux and noise_sum = Array.make count 0. in
  if setup.noise_ppm > 0 then (
    let draw = gaussian setup.seed in
    for visit = 1 to setup.visits do
      Array.iteri (fun index ideal ->
        let noise = sigma_ppm *. 1e-6 *. draw () in
        if visit = 1 then first.(index) <- ideal +. noise;
        noise_sum.(index) <- noise_sum.(index) +. noise) flux
    done);
  let average = Array.mapi (fun index ideal -> ideal +. noise_sum.(index) /. visits) flux in
  let rms_ppm measured =
    let sum = ref 0. in
    Array.iteri (fun index value ->
      let error = value -. flux.(index) in
      sum := !sum +. error *. error) measured;
    1e6 *. sqrt (!sum /. float_of_int (max 1 count))
  in
  let expected_rms_ppm = sigma_ppm /. sqrt visits in
  let depths = compare_depths ~ideal:flux ~first ~average ~sigma_ppm ~expected_rms_ppm in
  { first; average; first_rms_ppm = rms_ppm first; average_rms_ppm = rms_ppm average
  ; expected_rms_ppm; depths }
