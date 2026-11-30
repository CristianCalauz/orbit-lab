open Orbit
open Physics

let require condition message = if not condition then failwith message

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
    require (hit.time > 0. && hit.time < duration) "the swept crossing must be detected within the step";
    require (hit.remnant.id = 24 && hit.remnant.mass = 2e-14) "remnant must have a fresh id and the combined mass";
    require (distance (momentum bodies) (momentum [| hit.remnant |]) < 1e-23)
      "collision did not conserve linear momentum";
    require (abs_float (angular_momentum bodies -. angular_momentum [| hit.remnant |]) < 1e-23)
      "collision did not conserve angular momentum";
    hit
  | _ -> failwith "expected exactly one impact"

let test_physics () =
  let head_on = run_crossing 0. 0. in
  require (head_on.remnant.spin = 0. && head_on.kinetic_loss > 0.) "a head-on impact should lose kinetic energy";
  let glancing = run_crossing 0.0018 (spin_from_hours 72.) in
  require (glancing.remnant.spin <> 0. && glancing.kinetic_loss >= 0.)
    "a glancing merger should rotate without creating kinetic energy";
  let expanded = run_crossing 0.00199 0. in
  require (expanded.remnant.radius > Float.cbrt 2. *. 0.001)
    "a grazing remnant should expand to accommodate spin energy";
  let passing = [| world 1 1e-14 (-0.004) 0. 10. 0.; world 2 1e-14 0.004 0.003 (-10.) 0. |] in
  require (Array.length (step ~dt:0.001 passing) = 2) "a near miss must keep both bodies"

let test_replay () =
  let model = Session.make Scenario.Impact_demo in
  let { Scenario.duration; intervals; max_step } = model.timeline in
  let bodies = model.initial.bodies in
  let run = prepare ~duration ~intervals ~max_step bodies in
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
  let event =
    match Replay.events track with [ event ] -> event | _ -> failwith "expected one preset merger"
  in
  let before = Replay.sample track (event.frame - 1) and after = Replay.sample track event.frame in
  require (Array.length before.bodies = 2 && Array.length after.bodies = 1)
    "saved frames must reflect the impact topology";
  require (after.bodies.(0).id = event.remnant.id && after.bodies.(0).spin = event.remnant.spin)
    "remnant identity or spin changed in replay";
  let inventory = Option.get (Replay.remnant_inventory track event.remnant.id) in
  let iron = List.assoc Materials.Iron inventory.known in
  let carbon = List.assoc Materials.Carbon inventory.known in
  require (abs_float (iron -. (0.9 *. bodies.(0).mass)) < 1e-18) "iron mass changed in the merger";
  require (abs_float (carbon -. (0.1 *. bodies.(1).mass)) < 1e-18) "carbon mass changed in the merger";
  require (Replay.position track ~frame:(event.frame - 1) ~body:event.remnant.id = None
           && Replay.position track ~frame:event.frame ~body:event.first.id = None)
    "replay must not draw historical positions under a different body id";
  require (Replay.resolve track ~frame:(event.frame - 1) event.remnant.id = Some event.first.id
           && Replay.resolve track ~frame:event.frame event.second.id = Some event.remnant.id)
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
    require (first.remnant.id = 13 && second.remnant.id = 14)
      "each merger should get a fresh identity, even at the same time"
  | _ -> failwith "expected two ordered mergers"

let () =
  test_physics ();
  test_replay ();
  test_simultaneous_contacts ()
