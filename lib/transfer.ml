open Physics

type target = Inner | Outer | Wide
type setup = { target : target; circularize : bool; frame : int option }

let parking_radius = 1.
let probe = 1
let departure = 48
let coast_frames = 240
let arrival = departure + coast_frames
let later = arrival + coast_frames
let intervals = later + coast_frames
let default = { target = Outer; circularize = true; frame = None }

let target_key = function Inner -> "0.72" | Outer -> "1.52" | Wide -> "2"
let target_of_key = function "0.72" -> Some Inner | "1.52" -> Some Outer | "2" -> Some Wide | _ -> None
let target_radius = function Inner -> 0.72 | Outer -> 1.52 | Wide -> 2.

let query setup =
  let arrival = if setup.circularize then "on" else "off" in
  let base = "?transfer=hohmann-v1&target=" ^ target_key setup.target ^ "&arrival=" ^ arrival in
  match setup.frame with None -> base | Some frame -> base ^ "&frame=" ^ string_of_int frame

let from_query search =
  let fields = Query.parse search in
  if List.assoc_opt "transfer" fields <> Some "hohmann-v1" then None
  else
    let target = Option.bind (List.assoc_opt "target" fields) target_of_key in
    let frame = Option.bind (List.assoc_opt "frame" fields) (fun value ->
      match int_of_string_opt value with
      | Some frame when string_of_int frame = value && frame >= 0 && frame <= intervals -> Some frame
      | _ -> None)
    in
    Some { target = Option.value target ~default:default.target
         ; circularize = List.assoc_opt "arrival" fields <> Some "off"; frame }

type plan =
  { radius : float
  ; coast : float
  ; departure_delta : float
  ; arrival_delta : float
  ; timeline : Scenario.timeline
  ; initial : sample
  ; maneuvers : maneuver list
  }

let origin = { x = 0.; y = 0. }
let sun =
  { id = 0; name = "Sun"; mass = 1.; radius = 0.00465; position = origin; velocity = origin
  ; spin = 0.; phase = 0. }

let plan (setup : setup) =
  let radius = target_radius setup.target in
  let mu = gravity *. sun.mass in
  let semimajor = (parking_radius +. radius) /. 2. in
  let circular distance = sqrt (mu /. distance) in
  let transfer_speed distance = sqrt (mu *. ((2. /. distance) -. (1. /. semimajor))) in
  let departure_delta = transfer_speed parking_radius -. circular parking_radius in
  let arrival_delta = circular radius -. transfer_speed radius in
  let coast = Float.pi *. sqrt (semimajor ** 3. /. mu) in
  let sample_step = coast /. float_of_int coast_frames in
  let timeline : Scenario.timeline =
    { duration = sample_step *. float_of_int intervals; intervals; max_step = 1. /. 8192. }
  in
  (* Phase the initial coast so that the planned tangents are vertical at both burns. *)
  let departure_time = sample_step *. float_of_int departure in
  let phase = -.departure_time *. circular parking_radius /. parking_radius in
  let position, velocity = circular_orbit ~around:sun ~mass:0. ~distance:parking_radius ~phase in
  let craft =
    { id = probe; name = "Probe"; mass = 0.; radius = 0.; position; velocity; spin = 0.; phase = 0. }
  in
  let bodies = [| sun; craft |] in
  let first = { frame = departure; body_id = probe; delta = { x = 0.; y = departure_delta } } in
  let second = { frame = arrival; body_id = probe; delta = { x = 0.; y = -.arrival_delta } } in
  let maneuvers = if setup.circularize then [ first; second ] else [ first ] in
  { radius; coast; departure_delta; arrival_delta; timeline
  ; initial = { time = 0.; bodies; energy = energy bodies }; maneuvers }

let time plan frame =
  plan.timeline.duration *. float_of_int frame /. float_of_int plan.timeline.intervals

let position track ~frame = Replay.position track ~frame ~body:probe

type reading = { radius : float; eccentricity : float option }

let read track ~frame =
  if frame < 0 || frame > Replay.available track then None
  else
    let sample = Replay.sample track frame in
    let craft = sample.bodies.(1) in
    let radius = distance sun.position craft.position in
    let eccentricity = Option.bind (Orbit_estimate.estimate ~reference:sun craft) (fun orbit -> orbit.eccentricity) in
    Some { radius; eccentricity }
