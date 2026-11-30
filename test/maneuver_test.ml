open Orbit
open Physics

let require condition message = if not condition then failwith message
let near expected actual = abs_float (actual -. expected) < 1e-10
let vector x y = { x; y }
let same_vector a b = near a.x b.x && near a.y b.y
let expect = function Ok result -> result | Error message -> failwith message

let body id mass position velocity =
  { id; name = string_of_int id; mass; radius = 0.; position; velocity; spin = 0.; phase = 0. }

let test_directions () =
  let reference = body 0 1. (vector 2. (-3.)) (vector 12. (-5.)) in
  let tracer = body 1 0. (vector 6. 0.) (vector 9. (-1.)) in
  let delta_km_s = Maneuver.speed_km_s (vector 5. 0.) in
  let change direction = expect (Maneuver.change ~reference tracer ~direction ~delta_km_s) in
  require (same_vector (change Along_velocity) (vector 6. 3.)
           && same_vector (change Against_velocity) reference.velocity)
    "along and against use relative velocity with a moving reference";
  require (same_vector (change Radial_out) (vector 13. 2.)
           && same_vector (change Radial_in) (vector 5. (-4.)))
    "radial directions use the line between the bodies with the requested sign";
  let resting = { tracer with velocity = reference.velocity } in
  require (Result.is_error (Maneuver.change ~reference resting ~direction:Along_velocity ~delta_km_s)
           && Result.is_ok (Maneuver.change ~reference resting ~direction:Radial_out ~delta_km_s))
    "a body at rest relative to its primary can receive a radial change";
  let coincident = { tracer with position = reference.position } in
  require (Result.is_error (Maneuver.change ~reference coincident ~direction:Radial_out ~delta_km_s)
           && Result.is_error (Maneuver.change ~reference:tracer reference ~direction:Radial_out ~delta_km_s))
    "a radial change needs a separation and the reference must be massive";
  require (List.for_all (fun delta_km_s ->
             Result.is_error (Maneuver.change ~reference tracer ~direction:Along_velocity ~delta_km_s))
             [ 0.; -1.; nan; infinity; 1e10; 1e-30 ])
    "invalid, unrepresentable, and excessive changes are rejected"

let test_orbits () =
  let reference = body 0 1. (vector 0. 0.) (vector 0. 0.) in
  let circular = sqrt gravity in
  let tracer = body 1 0. (vector 1. 0.) (vector 0. circular) in
  let after fraction =
    let delta_km_s = Maneuver.speed_km_s (vector 0. (fraction *. circular)) in
    let velocity = expect (Maneuver.change ~reference tracer ~direction:Along_velocity ~delta_km_s) in
    Option.get (Orbit_estimate.estimate ~reference { tracer with velocity })
  in
  let raised = after 0.1 in
  require (near 1. (Option.get raised.periapsis) && near (1.21 /. 0.79) (Option.get raised.apoapsis))
    "increasing circular speed raises the opposite apsis without moving the starting point";
  match (after 0.5).path with
  | Hyperbolic _ -> ()
  | _ -> failwith "a sufficient prograde change produces an unbound orbit"

let test_setup () =
  let before = Session.update (Session.make Scenario.Interior_demo) (Set_collision Elastic) in
  let change = Session.Change_velocity (0, Along_velocity, 3.) in
  let after = Session.update before change in
  let original = before.initial.bodies.(1) and adjusted = after.initial.bodies.(1) in
  require (after.initial.bodies.(0) == before.initial.bodies.(0)
           && { adjusted with velocity = original.velocity } = original
           && after.system.recipes = before.system.recipes && after.system.magnetism = before.system.magnetism
           && after.system.kinds = before.system.kinds && after.initial.energy = energy after.system.bodies)
    "applying changes only the selected velocity and recomputes initial energy";
  let encoded = Shared_setup.encode ~compact:true (Session.shared_setup after) in
  let decoded = expect (Shared_setup.decode encoded) in
  require (decoded.collision = Elastic && decoded.system.bodies = after.system.bodies
           && decoded.system.recipes = before.system.recipes && decoded.system.magnetism = before.system.magnetism)
    "the existing share format stores the new velocity and other setup settings";
  let replay = Session.update after Start in
  require (Session.update replay change == replay && Session.update replay Undo_velocity == replay)
    "velocity changes cannot alter a playing replay";
  let setup = Session.update replay Edit in
  let restored = Session.update setup Undo_velocity in
  require (restored.initial.bodies = before.initial.bodies && restored.initial.energy = before.initial.energy
           && restored.undo_velocity = None)
    "undo restores the starting state when returning from a replay";
  let removed = Session.update after (Remove adjusted.id) in
  require (removed.undo_velocity = None) "editing the body list clears the saved velocity";
  require ((Session.update after (Load Scenario.Solar)).undo_velocity = None)
    "choosing a new setup clears the saved velocity"

let () =
  test_directions ();
  test_orbits ();
  test_setup ()
