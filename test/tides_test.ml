open Orbit
open Physics

let require condition message = if not condition then failwith message
let close actual expected = abs_float (actual -. expected) <= 1e-10 *. abs_float expected

let world id mass radius x =
  { id; name = "Test"; mass; radius; position = { x; y = 0. }
  ; velocity = { x = 0.; y = 0. }; spin = 0.; phase = 0. }

let reading ~reference body = Option.get (Tides.estimate ~reference body)

let test_acceleration () =
  let reference = world 0 1. 0.2 0. in
  let body = world 1 0.001 0.1 2. in
  let estimate = reading ~reference body in
  let solar_acceleration_at_1au = 0.00593030752023 in
  let near = solar_acceleration_at_1au *. (1. /. (1.9 ** 2.) -. 0.25) in
  let far = solar_acceleration_at_1au *. (0.25 -. (1. /. (2.1 ** 2.))) in
  require (abs_float (estimate.near_outward -. near) < 1e-11
    && abs_float (estimate.far_outward -. far) < 1e-11
    && estimate.near_outward > estimate.far_outward && estimate.separation = 2.)
    "the two surface readings should match the inverse-square differences in SI units";
  require (close (Option.get estimate.fluid_roche_distance) 2.44)
    "a thousandfold mass ratio should give a Roche estimate of 24.4 selected radii";
  let remote = reading ~reference (world 1 0.001 0.1 1e15) in
  require (remote.near_outward > 0. && close remote.near_outward remote.far_outward)
    "a distant reference should give two nearly symmetric nonzero tides";
  let doubled = reading ~reference:{ reference with mass = 2. } body in
  require (close doubled.near_outward (2. *. estimate.near_outward)
    && close doubled.surface_gravity estimate.surface_gravity)
    "doubling the reference mass should double the tide and leave surface gravity constant";
  require ((reading ~reference:{ reference with mass = 0.001 } body).fluid_roche_distance = None)
    "a comparable-mass perturber is outside the small-satellite Roche estimate";
  List.iter (fun invalid -> require (Tides.estimate ~reference invalid = None) "invalid pair gave tides")
    [ reference; world 1 0. 0. 2.; world 1 0.001 0.1 0.25; world 1 0.001 0.1 nan ]

let test_close_pass () =
  let system = Scenario.initial Scenario.Tidal_demo in
  let timeline = Scenario.timeline Scenario.Tidal_demo system in
  let samples = trajectory ~duration:timeline.duration ~intervals:timeline.intervals
    ~max_step:timeline.max_step system.bodies in
  let measure (sample : sample) =
    require (Array.length sample.bodies = 2) "the tidal demo should stay clear of contact";
    reading ~reference:sample.bodies.(0) sample.bodies.(1)
  in
  let start = measure samples.(0) in
  let strongest = Array.fold_left (fun strongest sample ->
    let current = measure sample in
    if current.near_outward > strongest.Tides.near_outward then current else strongest)
    start samples in
  let roche = Option.get start.fluid_roche_distance in
  require (start.separation > roche && strongest.separation < roche
    && strongest.near_outward > 15. *. start.near_outward)
    "the replay should cross the fluid Roche estimate and show a much stronger near-side tide"

let () =
  test_acceleration ();
  test_close_pass ()
