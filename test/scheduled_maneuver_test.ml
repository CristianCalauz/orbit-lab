open Orbit
open Physics

let require condition message = if not condition then failwith message
let near expected actual = abs_float (actual -. expected) < 1e-10
let track (model : Session.t) = match model.mode with Replay replay -> replay.track | Setup -> assert false

let solve (model : Session.t) =
  let { Scenario.duration; intervals; max_step } = model.timeline in
  let width = Replay.width (Array.length model.initial.bodies) in
  let data = Replay.buffer (width * intervals) in
  let run = prepare ~collision:model.collision ~maneuvers:model.maneuvers ~duration ~intervals ~max_step model.initial.bodies in
  let impacts = ref [] in
  for frame = 1 to intervals do
    next_frame run;
    List.iter (fun impact -> impacts := (frame, impact) :: !impacts) (take_impacts run);
    write_frame run (fun offset value -> data.{((frame - 1) * width) + offset} <- value)
  done;
  data, List.rev !impacts, take_maneuvers run

let receive model (data, impacts, maneuver) = Session.update model (Receive (1, data, impacts, maneuver))

let test_schedule () =
  let setup = Session.make Scenario.Solar in
  let baseline_data = solve setup in
  let original = receive (Session.update setup Start) baseline_data in
  let frame = 240 in
  let original = Session.update original (Seek frame) in
  let original_track = track original in
  let planned = Session.update original (Change_velocity (0, Along_velocity, 3.)) in
  let plan = List.hd planned.maneuvers in
  require (plan.frame = frame && plan.body_id = original.selected && planned.initial == original.initial
           && near 3. (Maneuver.speed_km_s plan.delta))
    "the command uses the paused state and preserves the original initial conditions";
  require (track planned != original_track && (Session.current planned).time = 0.)
    "changing the timeline starts a fresh calculation";
  let data, impacts, maneuver = solve planned in
  require (receive planned (data, impacts, []) == planned && Replay.available (track planned) = 0)
    "a missing event cannot publish a partial scheduled result";
  let ready = receive planned (data, impacts, maneuver) in
  let result = track ready in
  require ((Session.shared_setup ready).frame = Some frame && ready.selected = original.selected
           && Session.update ready (Tick 8) == ready)
    "the new run resumes at the scheduled frame and stays paused";
  for index = 0 to frame - 1 do
    require (Replay.sample result index = Replay.sample original_track index)
      "frames before the maneuver must match the original replay"
  done;
  let before = Replay.sample original_track frame and after = Replay.sample result frame in
  let selected = before.bodies.(1) and edited = after.bodies.(1) in
  require (before.bodies.(0) = after.bodies.(0) && { edited with velocity = selected.velocity } = selected
           && edited.velocity = add selected.velocity plan.delta)
    "at the maneuver frame only the target velocity changes";
  require (Replay.position result ~frame:(frame + 1) ~body:edited.id <>
           Replay.position original_track ~frame:(frame + 1) ~body:edited.id)
    "the next frame integrates the edited motion";
  (match Replay.maneuver_event result ~frame with
   | Some { frame = at; outcome = Applied change } ->
     require (at = frame && near (after.energy -. before.energy) change
              && near change (Replay.energy_change result frame) && Replay.energy_change result (frame - 1) = 0.)
       "energy correction starts with the maneuver and equals the actual kinetic change"
   | _ -> failwith "expected a recorded maneuver");
  require (near (Option.get (Replay.energy_drift original_track ~frame)) (Option.get (Replay.energy_drift result ~frame)))
    "applying the maneuver does not look like integration drift";
  let comparison = Maneuver_comparison.create ~original:original_track ~modified:result plan in
  Maneuver_comparison.refresh comparison;
  let widest = Option.get (Maneuver_comparison.widest comparison) in
  let expected = ref (frame, 0.) in
  for index = frame to Replay.intervals result do
    let first = (Replay.sample original_track index).bodies.(1) in
    let second = (Replay.sample result index).bodies.(1) in
    let gap = distance first.position second.position in
    if gap > snd !expected then expected := index, gap
  done;
  require (widest.frame = fst !expected && near widest.distance (snd !expected))
    "the comparison peak matches a scan of the actual scheduled and original positions";
  let removed = receive (Session.update ready (Remove_maneuvers_from frame)) baseline_data in
  require (removed.maneuvers = [] && (Session.shared_setup removed).frame = Some frame
           && Session.current removed = Session.current original)
    "removing the maneuver restores the original paused replay";
  let editing = Session.update ready Edit in
  require (editing.maneuvers = [ plan ] && (Session.update editing (Set_collision Elastic)).maneuvers = [])
    "editing the collision rule clears a plan made against the old setup";
  let snapshot = Session.shared_setup (Session.update ready (Seek (frame + 7))) in
  List.iter (fun collision ->
    let saved = { snapshot with collision } in
    List.iter (fun compact ->
      match Shared_setup.decode (Shared_setup.encode ~compact saved) with
      | Error reason -> failwith reason
      | Ok restored ->
        let session = Session.update setup (Load_shared restored) in
        require (restored.frame = saved.frame && restored.maneuvers = saved.maneuvers
                 && restored.system.bodies = saved.system.bodies && session.collision = collision && session.maneuvers = [ plan ])
          "version 3 links and files preserve the schedule and both collision rules")
      [ true; false ])
    [ Merge; Elastic ]

let test_contact_order () =
  let setup = Session.make Scenario.Impact_demo in
  let _, impacts, _ = solve setup in
  match impacts with
  | [ frame, { outcome = Merger remnant; first_slot; _ } ] ->
    let original = setup.initial.bodies.(first_slot) in
    let attempt body_id delta =
      let _, _, events = solve { setup with maneuvers = [ { frame; body_id; delta } ] } in
      match events with [ event ] -> event.outcome | _ -> failwith "missing maneuver result"
    in
    require (attempt original.id { x = 0.01; y = 0. } = Body_missing)
      "the maneuver must not be redirected to a remnant when its original target retires";
    (match attempt remnant.id { x = 0.01; y = 0. } with
     | Applied _ -> ()
     | _ -> failwith "a newly formed remnant can be the explicit target");
    require (attempt remnant.id { x = 1e8; y = 0. } = Velocity_out_of_range)
      "an unreadable resulting velocity is skipped without changing the frame";
    let delta = { x = 0.01; y = 0. } in
    let maneuvers = [ { frame; body_id = original.id; delta }; { frame = frame + 1; body_id = remnant.id; delta } ] in
    let _, _, events = solve { setup with maneuvers } in
    (match events with
     | [ { outcome = Body_missing; _ }; { outcome = Applied _; _ } ] -> ()
     | _ -> failwith "a skipped command does not prevent later commands from running")
  | _ -> failwith "expected the impact fixture to produce one merger"

let test_comparison () =
  let initial = (Session.make Scenario.Solar).initial in
  let original = Replay.create ~duration:4. ~intervals:4 ~recipes:[] initial in
  let modified = Replay.create ~duration:4. ~intervals:4 ~recipes:[] initial in
  let plan : Physics.maneuver = { frame = 2; body_id = 1; delta = { x = 0.; y = 1. } } in
  let comparison = Maneuver_comparison.create ~original ~modified plan in
  let append track frame ?(impacts = []) x =
    let data = Replay.buffer (Replay.width 2) in
    Bigarray.Array1.fill data 0.;
    data.{5} <- x;
    require (Replay.append track ~start:frame ~impacts data) "the comparison fixture should append";
    Maneuver_comparison.refresh comparison
  in
  let separation frame =
    Maneuver_comparison.separation (Maneuver_comparison.positions comparison ~frame)
  in
  append original 1 0.;
  append original 2 1.;
  append modified 1 8.;
  require (Maneuver_comparison.available comparison = 1 && separation 2 = None
           && Maneuver_comparison.widest comparison = None)
    "the slower replay limits positions and the peak begins at the maneuver";
  append modified 2 4.;
  append original 3 2.;
  append modified 3 5.;
  let remnant = { initial.bodies.(0) with id = 2; mass = 1. +. initial.bodies.(1).mass } in
  let contact =
    { time = 3.8; first_slot = 0; second_slot = 1; outcome = Merger remnant; kinetic_loss = 0.; energy_change = 0. }
  in
  append original 4 ~impacts:[ 4, contact ] 99.;
  append modified 4 10.;
  require (separation 2 = Some 3. && separation 4 = None
           && Maneuver_comparison.widest comparison = Some { frame = 2; distance = 3. })
    "a merger ends one path, and equally wide separations use the earliest shared frame";
  let pair = Maneuver_comparison.positions comparison ~frame:4 in
  let bounds = Option.get (Maneuver_comparison.bounds comparison) in
  require (pair.original = None && pair.modified = Some { x = 10.; y = 0. } && near 10. bounds.maximum.x)
    "the visible path continues to contribute to plot bounds after the other target disappears"

let test_sequence () =
  let setup = Session.make Scenario.Solar in
  let original_data = solve setup in
  let original = receive (Session.update setup Start) original_data in
  let first_command = Session.Change_velocity (0, Along_velocity, 3.) in
  let first = Session.update (Session.update original (Seek 240)) first_command in
  let first_data = solve first in
  let first = receive first first_data in
  require (Session.update first first_command == first) "the next maneuver requires a later frame";
  let first = Session.update first (Seek 241) in
  let second = Session.update first (Change_velocity (0, Against_velocity, 1.)) in
  let data, impacts, events = solve second in
  require ((List.map (fun (event : Physics.maneuver_event) -> event.frame) events) = [ 240; 241 ])
    "multiple results are emitted in order in one packet";
  require (receive second (data, impacts, List.rev events) == second
           && receive second (data, impacts, List.tl events) == second
           && Replay.available (track second) = 0)
    "an invalid event packet leaves the replay intact";
  let second = receive second (data, impacts, events) in
  let reference = track first and modified = track second in
  let old = Replay.sample reference 241 and new_ = Replay.sample modified 241 in
  require (Replay.sample reference 240 = Replay.sample modified 240
           && old.bodies.(1).position = new_.bodies.(1).position
           && Replay.velocity reference ~frame:241 ~body:1 <> Replay.velocity modified ~frame:241 ~body:1)
    "later commands preserve the preceding replay and act on the state left by earlier commands";
  require (near (new_.energy -. old.energy) (Replay.energy_change modified 241 -. Replay.energy_change reference 241)
           && near (Option.get (Replay.energy_drift reference ~frame:241)) (Option.get (Replay.energy_drift modified ~frame:241)))
    "the signed energy changes of multiple commands accumulate from their own frames";
  let snapshot = Session.shared_setup second in
  List.iter (fun compact ->
    match Shared_setup.decode (Shared_setup.encode ~compact snapshot) with
    | Ok decoded ->
      let restored = receive (Session.update setup (Load_shared decoded)) (data, impacts, events) in
      require (decoded.maneuvers = snapshot.maneuvers && Session.current restored = Session.current second)
        "the version 4 archive restores the whole sequence and paused frame"
    | Error reason -> failwith reason) [ true; false ];
  let trimmed = receive (Session.update second (Remove_maneuvers_from 241)) first_data in
  require (trimmed.maneuvers = first.maneuvers && Session.current trimmed = Session.current first)
    "removing the last maneuver preserves the earlier plan";
  let cleared = receive (Session.update second (Remove_maneuvers_from 240)) original_data in
  require (cleared.maneuvers = [] && Session.current cleared = Replay.sample (track original) 241)
    "removing an earlier maneuver also removes its successors"

let test_playback_ticks () =
  let setup = Session.make Scenario.Solar in
  let data, impacts, maneuvers = solve setup in
  let width = Replay.width (Array.length setup.initial.bodies) in
  let split = 13 in
  let partial = Bigarray.Array1.sub data 0 (split * width) in
  let remaining = Bigarray.Array1.sub data (split * width) ((setup.timeline.intervals - split) * width) in
  let early, later = List.partition (fun (frame, _) -> frame <= split) impacts in
  let check (model : Session.t) index playing message =
    match model.mode with
    | Replay replay -> require (replay.index = index && replay.playing = playing) message
    | Setup -> failwith message
  in
  let started = Session.update setup Start in
  require (Session.update started (Tick 3) == started) "elapsed ticks wait for the first solver batch";
  let ready = Session.update started (Receive (1, partial, early, [])) in
  List.iter (fun speed ->
    let next = Session.update (Session.update ready (Speed speed)) (Tick 3) in
    check next (3 * speed) true "elapsed ticks advance at the selected rate";
    require (Session.update next (Tick 0) == next) "zero elapsed ticks preserve the model")
    [ 1; 2; 4 ];
  let waiting = Session.update (Session.update ready (Speed 4)) (Tick max_int) in
  check waiting split true "catch-up stops at the available frontier and keeps playback active";
  require (Session.update waiting (Tick 3) == waiting) "elapsed ticks cannot outrun a solver batch";
  let resumed = Session.update waiting (Receive (split + 1, remaining, later, maneuvers)) in
  check (Session.update resumed (Tick 2)) (split + 8) true "playback advances when the remaining frames arrive";
  let finished = Session.update resumed (Tick max_int) in
  check finished setup.timeline.intervals false "catch-up pauses at the last saved frame";
  require (Session.update finished (Tick 3) == finished) "elapsed ticks leave a paused replay unchanged";
  check (Session.update finished Toggle_play) 0 true "playing from the last saved frame restarts the replay"

let () =
  test_schedule ();
  test_contact_order ();
  test_comparison ();
  test_sequence ();
  test_playback_ticks ()
