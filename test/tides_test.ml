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

let test_synchronization () =
  let reference = world 0 1. 0.01 0. in
  let circular radius sign =
    let moon = world 1 0.001 0.001 radius in
    { moon with spin = spin_from_hours 12.
    ; velocity = { x = 0.; y = sign *. sqrt (gravity *. (reference.mass +. moon.mass) /. radius) } }
  in
  let forecast body response =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Tides.synchronization ~reference body orbit ~response_seconds:response in
  let moon = circular 0.25 1. in
  let model = Option.get (forecast moon 1.) in
  let faster = Option.get (forecast moon 2.) in
  let farther = Option.get (forecast (circular 0.5 1.) 1.) in
  require (close faster.relaxation_years (0.5 *. model.relaxation_years)
    && close farther.relaxation_years (64. *. model.relaxation_years))
    "synchronization time should scale with the sixth power of distance and the inverse response";
  let initial = Option.get (Tides.spin_after model ~years:0.) in
  let at_ninety = Option.get (Tides.spin_after model ~years:(log 10. *. model.relaxation_years)) in
  require (initial = moon.spin && close (at_ninety -. model.synchronous_spin)
    (0.1 *. (initial -. model.synchronous_spin)))
    "after log(10) time constants only a tenth of the spin difference should remain";
  let clockwise = Option.get (forecast (circular 0.25 (-1.)) 1.) in
  let late_spin = Option.get (Tides.spin_after clockwise ~years:(100. *. clockwise.relaxation_years)) in
  require (clockwise.synchronous_spin < 0. && close late_spin clockwise.synchronous_spin)
    "the spin should approach the signed orbital rate for a clockwise orbit";
  require (Tides.spin_after model ~years:(-1.) = None && forecast moon nan = None && forecast moon 0. = None)
    "invalid elapsed time or response must not produce a forecast";
  let system = Scenario.initial Scenario.Tidal_demo in
  let reference = system.bodies.(0) and eccentric = system.bodies.(1) in
  let orbit = Option.get (Orbit_estimate.estimate ~reference eccentric) in
  require (Tides.synchronization ~reference eccentric orbit ~response_seconds:1. = None)
    "the circular forecast should decline an eccentric orbit"

let () =
  test_acceleration ();
  test_close_pass ();
  test_synchronization ()
