type noise_model = Independent | Correlated
type coverage_target = Depth | Midpoint
type coverage_level = One_sigma | Ninety | Ninety_five

type setup =
  { noise_ppm : int; visits : int; seed : int; timing_offset : int option
  ; noise_model : noise_model; fit_noise_model : noise_model option
  ; coverage_target : coverage_target; coverage_level : coverage_level; coverage_trials : int }

let max_seed = 999_999
let default =
  { noise_ppm = 3000; visits = 16; seed = 1; timing_offset = None
  ; noise_model = Independent; fit_noise_model = None
  ; coverage_target = Depth; coverage_level = One_sigma; coverage_trials = 128 }
let timing_limit = 40

let noise_model_key = function Independent -> "independent" | Correlated -> "correlated"
let noise_model_of_key = function
  | "independent" -> Some Independent | "correlated" -> Some Correlated | _ -> None

let correlation = function Independent -> 0. | Correlated -> 0.9
let with_noise_model noise_model setup = { setup with noise_model }
let with_fit_noise_model fit_noise_model setup = { setup with fit_noise_model }
let assumed_noise_model setup = Option.value setup.fit_noise_model ~default:setup.noise_model
let coverage_target_key = function Depth -> "depth" | Midpoint -> "timing"
let coverage_target_of_key = function "timing" -> Midpoint | _ -> Depth
let with_coverage_target coverage_target setup = { setup with coverage_target }
let coverage_level_key = function One_sigma -> "68.3" | Ninety -> "90" | Ninety_five -> "95"
let coverage_level_of_key = function "90" -> Ninety | "95" -> Ninety_five | _ -> One_sigma
let with_coverage_level coverage_level setup = { setup with coverage_level }
let with_coverage_trials trials setup =
  { setup with coverage_trials = if trials = 512 then trials else default.coverage_trials }

(* Two-sided standard normal quantiles. The first level is exactly one sigma. *)
let coverage_multiplier = function
  | One_sigma -> 1.
  | Ninety -> 1.6448536269514722
  | Ninety_five -> 1.959963984540054

let timing_offset_of_key = function
  | "-20" -> Some (-20) | "0" -> Some 0 | "20" -> Some 20 | _ -> None

let make ~noise_ppm ~visits ~seed ~timing_offset =
  if List.mem noise_ppm [ 0; 300; 1000; 3000 ]
     && List.mem visits [ 1; 4; 16 ] && seed >= 1 && seed <= max_seed
     && List.mem timing_offset [ None; Some (-20); Some 0; Some 20 ]
  then Some { default with noise_ppm; visits; seed; timing_offset }
  else None

let next_sample setup = { setup with seed = (setup.seed mod max_seed) + 1 }

type timing_range = { first_offset : int; last_offset : int }

type timing_fit =
  { midpoint_offset : int; ranges : timing_range list; reaches_limit : bool }

type depth_fit =
  { depth_ppm : float; standard_error_ppm : float; fitted_flux : float array
  ; residual : float array; transformed_residual : float array
  ; timing : timing_fit option; residual_lag : float option }

type depth_comparison = { first_depth : depth_fit; average_depth : depth_fit }

type result =
  { reference_flux : float array
  ; first : float array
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

let shift ~outside offset values =
  if offset = 0 then values
  else
    let count = Array.length values in
    Array.init count (fun index ->
      let source = index - offset in
      if source < 0 || source >= count then outside else values.(source))

type template =
  { offset : int; shape : float array; centered : float array
  ; mean_shape : float; power : float }

let timing_bands ~tolerance ~midpoint_offset profile =
  let offsets = List.filter_map (fun (offset, loss) ->
    if loss <= tolerance then Some offset else None) profile
    |> List.sort Int.compare in
  let ranges = List.fold_left (fun ranges offset ->
    match ranges with
    | previous :: rest when offset = previous.last_offset + 1 ->
      { previous with last_offset = offset } :: rest
    | _ -> { first_offset = offset; last_offset = offset } :: ranges) [] offsets
    |> List.rev in
  { midpoint_offset; ranges
  ; reaches_limit = List.exists (fun offset -> abs offset = timing_limit) offsets }

let timing_fit ~noise_ppm =
  (* A difference of one noise variance corresponds to one chi-square unit. *)
  timing_bands ~tolerance:((noise_ppm *. 1e-6) ** 2.)

let dot first second =
  let sum = ref 0. in
  Array.iteri (fun index value -> sum := !sum +. value *. second.(index)) first;
  !sum

let lag_one_correlation samples =
  let count = Array.length samples in
  if count < 3 then None
  else
    let mean = Array.fold_left ( +. ) 0. samples /. float_of_int count in
    let centered = Array.map (fun value -> value -. mean) samples in
    let energy = dot centered centered in
    if energy = 0. then None
    else
      let cross = ref 0. in
      for i = 1 to count - 1 do
        cross := !cross +. centered.(i - 1) *. centered.(i)
      done;
      Some (!cross /. energy)

let innovation_scale rho = sqrt (1. -. rho *. rho)

let visit_noise rho draw =
  let scale = innovation_scale rho in
  let previous = ref 0. in
  fun index ->
    let innovation = draw () in
    let value = if index = 0 then innovation else rho *. !previous +. scale *. innovation in
    previous := value;
    value

(* Normalized Prais–Winsten transform. Under stationary AR(1), the first sample
   and the scaled innovations all have the same marginal standard deviation. *)
let whiten rho =
  if rho = 0. then Fun.id
  else
    let scale = innovation_scale rho in
    fun samples -> Array.mapi (fun i value ->
      if i = 0 then value else (value -. rho *. samples.(i - 1)) /. scale) samples

let maximum_depth = Array.fold_left (fun peak flux -> max peak (1. -. flux)) 0.

type solved_fit =
  { template : template; depth : float; baseline : float; profile : (int * float) list option }

let standard_error_ppm noise_ppm fit = noise_ppm /. sqrt fit.template.power

let prepare_depth_fit ~ideal ~search_timing ~rho =
  let peak = maximum_depth ideal in
  if peak = 0. then None
  else
    let whiten = whiten rho in
    let constant = whiten (Array.make (Array.length ideal) 1.) in
    let constant_power = dot constant constant in
    let intercept values = dot constant values /. constant_power in
    let nominal_shape = Array.map (fun flux -> (1. -. flux) /. peak) ideal in
    let at_offset offset =
      let shape = shift ~outside:0. offset nominal_shape in
      let weighted_shape = whiten shape in
      let mean_shape = intercept weighted_shape in
      let centered = Array.mapi (fun index weight -> weight -. mean_shape *. constant.(index)) weighted_shape in
      let power = dot centered centered in
      { offset; shape; centered; mean_shape; power }
    in
    let nominal = at_offset 0 in
    if nominal.power = 0. then None
    else
      let candidates =
        if search_timing then
          List.init (2 * timing_limit) (fun i ->
            let distance = (i / 2) + 1 in
            at_offset (if i mod 2 = 0 then -distance else distance))
          |> List.filter (fun trial -> trial.power > 0.)
        else []
      in
      let fit samples =
        let weighted_flux = whiten samples in
        let mean_flux = intercept weighted_flux in
        let residual = Array.mapi (fun index value -> mean_flux *. constant.(index) -. value) weighted_flux in
        let solve trial =
          let cross = dot trial.centered residual in
          (* Squared error reduction relative to a flat curve with a free baseline. *)
          let gain = if cross > 0. then cross *. cross /. trial.power else 0. in
          trial, gain, cross
        in
        let nominal_fit = solve nominal in
        let alternatives = List.map solve candidates in
        let trial, gain, cross = List.fold_left (fun ((_, best_gain, _) as best) ((_, gain, _) as fit) ->
          if gain > best_gain then fit else best) nominal_fit alternatives in
        let depth = cross /. trial.power in
        let baseline = mean_flux +. depth *. trial.mean_shape in
        let profile =
          if search_timing && gain > 0. then
            (* Gains subtract squared errors from the same flat model. *)
            Some (List.map (fun (candidate, candidate_gain, _) ->
              candidate.offset, gain -. candidate_gain) (nominal_fit :: alternatives))
          else None
        in
        { template = trial; depth; baseline; profile }
      in
      Some fit

let shifted_flux setup flux =
  shift ~outside:1. (Option.value setup.timing_offset ~default:0) flux

let observe setup ~flux =
  let count = Array.length flux in
  let sigma_ppm = float_of_int setup.noise_ppm and visits = float_of_int setup.visits in
  let rho = correlation setup.noise_model in
  let reference_flux = shifted_flux setup flux in
  let first = Array.copy reference_flux and noise_sum = Array.make count 0. in
  if setup.noise_ppm > 0 then (
    let draw = gaussian setup.seed in
    for visit = 1 to setup.visits do
      let noise_at = visit_noise rho draw in
      Array.iteri (fun index ideal ->
        let noise = sigma_ppm *. 1e-6 *. noise_at index in
        if visit = 1 then first.(index) <- ideal +. noise;
        noise_sum.(index) <- noise_sum.(index) +. noise) reference_flux
    done);
  let average = Array.mapi (fun index ideal -> ideal +. noise_sum.(index) /. visits) reference_flux in
  let rms_ppm measured =
    let sum = ref 0. in
    Array.iteri (fun index value ->
      let error = value -. reference_flux.(index) in
      sum := !sum +. error *. error) measured;
    1e6 *. sqrt (!sum /. float_of_int (max 1 count))
  in
  let expected_rms_ppm = sigma_ppm /. sqrt visits in
  let search_timing = Option.is_some setup.timing_offset in
  let fit_rho = correlation (assumed_noise_model setup) in
  let transform = whiten fit_rho in
  let depths = Option.map (fun solve ->
    let fit samples noise_ppm =
      let solved = solve samples in
      let fitted_flux = Array.map (fun weight ->
        solved.baseline -. solved.depth *. weight) solved.template.shape in
      let residual = Array.map2 ( -. ) samples fitted_flux in
      let transformed_residual = transform residual in
      let residual_lag =
        if noise_ppm = 0. then None else lag_one_correlation transformed_residual in
      let timing = Option.map
        (timing_fit ~noise_ppm ~midpoint_offset:solved.template.offset) solved.profile in
      { depth_ppm = 1e6 *. solved.depth
      ; standard_error_ppm = standard_error_ppm noise_ppm solved
      ; fitted_flux; residual; transformed_residual; timing; residual_lag }
    in
    { first_depth = fit first sigma_ppm; average_depth = fit average expected_rms_ppm })
    (prepare_depth_fit ~ideal:flux ~search_timing ~rho:fit_rho) in
  { reference_flux; first; average; first_rms_ppm = rms_ppm first; average_rms_ppm = rms_ppm average
  ; expected_rms_ppm; depths }

type coverage_errors =
  | Depth_errors of { rmse_ppm : float; reported_error_ppm : float }
  | Midpoint_errors of { rmse_samples : float option; estimates : int }

type coverage_counts = { covered : int; edge_intervals : int }
type coverage_summary = { counts : coverage_counts array; errors : coverage_errors }
type coverage_overlap = int array

type trial_fit =
  { estimate : float; loss_at_truth : float; loss_at_limit : float
  ; uncertainty_scale : float; profile : (int * float) list }

type coverage_trial =
  { trial_target : coverage_target; true_value : float
  ; matching_fit : trial_fit option; selected_fit : trial_fit option }

type coverage_history = coverage_trial list
type coverage_result =
  { trials : int; matching : coverage_summary; selected : coverage_summary
  ; overlap : coverage_overlap; history : coverage_history }

type coverage_outcome = Both_cover | Matching_only | Selected_only | Neither_covers

let coverage_outcome_key = function
  | Both_cover -> "both"
  | Matching_only -> "matching"
  | Selected_only -> "selected"
  | Neither_covers -> "neither"

type inspected_fit =
  { estimate : float; intervals : (float * float) list; covers_truth : bool; at_limit : bool }

type inspected_trial =
  { target : coverage_target; truth : float
  ; matching_interval : inspected_fit option; selected_interval : inspected_fit option }

type paired_counts =
  { both_covered : int; matching_only : int; selected_only : int; neither_covered : int }

let level_index = function One_sigma -> 0 | Ninety -> 1 | Ninety_five -> 2
let multipliers = Array.map coverage_multiplier [| One_sigma; Ninety; Ninety_five |]
let counts_at level summary = summary.counts.(level_index level)
let coverage_errors summary = summary.errors
let coverage_history result = Array.of_list (List.rev result.history)

let threshold target z (fit : trial_fit) =
  match target with
  | Depth -> z *. fit.uncertainty_scale
  | Midpoint -> z *. z *. fit.uncertainty_scale

let contains_truth target z fit = fit.loss_at_truth <= threshold target z fit

let coverage_outcome level trial =
  let covers = contains_truth trial.trial_target (coverage_multiplier level) in
  match Option.fold ~none:false ~some:covers trial.matching_fit,
        Option.fold ~none:false ~some:covers trial.selected_fit with
  | true, true -> Both_cover
  | true, false -> Matching_only
  | false, true -> Selected_only
  | false, false -> Neither_covers

let inspect_coverage_trial level trial =
  let target = trial.trial_target and z = coverage_multiplier level in
  let inspect (fit : trial_fit) =
    let tolerance = threshold target z fit in
    let intervals, at_limit =
      match target with
      | Depth -> [ fit.estimate -. tolerance, fit.estimate +. tolerance ], false
      | Midpoint ->
        let timing = timing_bands ~tolerance ~midpoint_offset:(int_of_float fit.estimate) fit.profile in
        List.map (fun range -> float_of_int range.first_offset, float_of_int range.last_offset) timing.ranges,
        timing.reaches_limit
    in
    { estimate = fit.estimate; intervals; covers_truth = contains_truth target z fit; at_limit }
  in
  { target; truth = trial.true_value
  ; matching_interval = Option.map inspect trial.matching_fit
  ; selected_interval = Option.map inspect trial.selected_fit }

let paired_counts_at level result =
  let both_covered = result.overlap.(level_index level) in
  let matching_only = (counts_at level result.matching).covered - both_covered in
  let selected_only = (counts_at level result.selected).covered - both_covered in
  { both_covered; matching_only; selected_only
  ; neither_covered = result.trials - both_covered - matching_only - selected_only }

let wilson_bounds p n =
  let z = coverage_multiplier Ninety_five in
  let adjustment = z *. z /. n in
  let center = p +. adjustment /. 2. in
  let spread = z *. sqrt ((p *. (1. -. p) +. adjustment /. 4.) /. n) in
  let denominator = 1. +. adjustment in
  let lower = if p = 0. then 0. else (center -. spread) /. denominator in
  let upper = if p = 1. then 1. else (center +. spread) /. denominator in
  lower, upper

let coverage_confidence_interval ~covered ~trials =
  if trials <= 0 || covered < 0 || covered > trials then None
  else
    let n = float_of_int trials in
    Some (wilson_bounds (float_of_int covered /. n) n)

let paired_confidence_interval { both_covered; matching_only; selected_only; neither_covered } =
  let both = float_of_int both_covered and neither = float_of_int neither_covered in
  let matching = float_of_int matching_only and selected = float_of_int selected_only in
  let n = both +. matching +. selected +. neither in
  if n = 0. || both < 0. || matching < 0. || selected < 0. || neither < 0. then None
  else
    let matching_hits = both +. matching and selected_hits = both +. selected in
    let matching_rate = matching_hits /. n and selected_rate = selected_hits /. n in
    let matching_low, matching_high = wilson_bounds matching_rate n in
    let selected_low, selected_high = wilson_bounds selected_rate n in
    (* Newcombe's method 10 corrects a positive phi coefficient toward zero. *)
    let product_difference = both *. neither -. matching *. selected in
    let corrected =
      if product_difference > 0. then max 0. (product_difference -. n /. 2.)
      else product_difference in
    let denominator = sqrt (matching_hits *. (selected +. neither) *.
                            selected_hits *. (matching +. neither)) in
    let phi = if denominator = 0. then 0. else corrected /. denominator in
    let width first second =
      sqrt (max 0. (first *. first +. second *. second -. 2. *. phi *. first *. second)) in
    let difference = (matching -. selected) /. n in
    let lower = difference -. width (matching_rate -. matching_low) (selected_high -. selected_rate) in
    let upper = difference +. width (matching_high -. matching_rate) (selected_rate -. selected_low) in
    Some (max (-1.) lower, min 1. upper)

type coverage_tally =
  { counts : coverage_counts array; mutable squared_error : float; standard_error_ppm : float
  ; mutable estimates : int }

type coverage_run =
  { sample : unit -> solved_fit * solved_fit
  ; target : coverage_target
  ; truth_ppm : float
  ; truth_offset : int
  ; noise_variance : float
  ; matching_tally : coverage_tally
  ; selected_tally : coverage_tally
  ; both_covered_counts : int array
  ; mutable completed : int
  ; mutable history : coverage_history
  }

let start_coverage setup ~flux =
  if setup.noise_ppm = 0 then None
  else
    let ideal = shifted_flux setup flux in
    let search_timing = setup.coverage_target = Midpoint in
    let template = if search_timing then flux else ideal in
    let rho = correlation setup.noise_model and fit_rho = correlation (assumed_noise_model setup) in
    let prepare rho = prepare_depth_fit ~ideal:template ~search_timing ~rho in
    let matching = prepare rho in
    let selected = if fit_rho = rho then matching else prepare fit_rho in
    match matching, selected with
    | Some matching, Some selected ->
      let sigma_ppm = float_of_int setup.noise_ppm /. sqrt (float_of_int setup.visits) in
      let draw = gaussian setup.seed in
      let sample () =
        (* An average of independent Gaussian visits has the same temporal
           covariance shape and a marginal deviation smaller by sqrt(visits). *)
        let noise_at = visit_noise rho draw in
        let samples = Array.mapi (fun i flux -> flux +. sigma_ppm *. 1e-6 *. noise_at i) ideal in
        let matched = matching samples in
        matched, (if fit_rho = rho then matched else selected samples)
      in
      let tally fit =
        let standard_error_ppm = if search_timing then 0. else standard_error_ppm sigma_ppm (fit ideal) in
        { counts = Array.make (Array.length multipliers) { covered = 0; edge_intervals = 0 }
        ; squared_error = 0.; standard_error_ppm; estimates = 0 }
      in
      Some { sample; target = setup.coverage_target; truth_ppm = 1e6 *. maximum_depth ideal
           ; truth_offset = Option.value setup.timing_offset ~default:0
           ; noise_variance = (sigma_ppm *. 1e-6) ** 2.
           ; matching_tally = tally matching; selected_tally = tally selected
           ; both_covered_counts = Array.make (Array.length multipliers) 0
           ; completed = 0; history = [] }
    | _ -> None

let advance_coverage run ~count =
  let truth = match run.target with Depth -> run.truth_ppm | Midpoint -> float_of_int run.truth_offset in
  let score (tally : coverage_tally) fit =
    let record (trial : trial_fit) =
      let error = trial.estimate -. truth in
      tally.estimates <- tally.estimates + 1;
      tally.squared_error <- tally.squared_error +. error *. error;
      trial
    in
    match run.target with
    | Depth ->
      let estimate = 1e6 *. fit.depth in
      Some (record { estimate; loss_at_truth = abs_float (estimate -. truth); loss_at_limit = infinity
                   ; uncertainty_scale = tally.standard_error_ppm; profile = [] })
    | Midpoint ->
      Option.map (fun profile ->
        let loss_at offset = Option.value (List.assoc_opt offset profile) ~default:infinity in
        record { estimate = float_of_int fit.template.offset; loss_at_truth = loss_at run.truth_offset
               ; loss_at_limit = min (loss_at (-timing_limit)) (loss_at timing_limit)
               ; uncertainty_scale = run.noise_variance; profile }) fit.profile
  in
  let tally_level (tally : coverage_tally) index z = function
    | None -> false
    | Some fit ->
      let covered = contains_truth run.target z fit in
      let previous = tally.counts.(index) in
      tally.counts.(index) <-
        { covered = previous.covered + Bool.to_int covered
        ; edge_intervals = previous.edge_intervals + Bool.to_int (fit.loss_at_limit <= threshold run.target z fit) };
      covered
  in
  for _ = 1 to count do
    let matching, selected = run.sample () in
    let matching = score run.matching_tally matching in
    let selected = score run.selected_tally selected in
    Array.iteri (fun index z ->
      let matched = tally_level run.matching_tally index z matching in
      let chosen = tally_level run.selected_tally index z selected in
      if matched && chosen then
        run.both_covered_counts.(index) <- run.both_covered_counts.(index) + 1)
      multipliers;
    run.history <- { trial_target = run.target; true_value = truth
                   ; matching_fit = matching; selected_fit = selected } :: run.history;
    run.completed <- run.completed + 1
  done;
  let summarize tally =
    let rmse = sqrt (tally.squared_error /. float_of_int (max 1 tally.estimates)) in
    let errors = match run.target with
      | Depth -> Depth_errors { rmse_ppm = rmse; reported_error_ppm = tally.standard_error_ppm }
      | Midpoint -> Midpoint_errors { rmse_samples = (if tally.estimates = 0 then None else Some rmse)
                                  ; estimates = tally.estimates }
    in
    { counts = Array.copy tally.counts; errors }
  in
  { trials = run.completed; matching = summarize run.matching_tally; selected = summarize run.selected_tally
  ; overlap = Array.copy run.both_covered_counts; history = run.history }
