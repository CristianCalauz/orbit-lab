open Physics

type side = Behind | Ahead

let sides = [ Behind; Ahead ]
let key = function Behind -> "behind" | Ahead -> "ahead"
let probe_id = function Behind -> 2 | Ahead -> 3
let sun_id = 0
let giant_id = 1
let approach_offset = 0.11
let lateral_offset = 0.022
let checkpoint_distance = Float.hypot approach_offset lateral_offset

let initial_bodies () =
  let origin = { x = 0.; y = 0. } in
  let body id name mass radius : body =
    { id; name; mass; radius; position = origin; velocity = origin; spin = 0.; phase = 0. }
  in
  let sun = body sun_id "Sun" 1. 0.00465 in
  let giant = body giant_id "Giant" 0.001 0.00047 in
  let position, velocity = circular_orbit ~around:sun ~mass:giant.mass ~distance:5.2 ~phase:0. in
  let probe side =
    let name, y = match side with Behind -> "Behind Giant", -.lateral_offset | Ahead -> "Ahead of Giant", lateral_offset in
    { (body (probe_id side) name 0. 0.) with
      position = add position { x = approach_offset; y }
    ; velocity = add velocity { x = -2.; y = 0. }
    }
  in
  [| sun; { giant with position; velocity }; probe Behind; probe Ahead |]

type reading =
  { frame : int
  ; distance : float
  ; sun_speed : float
  ; giant_speed : float
  }

type pass = { approach : reading; closest : reading; departure : reading }

let read track side ~frame =
  let probe = probe_id side in
  let position body = Replay.position track ~frame ~body in
  let velocity body = Replay.velocity track ~frame ~body in
  match position probe, position giant_id, velocity probe, velocity sun_id, velocity giant_id with
  | Some craft, Some giant, Some speed, Some sun_speed, Some giant_speed ->
    Some { frame; distance = distance craft giant
         ; sun_speed = distance speed sun_speed; giant_speed = distance speed giant_speed }
  | _ -> None

let analyze track side =
  let ( let* ) = Option.bind in
  let* approach = read track side ~frame:0 in
  let distance = Telemetry.create track (Separation (probe_id side, giant_id)) in
  let* encounter = List.find_opt (fun pass -> pass.Telemetry.first_frame = 0 && pass.closest.frame > 0)
      (Telemetry.encounters distance ~within:approach.distance) in
  let* closest = read track side ~frame:encounter.closest.frame in
  let* departure = read track side ~frame:(encounter.last_frame + 1) in
  Some { approach; closest; departure }
