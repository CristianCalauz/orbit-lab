open Orbit
open Physics

let require condition message = if not condition then failwith message
let near tolerance expected actual = abs_float (actual -. expected) <= tolerance

let replay (plan : Transfer.plan) =
  let { Scenario.duration; intervals; max_step } = plan.timeline in
  let track = Replay.create ~maneuvers:plan.maneuvers ~duration ~intervals ~recipes:[] plan.initial in
  let run = Physics.prepare ~maneuvers:plan.maneuvers ~duration ~intervals ~max_step plan.initial.bodies in
  let width = Replay.width (Array.length plan.initial.bodies) in
  let frames = Replay.buffer (width * intervals) in
  for frame = 1 to intervals do
    Physics.next_frame run;
    Physics.write_frame run (fun offset value -> frames.{((frame - 1) * width) + offset} <- value)
  done;
  require (Replay.append ~maneuvers:(Physics.take_maneuvers run) track ~start:1 ~impacts:[] frames)
    "the transfer should produce a valid replay";
  track

let applied track frame =
  match Replay.maneuver_event track ~frame with Some { outcome = Applied _; _ } -> true | _ -> false

let read track frame = Option.get (Transfer.read track ~frame)
let eccentricity (reading : Transfer.reading) =
  Option.get (Option.get reading.orbit).eccentricity

let test_target target =
  let setup = { Transfer.default with target } in
  let plan = Transfer.plan setup in
  let outward = plan.radius > 1. in
  require ((plan.departure_delta > 0.) = outward && (plan.arrival_delta > 0.) = outward)
    "both burns must speed up on outward transfers and slow down on inward transfers";
  require (near 1e-12 (0.5 *. (((1. +. plan.radius) /. 2.) ** 1.5)) plan.coast
           && near 1e-12 plan.coast (Transfer.time plan Transfer.arrival -. Transfer.time plan Transfer.departure))
    "the saved burn frames must be separated by half the transfer ellipse's period";
  let track = replay plan in
  require (applied track Transfer.departure && applied track Transfer.arrival)
    "both calculated maneuvers must reach the live probe";
  let arrived = read track Transfer.arrival and later = read track Transfer.later in
  require (near 2e-6 plan.radius arrived.radius && near 7e-6 plan.radius later.radius
           && eccentricity arrived < 1e-5 && eccentricity later < 1e-5)
    "the probe must reach the target radius and remain near a circle after the second burn";
  let coast = replay (Transfer.plan { setup with arrival_burn = Transfer.skip_burn }) in
  let coast_arrival = read coast Transfer.arrival and coast_later = read coast Transfer.later in
  let ellipse = abs_float (plan.radius -. 1.) /. (plan.radius +. 1.) in
  require (applied coast Transfer.departure && Replay.maneuver_event coast ~frame:Transfer.arrival = None
           && coast_arrival.radius = arrived.radius && near 5e-6 ellipse (eccentricity coast_arrival)
           && near 7e-6 1. coast_later.radius)
    "skipping the second burn must retain the transfer ellipse and return to the departure radius";
  List.iter (fun percent ->
    let arrival_burn = Option.get (Transfer.burn_percent percent) in
    let adjusted_plan = Transfer.plan { setup with arrival_burn } in
    let adjusted_track = replay adjusted_plan in
    let adjusted_arrival = read adjusted_track Transfer.arrival in
    let predicted = Option.get adjusted_plan.forecast and measured = Option.get adjusted_arrival.orbit in
    let speed_ratio =
      sqrt (2. -. plan.radius /. ((1. +. plan.radius) /. 2.))
      +. adjusted_plan.arrival_delta /. sqrt (gravity /. plan.radius)
    in
    let k = speed_ratio *. speed_ratio in
    let opposite_radius = plan.radius *. k /. (2. -. k) in
    require (near 1e-12 (plan.arrival_delta *. float_of_int percent /. 100.) adjusted_plan.arrival_delta
             && adjusted_arrival.radius = arrived.radius
             && near 1e-12 (min plan.radius opposite_radius) (Option.get predicted.periapsis)
             && near 1e-12 (max plan.radius opposite_radius) (Option.get predicted.apoapsis)
             && near 1e-12 (abs_float (k -. 1.)) (Option.get predicted.eccentricity))
      "the arrival burn must scale the tangential speed without changing radius at that frame";
    require (near 5e-6 (Option.get predicted.eccentricity) (Option.get measured.eccentricity)
             && near 1e-5 (Option.get predicted.periapsis) (Option.get measured.periapsis)
             && near 1e-5 (Option.get predicted.apoapsis) (Option.get measured.apoapsis))
      "the replay must agree with the predicted orbit for skipped, partial, and extra burns";
    List.iter (fun frame ->
      let saved : Transfer.setup = { target; arrival_burn; frame } in
      require (Transfer.from_query (Transfer.query saved) = Some saved) "shared links restore the options and frame")
      [ None; Some 0; Some Transfer.arrival; Some Transfer.intervals ]) [ 0; 1; 65; 100; 125; 150 ]

let () =
  List.iter test_target [ Transfer.Inner; Outer; Wide ];
  let outer = Transfer.plan Transfer.default in
  let speed value = Maneuver.speed_km_s { x = value; y = 0. } in
  require (near 0.07 2.94 (speed outer.departure_delta) && near 0.07 2.65 (speed outer.arrival_delta))
    "the Sun-centered 1.52 AU example should use the expected velocity increments";
  require (Transfer.from_query "?transfer=hohmann-v1&target=unknown&frame=-1" = Some Transfer.default
           && Transfer.from_query "?transfer=unknown" = None)
    "invalid optional query values recover safely and unrelated views retain their own routing";
  require (Transfer.from_query "?transfer=hohmann-v1&target=1.52&arrival=off&frame=528"
           = Some { Transfer.default with arrival_burn = Transfer.skip_burn; frame = Some Transfer.later }
           && Transfer.from_query "?transfer=hohmann-v1&arrival=on" = Some Transfer.default)
    "legacy on and off links must preserve their burn settings and timeline frame";
  List.iter (fun value ->
    require (Transfer.from_query ("?transfer=hohmann-v1&arrival=" ^ value) = Some Transfer.default)
      "invalid burn percentages must fall back to the circularizing burn")
    [ "-1"; "151"; "065"; "65.0"; "0x41"; "999999999999999999999" ]
