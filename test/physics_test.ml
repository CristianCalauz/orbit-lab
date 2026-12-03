open Orbit
open Physics

let require condition message = if not condition then failwith message

let () =
  let solar = Scenario.initial Scenario.Solar in
  let initial = solar.bodies in
  let frames = trajectory ~duration:8. ~intervals:960 ~max_step:(1. /. 960.) initial in
  require (Array.length frames = 961 && frames.(960).time = 8.) "wrong timeline length";
  require (frames.(0).bodies = initial) "timeline must start at its initial state";
  let separation frame =
    Materials.kilometers (distance frame.bodies.(0).position frame.bodies.(1).position) in
  require (abs_float (separation frames.(0) -. 147_095_000.) < 10_000.) "Earth should start near perihelion";
  let aphelion = Array.fold_left (fun far frame -> max far (separation frame)) 0. frames in
  require (abs_float (aphelion -. 152_100_000.) < 20_000.) "Earth should reach aphelion";
  let speed = norm (subtract initial.(1).velocity initial.(0).velocity) in
  let kilometers_per_second = Materials.kilometers speed /. (365.25 *. 86_400.) in
  require (abs_float (kilometers_per_second -. 30.29) < 0.02) "perihelion speed should match the Earth reference";
  require (abs_float (spin_hours initial.(1).spin -. 23.9345) < 1e-12) "Earth should use sidereal spin";
  let final = frames.(960) in
  require (distance initial.(1).position final.bodies.(1).position < 0.005)
    "Earth should complete about eight orbits";
  Array.iter
    (fun frame ->
      require (norm (momentum frame.bodies) < 1e-12) "momentum conservation failed";
      let relative_error = abs_float ((frame.energy -. frames.(0).energy) /. frames.(0).energy) in
      require (relative_error < 1e-7) "Earth orbit energy drift exceeded tolerance")
    frames;
  let binary = (Scenario.initial Scenario.Binary).bodies in
  let binary_next = step ~dt:0.01 binary in
  require (distance binary.(0).position binary_next.(0).position > 0.001)
    "the primary body must respond to gravity too";
  let encounter = (Scenario.initial Scenario.Encounter).bodies in
  let with_third_body = step ~dt:0.02 encounter in
  let without_third_body = step ~dt:0.02 (Array.sub encounter 0 2) in
  require (distance with_third_body.(1).position without_third_body.(1).position > 1e-5)
    "adding a third body must change the other planet's path";
  let next = step ~dt:0.002 initial in
  let previous = step ~dt:(-0.002) next in
  require (distance previous.(1).position initial.(1).position < 1e-12)
    "leapfrog should be time reversible to numerical precision";
  let invalid : Scenario.planet =
    { name = "Invalid"; kind = Scenario.Planet; mass = nan; size = Scenario.Radius 0.001
    ; parent = 0; distance = 1.3; phase = 0.; spin_hours = 0.
    }
  in
  require (Result.is_error (Scenario.add solar invalid)) "non-finite mass should be rejected";
  let model = Session.make Scenario.Encounter in
  let run = Session.update model Session.Start in
  let { Scenario.duration; intervals; max_step } = model.timeline in
  let width = Replay.width (Array.length model.initial.bodies) in
  let solver = prepare ~duration ~intervals ~max_step model.initial.bodies in
  let chunk count =
    let data = Replay.buffer (count * width) in
    for frame = 0 to count - 1 do
      next_frame solver;
      write_frame solver (fun i value -> data.{(frame * width) + i} <- value)
    done;
    data
  in
  let first = chunk 400 in
  require (Session.update run (Session.Receive (2, first, [], [])) == run) "reject out-of-order chunks";
  let run = Session.update run (Session.Receive (1, first, [], [])) in
  require (Session.update run (Session.Receive (1, first, [], [])) == run) "reject duplicate chunks";
  let at_frame = Session.update run (Session.Seek 400) in
  let frame = Session.current at_frame in
  let direct = trajectory ~duration ~intervals ~max_step model.initial.bodies in
  require (frame = direct.(400)) "streamed frame must match the direct solver";
  let beyond = Session.update run (Session.Seek 900) in
  require (Session.current beyond = frame) "seeking beyond buffered frames must clamp";
  let rewind = Session.update at_frame Session.Restart in
  require (Session.current rewind = model.initial) "restart must restore the initial condition";
  let revisit = Session.update rewind (Session.Seek 400) in
  require (Session.current revisit = frame) "seeking must replay the stored snapshot";
  let rest = chunk (intervals - 400) in
  let done_ = Session.update run (Session.Receive (401, rest, [], [])) in
  let last = Session.update done_ (Session.Seek intervals) in
  require (Session.current last = direct.(intervals)) "last streamed frame must match the direct solver";
  let cancelled = Session.update done_ (Session.Load Scenario.Solar) in
  require (Session.update cancelled (Session.Receive (401, rest, [], [])) == cancelled)
    "a cancelled replay must ignore later chunks"
