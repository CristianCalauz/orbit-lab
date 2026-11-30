open Physics

type shape = Circle | Mild_ellipse | Eccentric | High_eccentricity
type resolution = Steps_120 | Steps_240 | Steps_480
type setup = { shape : shape; resolution : resolution; frame : int option }

let intervals = 120
let star_mass = 1.
let planet_mass = 3e-6
let mu = gravity *. (star_mass +. planet_mass)
let period = 2. *. Float.pi /. sqrt mu
let time frame = period *. float_of_int frame /. float_of_int intervals
let default = { shape = Eccentric; resolution = Steps_120; frame = None }

let eccentricity = function Circle -> 0. | Mild_ellipse -> 0.3 | Eccentric -> 0.6 | High_eccentricity -> 0.8
let shape_key = function Circle -> "0" | Mild_ellipse -> "0.3" | Eccentric -> "0.6" | High_eccentricity -> "0.8"
let shape_of_key = function
  | "0" -> Some Circle | "0.3" -> Some Mild_ellipse
  | "0.6" -> Some Eccentric | "0.8" -> Some High_eccentricity | _ -> None

let steps = function Steps_120 -> 120 | Steps_240 -> 240 | Steps_480 -> 480
let resolution_of_key = function "120" -> Some Steps_120 | "240" -> Some Steps_240 | "480" -> Some Steps_480 | _ -> None

let query setup =
  let base = Printf.sprintf "?accuracy=orbit-v1&eccentricity=%s&steps=%d"
    (shape_key setup.shape) (steps setup.resolution) in
  match setup.frame with
  | None -> base
  | Some frame -> Printf.sprintf "%s&frame=%d" base frame

let from_query search =
  let fields = Query.parse search in
  if List.assoc_opt "accuracy" fields <> Some "orbit-v1" then None
  else
    let read key parse = Option.bind (List.assoc_opt key fields) parse in
    let frame = read "frame" (fun value ->
      match int_of_string_opt value with
      | Some index when index >= 0 && index <= intervals && string_of_int index = value -> Some index
      | _ -> None) in
    Some { shape = Option.value (read "eccentricity" shape_of_key) ~default:default.shape
         ; resolution = Option.value (read "steps" resolution_of_key) ~default:default.resolution
         ; frame }

type reading = { position : vector; error : float }
type run = { readings : reading array; peak_frame : int; peak_energy_drift : float }
type result = { reference : vector array; coarse : run; fine : run }

let reference_position e frame =
  if frame = 0 || frame = intervals then { x = 1. -. e; y = 0. }
  else
    let turn = 2. *. Float.pi in
    let mean = turn *. float_of_int frame /. float_of_int intervals in
    (* E - e sin E is monotone on a bound orbit, so bisection can bracket it. *)
    let rec solve remaining lower upper =
      let middle = (lower +. upper) *. 0.5 in
      if remaining = 0 then middle
      else if middle -. e *. sin middle < mean then solve (remaining - 1) middle upper
      else solve (remaining - 1) lower middle
    in
    let anomaly = solve 52 0. turn in
    { x = cos anomaly -. e; y = sqrt (1. -. e *. e) *. sin anomaly }

let initial_bodies e =
  let zero = { x = 0.; y = 0. } in
  let star = { id = 0; name = "Star"; mass = star_mass; radius = 0.00465
             ; position = zero; velocity = zero; spin = 0.; phase = 0. } in
  let planet = { id = 1; name = "Planet"; mass = planet_mass; radius = 0.000043
               ; position = { x = 1. -. e; y = 0. }
               ; velocity = { x = 0.; y = sqrt (mu *. (1. +. e) /. (1. -. e)) }
               ; spin = 0.; phase = 0. } in
  recenter [| star; planet |]

let compare setup =
  let e = eccentricity setup.shape in
  let reference = Array.init (intervals + 1) (reference_position e) in
  let initial = initial_bodies e in
  let initial_energy = energy initial in
  let run steps =
    let subdivisions = steps / intervals in
    let max_step = (period /. float_of_int intervals) /. float_of_int subdivisions in
    let frames = trajectory ~duration:period ~intervals ~max_step initial in
    let peak_frame = ref 0 and peak_error = ref 0. and peak_energy_drift = ref 0. in
    let readings = Array.mapi (fun frame sample ->
      let position = subtract sample.bodies.(1).position sample.bodies.(0).position in
      let error = distance position reference.(frame) in
      if error > !peak_error then (peak_error := error; peak_frame := frame);
      let drift = 100. *. abs_float (sample.energy -. initial_energy) /. abs_float initial_energy in
      peak_energy_drift := max !peak_energy_drift drift;
      { position; error }) frames in
    { readings; peak_frame = !peak_frame; peak_energy_drift = !peak_energy_drift }
  in
  let count = steps setup.resolution in
  { reference; coarse = run count; fine = run (2 * count) }
