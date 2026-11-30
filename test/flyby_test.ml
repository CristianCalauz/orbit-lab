open Orbit
open Physics

let require condition message = if not condition then failwith message
let km_s speed = Maneuver.speed_km_s { x = speed; y = 0. }

let capture (model : Session.t) max_step =
  let { Scenario.duration; intervals; _ } = model.timeline in
  let track = Replay.create ~duration ~intervals ~recipes:[] model.initial in
  require (Flyby.analyze track Behind = None) "a partial replay must not invent a departure";
  let run = prepare ~duration ~intervals ~max_step model.initial.bodies in
  let width = Replay.width (Array.length model.initial.bodies) in
  let frames = Replay.buffer (width * intervals) in
  for frame = 1 to intervals do
    next_frame run;
    write_frame run (fun index value -> frames.{((frame - 1) * width) + index} <- value)
  done;
  require (take_impacts run = [] && Replay.append track ~start:1 ~impacts:[] frames)
    "the flyby should produce a complete replay without collisions";
  track

let inspect track side =
  let pass = Option.get (Flyby.analyze track side) in
  let first = pass.approach and closest = pass.closest and last = pass.departure in
  require (first.frame = 0 && first.frame < closest.frame && closest.frame < last.frame
           && abs_float (first.distance -. Flyby.checkpoint_distance) < 1e-12
           && last.distance >= first.distance && last.distance -. first.distance < 0.0003
           && (Option.get (Flyby.read track side ~frame:(last.frame - 1))).distance < first.distance)
    "departure should be the first saved frame after recrossing the incoming distance";
  require (closest.distance > 0.014 && closest.distance < 0.016
           && km_s closest.giant_speed > 13.
           && abs_float (km_s last.giant_speed -. km_s first.giant_speed) < 0.02)
    "the planet-relative speed should peak near the flyby and approach its initial value at departure";
  let solar_delta = km_s last.sun_speed -. km_s first.sun_speed in
  let expected = match side with Flyby.Behind -> 5.37 | Ahead -> -7.46 in
  require (abs_float (solar_delta -. expected) < 0.04)
    (Printf.sprintf "unexpected Sun-relative change for %s Giant (%.4f km/s)" (Flyby.key side) solar_delta);
  pass

let () =
  let model = Session.make Scenario.Flyby_demo in
  let behind = Flyby.probe_id Behind and ahead = Flyby.probe_id Ahead in
  require (Session.experiment model = Flyby && model.selected = behind && model.followed = Some Flyby.giant_id
           && is_tracer model.initial.bodies.(behind) && is_tracer model.initial.bodies.(ahead))
    "the experiment should start with two massless probes in a planet-centered view";
  let max_step = model.timeline.max_step in
  let standard = capture model max_step and fine = capture model (max_step /. 2.) in
  let first = inspect standard Behind and second = inspect standard Ahead in
  require (first.approach.sun_speed = second.approach.sun_speed && first.approach.giant_speed = second.approach.giant_speed)
    "both flybys should start with the same speed in each reference frame";
  List.iter (fun side ->
    let pass = inspect standard side and finer = inspect fine side in
    require (pass.closest.frame = finer.closest.frame && pass.departure.frame = finer.departure.frame
             && abs_float (pass.closest.distance -. finer.closest.distance) < 1e-7
             && abs_float (km_s pass.departure.sun_speed -. km_s finer.departure.sun_speed) < 0.001)
      "the measured flyby should converge when the step size is halved")
    Flyby.sides;
  let snapshot = { (Session.shared_setup model) with frame = Some second.departure.frame; selected = ahead } in
  List.iter (fun compact ->
    match Shared_setup.decode (Shared_setup.encode ~compact snapshot) with
    | Error message -> failwith message
    | Ok saved ->
      let restored = Session.update (Session.make Scenario.Solar) (Session.Load_shared saved) in
      require (restored.followed = Some Flyby.giant_id && Session.experiment restored = Flyby)
        "the experiment and planet-centered view should restore for either selected probe")
    [ true; false ];
  require (Session.experiment (Session.update model (Session.Remove behind)) = Session.Sandbox)
    "editing a probe should hide the built-in measurement"
