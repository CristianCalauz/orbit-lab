open Orbit
open Physics

let require condition message = if not condition then failwith message
let merged (hit : impact) =
  match hit.outcome with Merger body -> body | Elastic_rebound _ | Breakup _ -> failwith "expected a merger"

let world id mass x y vx spin =
  { id; name = "World"; mass; radius = 0.001
  ; position = { x; y }; velocity = { x = vx; y = 0. }; spin; phase = 0.
  }

let run_crossing offset spin =
  let bodies =
    [| world 10 1e-14 (-0.004) 0. 10. spin
     ; world 23 1e-14 0.004 offset (-10.) 0.
    |]
  in
  let duration = 0.001 in
  let run = prepare ~duration ~intervals:1 ~max_step:duration bodies in
  next_frame run;
  match take_impacts run with
  | [ hit ] ->
    let remnant = merged hit in
    require (hit.time > 0. && hit.time < duration) "the swept crossing must be detected within the step";
    require (remnant.id = 24 && remnant.mass = 2e-14) "remnant must have a fresh id and the combined mass";
    require (distance (momentum bodies) (momentum [| remnant |]) < 1e-23)
      "collision did not conserve linear momentum";
    require (abs_float (angular_momentum bodies -. angular_momentum [| remnant |]) < 1e-23)
      "collision did not conserve angular momentum";
    hit
  | _ -> failwith "expected exactly one impact"

let test_physics () =
  let head_on = run_crossing 0. 0. in
  require ((merged head_on).spin = 0. && head_on.kinetic_loss > 0.) "a head-on impact should lose kinetic energy";
  let glancing = run_crossing 0.0018 (spin_from_hours 72.) in
  require ((merged glancing).spin <> 0. && glancing.kinetic_loss >= 0.)
    "a glancing merger should rotate without creating kinetic energy";
  let expanded = run_crossing 0.00199 0. in
  require ((merged expanded).radius > Float.cbrt 2. *. 0.001)
    "a grazing remnant should expand to accommodate spin energy";
  let passing = [| world 1 1e-14 (-0.004) 0. 10. 0.; world 2 1e-14 0.004 0.003 (-10.) 0. |] in
  require (Array.length (step ~dt:0.001 passing) = 2) "a near miss must keep both bodies"

let impact_replay ?(step_scale = 1.) ?(preset = Scenario.Impact_demo) collision =
  let model = Session.make preset in
  let { Scenario.duration; intervals; max_step } = model.timeline in
  let bodies = model.initial.bodies in
  let run = prepare ~collision ~duration ~intervals ~max_step:(max_step *. step_scale) bodies in
  let width = Replay.width (Array.length bodies) in
  let data = Replay.buffer (width * intervals) in
  let events = ref [] in
  for frame = 1 to intervals do
    next_frame run;
    List.iter (fun impact -> events := (frame, impact) :: !events) (take_impacts run);
    write_frame run (fun index value -> data.{((frame - 1) * width) + index} <- value)
  done;
  let track = Replay.create ~duration ~intervals ~recipes:model.system.recipes model.initial in
  require (Replay.append track ~start:1 ~impacts:(List.rev !events) data) "impact packet should append";
  bodies, track

let test_replay () =
  let bodies, track = impact_replay Merge in
  let event =
    match Replay.events track with [ event ] -> event | _ -> failwith "expected one preset merger"
  in
  let remnant = Option.get (Replay.remnant event) in
  let before = Replay.sample track (event.frame - 1) and after = Replay.sample track event.frame in
  require (Array.length before.bodies = 2 && Array.length after.bodies = 1)
    "saved frames must reflect the impact topology";
  require (after.bodies.(0).id = remnant.id && after.bodies.(0).spin = remnant.spin)
    "remnant identity or spin changed in replay";
  let inventory = Option.get (Replay.remnant_inventory track remnant.id) in
  let iron = List.assoc Materials.Iron inventory.known in
  let carbon = List.assoc Materials.Carbon inventory.known in
  require (abs_float (iron -. (0.9 *. bodies.(0).mass)) < 1e-18) "iron mass changed in the merger";
  require (abs_float (carbon -. (0.1 *. bodies.(1).mass)) < 1e-18) "carbon mass changed in the merger";
  require (Replay.position track ~frame:(event.frame - 1) ~body:remnant.id = None
           && Replay.position track ~frame:event.frame ~body:event.first.id = None)
    "replay must not draw historical positions under a different body id";
  let check_positions ~first ~last body =
    let visited = ref [] in
    Replay.iter_positions track ~body ~first ~last (fun frame point -> visited := (frame, point) :: !visited);
    let expected = List.init (max 0 (last - first + 1)) (fun offset -> first + offset)
      |> List.filter_map (fun frame -> Option.map (fun point -> frame, point) (Replay.position track ~frame ~body)) in
    require (List.rev !visited = expected) "trail positions must agree with individual reads over each body lifetime"
  in
  List.iter (check_positions ~first:(-1) ~last:(Replay.available track + 1))
    [ event.first.id; event.second.id; remnant.id; -1 ];
  check_positions ~first:event.frame ~last:(event.frame - 1) remnant.id;
  require (Replay.resolve track ~frame:(event.frame - 1) remnant.id = Some event.first.id
           && Replay.resolve track ~frame:event.frame event.second.id = Some remnant.id)
    "the inspector must follow the lineage across a merge";
  require (Replay.energy_change track (event.frame - 1) = 0.
           && Replay.energy_change track event.frame = event.impact.energy_change)
    "energy bookkeeping must change only at the stored event"

let test_simultaneous_contacts () =
  let bodies =
    [| world 10 1e-14 0. 0. 0. 0.
     ; world 11 1e-14 0.0015 0. 0. 0.
     ; world 12 1e-14 0.003 0. 0. 0.
    |]
  in
  let run = prepare ~duration:0.0001 ~intervals:1 ~max_step:0.0001 bodies in
  next_frame run;
  match take_impacts run with
  | [ first; second ] ->
    require (first.time = 0. && second.time = 0.) "simultaneous contacts should share a timestamp";
    require (first.first_slot = 0 && first.second_slot = 1
             && second.first_slot = 0 && second.second_slot = 2)
      "equal-time contacts should be processed in stable slot order";
    require ((merged first).id = 13 && (merged second).id = 14)
      "each merger should get a fresh identity, even at the same time"
  | _ -> failwith "expected two ordered mergers"

let test_rebound () =
  let first = world 10 1e-14 (-0.004) 0. 10. 5. in
  let second = world 23 2e-14 0.004 0. (-10.) (-3.) in
  let initial = [| first; second |] in
  let duration = 0.001 in
  let run = prepare ~collision:Elastic ~duration ~intervals:1 ~max_step:duration initial in
  next_frame run;
  (match take_impacts run with
   | [ { outcome = Elastic_rebound { normal_speed }; time; kinetic_loss = 0.; energy_change = 0.; _ } ] ->
     require (abs_float (normal_speed -. 20.) < 1e-9 && time > 0. && time < duration)
       "the crossing should have one elastic impulse at contact"
   | _ -> failwith "expected one elastic rebound");
  let after = step ~collision:Elastic ~dt:duration initial in
  require (Array.length after = 2 && after.(0).id = first.id && after.(1).id = second.id
           && after.(0).spin = first.spin && after.(1).spin = second.spin)
    "an elastic impulse must keep both identities and their spins";
  require (abs_float (after.(0).velocity.x +. (50. /. 3.)) < 1e-9
           && abs_float (after.(1).velocity.x -. (10. /. 3.)) < 1e-9)
    "the unequal-mass head-on rebound should match the analytic velocities";
  let glancing = [| first; { second with position = { second.position with y = 0.0018 } } |] in
  let after = step ~collision:Elastic ~dt:duration glancing in
  require (overlap after = None && distance (momentum after) (momentum glancing) < 1e-23
           && abs_float (energy after -. energy glancing) < 1e-20
           && abs_float (angular_momentum after -. angular_momentum glancing) < 1e-23)
    "a glancing rebound should conserve linear momentum, angular momentum, and energy";
  let departing = [| world 10 1e-14 0. 0. (-1.) 0.; world 23 2e-14 0.002 0. 1. 0. |] in
  let run = prepare ~collision:Elastic ~duration ~intervals:1 ~max_step:duration departing in
  next_frame run;
  require (take_impacts run = []) "touching bodies moving apart should not bounce again"

let test_elastic_contacts_at_same_time () =
  let initial = [| world 10 1e-30 0. 0. 10. 0.; world 11 1e-30 0.002 0. 0. 0.; world 12 1e-30 0.004 0. 0. 0. |] in
  let duration = 0.001 in
  let run = prepare ~collision:Elastic ~duration ~intervals:1 ~max_step:duration initial in
  next_frame run;
  (match take_impacts run with
   | first :: second :: _ ->
     require (first.time = 0. && second.time = 0. && first.first_slot = 0 && first.second_slot = 1
              && second.first_slot = 1 && second.second_slot = 2)
       "touching contacts should resolve in stable order within a drift"
   | _ -> failwith "expected both touching pairs to rebound");
  let after = step ~collision:Elastic ~dt:duration initial in
  require (abs_float (after.(2).velocity.x -. 10.) < 1e-10 && overlap after = None)
    "simultaneous contacts should transmit the impulse and separate"

let test_rebound_replay () =
  let initial, track = impact_replay Elastic in
  let events = Replay.events track in
  let first = List.hd events in
  require (Replay.event_count track = List.length events && Replay.recent_events track 1 = [ List.hd (List.rev events) ])
    "the event list should retain chronological order";
  List.iter (fun event ->
    require (Replay.remnant event = None && Replay.energy_change track event.Replay.frame = 0.)
      "rebounds should keep the same layout and require no energy correction") events;
  let saved = Replay.sample track first.frame in
  require (Array.length saved.bodies = Array.length initial && Replay.resolve track ~frame:first.frame first.first.id = Some first.first.id)
    "the rebound must keep both bodies in the saved frame";
  let _, finer = impact_replay ~step_scale:0.5 Elastic in
  let finer_impact = List.hd (Replay.events finer) in
  let speed (event : Replay.event) =
    match event.impact.outcome with Elastic_rebound { normal_speed } -> normal_speed | _ -> failwith "expected rebound"
  in
  require (first.frame = finer_impact.frame && abs_float (speed first /. speed finer_impact -. 1.) < 0.01)
    "a finer integration step should preserve the contact frame and normal speed";
  let drift track = abs_float (Option.get (Replay.energy_drift track ~frame:first.frame)) in
  require (drift track < 1.1 && drift finer < 0.6)
    (Printf.sprintf "unexpected energy drift around rebound: %g%% and %g%%" (drift track) (drift finer))

let test_fragmentation () =
  let initial, track = impact_replay ~preset:Scenario.Fragmentation_demo Fragmentation in
  let event, remnant, debris =
    match Replay.events track with
    | [ ({ impact = { outcome = Breakup { remnant; debris }; _ }; _ } as event) ] -> event, remnant, debris
    | _ -> failwith "expected one high-speed breakup"
  in
  let before = Replay.sample track (event.frame - 1) and after = Replay.sample track event.frame in
  require (remnant.id = 2 && debris.id = 3 && remnant.mass > debris.mass && event.impact.kinetic_loss > 0.)
    "the large remnant and debris must have distinct identities and positive dissipated energy";
  require (Array.map (fun body -> body.id) before.bodies = [| 0; 1 |]
           && Array.map (fun body -> body.id) after.bodies = [| 2; 3 |]
           && overlap after.bodies = None)
    "both replay slots must change occupants without overlap";
  require (abs_float (remnant.mass +. debris.mass -. initial.(0).mass -. initial.(1).mass) < 1e-20
           && distance (momentum initial) (momentum after.bodies) < 1e-19
           && abs_float (angular_momentum initial -. angular_momentum after.bodies) < 1e-20)
    "a breakup must conserve mass and linear and angular momentum";
  let first = Option.get (Replay.remnant_inventory track remnant.id) in
  let second = Option.get (Replay.remnant_inventory track debris.id) in
  let material = List.assoc Materials.Iron (Materials.combine first second).known in
  require (abs_float (material -. (0.9 *. initial.(0).mass)) < 1e-18
           && Replay.resolve track ~frame:(event.frame - 1) debris.id = Some 1
           && Replay.resolve track ~frame:event.frame 0 = Some remnant.id
           && Replay.energy_change track event.frame = event.impact.energy_change)
    "fragment replays must preserve material inventory, slot lineage, and energy correction";
  let slow = [| world 0 1e-7 (-0.001) 0. 0.01 0.; world 1 1e-7 0.001 0. (-0.01) 0. |] in
  let after_slow = step ~collision:Fragmentation ~dt:0.0001 slow in
  require (Array.length after_slow = 1 && after_slow.(0).mass = 2e-7)
    "a sub-escape-speed impact should merge under the fragmentation rule";
  let open Session in
  let setup = make Scenario.Fragmentation_demo |> shared_setup in
  require (setup.collision = Fragmentation) "the high-speed preset should activate fragmentation";
  let stored = { setup with frame = Some event.frame; selected = debris.id } in
  List.iter (fun compact ->
    match Shared_setup.decode (Shared_setup.encode ~compact stored) with
    | Ok restored ->
      require (restored.collision = Fragmentation && restored.preset = stored.preset
               && restored.frame = stored.frame && restored.selected = debris.id
               && restored.system.bodies = stored.system.bodies)
        "a saved fragmentation replay must restore the collision rule and selected debris"
    | Error message -> failwith message)
    [ true; false ]

let () =
  test_physics ();
  test_replay ();
  test_simultaneous_contacts ();
  test_rebound ();
  test_elastic_contacts_at_same_time ();
  test_rebound_replay ();
  test_fragmentation ()
