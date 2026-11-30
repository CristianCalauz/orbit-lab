open Orbit
open Physics

let require condition message = if not condition then failwith message
let ok = function Ok result -> result | Error message -> failwith message

let world ?(mass = 1.) id =
  { id; name = "Test body"; mass; radius = 1e-6; position = { x = 0.; y = 0. }
  ; velocity = { x = 0.; y = 0. }; spin = 0.; phase = 0. }

let cross a b = (a.x *. b.y) -. (a.y *. b.x)

let test_directions () =
  let primary = { (world 0) with position = { x = 2.; y = -1. }; velocity = { x = 0.25; y = 0.8 } } in
  let state shape = Orbit_shape.initial_state shape ~around:primary ~mass:3e-6 ~distance:0.7 ~phase:1.2 in
  let circular = circular_orbit ~around:primary ~mass:3e-6 ~distance:0.7 ~phase:1.2 in
  require (state Orbit_shape.circular = circular) "the circular orbit must keep its original state";
  let forward = ok (Orbit_shape.make ~eccentricity:0.6 ~direction:Counterclockwise) in
  let reverse = ok (Orbit_shape.make ~eccentricity:0.6 ~direction:Clockwise) in
  let p, v = state forward and p2, v2 = state reverse in
  let radial = subtract p primary.position in
  let clockwise = cross radial (subtract v2 primary.velocity) in
  let counterclockwise = cross radial (subtract v primary.velocity) in
  require (p = p2 && clockwise < 0. && counterclockwise > 0. && abs_float (clockwise +. counterclockwise) < 1e-12)
    "direction must reverse only the velocity relative to the primary";
  List.iter (fun eccentricity ->
    require (Result.is_error (Orbit_shape.make ~eccentricity ~direction:Clockwise)) "invalid eccentricity accepted")
    [ -0.01; 1.; 1.5; nan; infinity ]

let test_turning_points ~distance ~primary_mass ~eccentricity ~mass =
  let primary = world ~mass:primary_mass 0 in
  let shape = ok (Orbit_shape.make ~eccentricity ~direction:Clockwise) in
  let position, velocity = Orbit_shape.initial_state shape ~around:primary ~mass ~distance ~phase:0.2 in
  let estimate = Orbit_shape.estimate shape ~primary_mass ~mass ~distance in
  let bodies = recenter [| primary; { (world ~mass 1) with position; velocity } |] in
  let samples =
    trajectory ~duration:estimate.period ~intervals:960 ~max_step:(estimate.period /. 32_000.) bodies
  in
  let nearest = ref infinity and farthest = ref 0. and farthest_at = ref 0. in
  Array.iter (fun sample ->
    let separation = Physics.distance sample.bodies.(0).position sample.bodies.(1).position in
    nearest := min !nearest separation;
    if separation > !farthest then (farthest := separation; farthest_at := sample.time)) samples;
  require (abs_float (!nearest /. estimate.periapsis -. 1.) < 0.001) "incorrect measured periapsis";
  require (abs_float (!farthest /. estimate.apoapsis -. 1.) < 0.001) "incorrect measured apoapsis";
  require (abs_float ((!farthest_at /. estimate.period) -. 0.5) < 0.002)
    "the estimated period should place apoapsis halfway through the run"

let test_editor () =
  let open Session in
  let model = make Scenario.Solar in
  let change field value model = update model (Change (field, value)) in
  let blocked = model |> change Distance "0.001" |> change Eccentricity "0.4" in
  require (Result.is_error (orbit_preview blocked) && Option.is_some (update blocked Add).error)
    "an orbit starting inside its primary should be rejected by preview and placement";
  let shaped = model |> change Eccentricity "0.5" |> change Orbit_direction "clockwise" |> change Spin_hours "24" in
  let _, _, _, estimate = ok (orbit_preview shaped) in
  require (abs_float (estimate.apoapsis -. 4.8) < 1e-12) "editor estimate should use the drafted orbit";
  let placed = update shaped Add in
  let initial = placed.initial.bodies in
  let parent = initial.(0) and planet = initial.(2) in
  require (planet.spin > 0. && cross (subtract planet.position parent.position) (subtract planet.velocity parent.velocity) < 0.)
    "retrograde orbital motion must be independent of prograde spin";
  let tracer = update shaped (Set_kind Scenario.Tracer) |> change Mass "invalid" in
  require (Result.is_ok (orbit_preview tracer)) "the tracer preview should ignore its hidden mass field"

let () =
  test_directions ();
  test_turning_points ~distance:0.7 ~primary_mass:1. ~eccentricity:0.6 ~mass:3e-6;
  test_turning_points ~distance:0.0001 ~primary_mass:1e-8 ~eccentricity:0.7 ~mass:0.;
  test_editor ()
