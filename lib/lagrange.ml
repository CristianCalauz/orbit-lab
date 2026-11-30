open Physics

let primary_id = 0
let secondary_id = 1
let l1_probe_id = 2
let l4_probe_id = 3
let primary_mass = 1.
let secondary_mass = 0.01
let fraction = secondary_mass /. (primary_mass +. secondary_mass)
let offset = 0.01
let origin = { x = 0.; y = 0. }

let body id name mass radius : body =
  { id; name; mass; radius; position = origin; velocity = origin; spin = 0.; phase = 0. }

let primary = body primary_id "Sun" primary_mass 0.00465
let secondary = body secondary_id "Giant" secondary_mass 0.0006
let secondary_position, secondary_velocity =
  circular_orbit ~around:primary ~mass:secondary_mass ~distance:1. ~phase:0.
let angular_speed = secondary_velocity.y /. secondary_position.x

let l1 =
  let acceleration offset =
    let softened = (offset *. offset) +. (softening *. softening) in
    offset /. (softened *. sqrt softened)
  in
  let balance x =
    (angular_speed *. angular_speed *. (x -. fraction))
    +. (gravity *. (secondary_mass *. acceleration (1. -. x) -. primary_mass *. acceleration x))
  in
  (* The bracket lies inside the gap between the two surfaces. *)
  let rec bisect low high remaining =
    let mid = (low +. high) /. 2. in
    if remaining = 0 then mid
    else if balance mid > 0. then bisect low mid (remaining - 1)
    else bisect mid high (remaining - 1)
  in
  { x = bisect 0.01 0.99 48 -. fraction; y = 0. }

let l4 = { x = 0.5 -. fraction; y = sqrt 3. /. 2. }

let initial_bodies () =
  let component = offset /. sqrt 2. in
  let nudge = { x = -.component; y = component } in
  let probe id name (equilibrium : vector) =
    let relative = add equilibrium nudge in
    let position = { relative with x = relative.x +. fraction } in
    let velocity = { x = -.angular_speed *. position.y; y = angular_speed *. position.x } in
    { (body id name 0. 0.) with position; velocity }
  in
  recenter
    [| primary; { secondary with position = secondary_position; velocity = secondary_velocity }
     ; probe l1_probe_id "L1 probe" l1; probe l4_probe_id "L4 probe" l4 |]

type frame = { origin : vector; axis : vector }

let frame ~primary ~secondary =
  let separation = subtract secondary primary in
  let length = norm separation in
  if length <= 0. || not (Float.is_finite length) then None
  else Some { origin = add primary (scale fraction separation); axis = scale (1. /. length) separation }

let frame_at position =
  match position primary_id, position secondary_id with
  | Some primary, Some secondary -> frame ~primary ~secondary
  | _ -> None

let local frame point =
  let relative = subtract point frame.origin in
  { x = frame.axis.x *. relative.x +. frame.axis.y *. relative.y
  ; y = frame.axis.x *. relative.y -. frame.axis.y *. relative.x }

let displacement frame ~equilibrium position = distance equilibrium (local frame position)
