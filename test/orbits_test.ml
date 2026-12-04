open Orbit
open Physics

let require condition message = if not condition then failwith message

let relative_moon (sample : sample) =
  subtract sample.bodies.(1).position sample.bodies.(0).position

let first_revolution frames =
  let rec find i =
    if i >= Array.length frames then failwith "moon did not complete a revolution";
    let before = relative_moon frames.(i - 1) and after = relative_moon frames.(i) in
    if before.y < 0. && after.y >= 0. && after.x > 0. then
      let fraction = -.before.y /. (after.y -. before.y) in
      let start = frames.(i - 1).time and finish = frames.(i).time in
      start +. (fraction *. (finish -. start))
    else find (i + 1)
  in
  find 1

let test_moon () =
  let system = Scenario.initial Scenario.Moon_demo in
  let moon = system.bodies.(1) in
  require (abs_float (Materials.kilometers moon.radius -. 1737.4) < 0.01 &&
    abs_float (spin_hours moon.spin -. 655.720) < 0.001)
    "The Moon should use NASA's mean radius and sidereal spin";
  let { Scenario.duration; intervals; max_step } = Scenario.timeline Scenario.Moon_demo system in
  let frames = trajectory ~duration ~intervals ~max_step system.bodies in
  let finer = trajectory ~duration ~intervals ~max_step:(max_step /. 2.) system.bodies in
  let period_days frames = 365.25 *. first_revolution frames in
  let axis = Materials.au_of_kilometers 384_400. in
  let reference = 365.25 *. sqrt (axis ** 3. /. (system.bodies.(0).mass +. system.bodies.(1).mass)) in
  require (abs_float (period_days frames -. reference) < 0.01) "moon period disagrees with Kepler's law";
  require (abs_float (period_days frames -. 27.3217) < 0.1) "moon period should be near 27.32 days";
  require (abs_float (period_days frames -. period_days finer) < 0.01)
    "moon period did not converge with a smaller step";
  let perigee = Materials.kilometers (norm (relative_moon frames.(0))) in
  let apogee = Array.fold_left (fun far frame -> max far (norm (relative_moon frame))) 0. frames in
  require (abs_float (perigee -. 363_300.) < 50.) "the Moon should start near mean perigee";
  require (abs_float (Materials.kilometers apogee -. 405_500.) < 200.) "the Moon should reach mean apogee"

let test_tracers () =
  let system = Scenario.initial Scenario.Belt_demo in
  require (Array.length system.bodies = 50) "belt should contain two massive bodies and 48 tracers";
  require (Array.for_all is_tracer (Array.sub system.bodies 2 48)) "belt tracers must be massless";
  let massive = Array.sub system.bodies 0 2 in
  let evolved = step ~dt:0.02 system.bodies in
  require (Array.sub evolved 0 2 = step ~dt:0.02 massive)
    "a tracer changed the motion of a massive body";
  let first = system.bodies.(2) in
  let without_giant = step ~dt:0.02 [| massive.(0); first |] in
  require (distance evolved.(2).position without_giant.(1).position > 1e-7)
    "the Giant should perturb the first tracer";
  let without_other_tracers = step ~dt:0.02 [| massive.(0); massive.(1); first |] in
  require (evolved.(2) = without_other_tracers.(2)) "tracers must not interact with each other";
  require (abs_float (energy system.bodies -. energy massive) < 1e-14)
    "tracers must not contribute to system energy"

let test_creation () =
  let open Session in
  let solar = make Scenario.Solar in
  let moon = update (update solar (Set_kind Scenario.Moon)) Add in
  let bodies = moon.initial.bodies in
  require (Array.length bodies = 3 && Scenario.kind moon.system moon.selected = Scenario.Moon)
    "a default moon should be placeable in the Earth preset";
  require (abs_float (distance bodies.(1).position bodies.(2).position -. 0.00257) < 1e-12)
    "the new moon should start around Earth";
  require (moon.timeline.duration < solar.timeline.duration && moon.timeline.max_step < solar.timeline.max_step)
    "the close orbit should select a shorter step and run";
  let focused = update moon Toggle_follow in
  let other = update focused (Select 1) in
  require (other.followed = Some moon.selected) "inspecting Earth should preserve the followed body";
  let removed = update other (Remove moon.selected) in
  require (Option.is_none removed.followed) "a removed body should release the camera";
  let tracer = update (update removed (Set_kind Scenario.Tracer)) Add in
  let body = tracer.initial.bodies.(2) in
  require (is_tracer body && body.radius = 0.) "a new tracer should have no mass or radius";
  let invalid = update tracer (Change (Parent, string_of_int body.id)) |> fun model -> update model Add in
  require (Option.is_some invalid.error) "a tracer must not be used as an orbital primary"

let test_lagrange () =
  let model = Session.make Scenario.Lagrange_demo in
  let { Scenario.duration; intervals; max_step } = model.timeline in
  let frames = trajectory ~duration ~intervals ~max_step model.initial.bodies in
  let displacements sample =
    let find id = Option.get (Session.body_position sample id) in
    let frame = Option.get (Lagrange.frame_at (Session.body_position sample)) in
    let l1 = Lagrange.displacement frame ~equilibrium:Lagrange.l1 (find Lagrange.l1_probe_id) in
    let l4 = Lagrange.displacement frame ~equilibrium:Lagrange.l4 (find Lagrange.l4_probe_id) in
    let secondary = Camera.local frame (find Lagrange.secondary_id) in
    require (abs_float secondary.y < 1e-12 && secondary.x > 0.98 && secondary.x < 1.)
      "the secondary should stay on the positive x-axis in the rotating frame";
    l1, l4
  in
  let l1, l4 = displacements frames.(0) in
  require (abs_float (l1 -. Lagrange.offset) < 1e-12 && abs_float (l4 -. Lagrange.offset) < 1e-12)
    "the probes must receive identical position nudges";
  let peak_l1, peak_l4 =
    Array.fold_left (fun (max_l1, max_l4) frame ->
      let l1, l4 = displacements frame in
      max max_l1 l1, max max_l4 l4) (0., 0.) frames
  in
  require (peak_l1 > 1. && peak_l4 < 0.1)
    (Printf.sprintf "expected a wide L1 departure and bounded L4 motion, got %.5f and %.5f" peak_l1 peak_l4);
  let before = frames.(intervals / 8) in
  let fine = trajectory ~duration:(duration /. 8.) ~intervals:(intervals / 8)
      ~max_step:(max_step /. 2.) model.initial.bodies in
  let l1, l4 = displacements before and finer_l1, finer_l4 = displacements fine.(intervals / 8) in
  require (abs_float (l1 -. finer_l1) < 1e-4 && abs_float (l4 -. finer_l4) < 1e-4)
    "the early probe motion should converge when the step is halved";
  require (Option.is_some model.rotation && Session.experiment model = Session.Lagrange && model.selected = Lagrange.l4_probe_id)
    "the experiment should open in the rotating view with the L4 probe selected";
  let followed = Session.update model Session.Toggle_follow in
  let rotated = Session.update followed Session.Toggle_rotation in
  require (followed.rotation = None && followed.followed = Some Lagrange.l4_probe_id
           && rotated.rotation = model.rotation && rotated.followed = None)
    "the camera should switch cleanly between following and rotating";
  require (Session.experiment (Session.update model (Session.Remove Lagrange.secondary_id)) = Session.Sandbox)
    "editing the baseline must hide the equilibrium comparison";
  let setup = Session.shared_setup model in
  List.iter (fun compact ->
    match Shared_setup.decode (Shared_setup.encode ~compact setup) with
    | Ok saved ->
      require (Session.experiment (Session.update model (Session.Load_shared saved)) = Session.Lagrange)
        "built-in links and full setup files must preserve the Lagrange experiment"
    | Error message -> failwith message) [ true; false ]

let test_camera () =
  let model = Session.make Scenario.Binary in
  let first = model.initial.bodies.(0) and second = model.initial.bodies.(1) in
  let rotating = Session.update model Session.Toggle_rotation in
  let pair = Option.get rotating.rotation in
  let swapped = Session.update rotating (Session.Set_rotation (second.id, first.id)) in
  let reverse = Option.get swapped.rotation in
  let position id = Some (if id = first.id then { x = 4.; y = 7. } else { x = 4.; y = 8. }) in
  let frame = Option.get (Camera.frame_at pair position) and reversed = Option.get (Camera.frame_at reverse position) in
  let point = add frame.origin { x = -2.; y = 3. } in
  let near a b = distance a b < 1e-12 in
  require (near frame.origin { x = 4.; y = 7. +. (second.mass /. (first.mass +. second.mass)) }
           && near frame.origin reversed.origin
           && near (Camera.local frame point) { x = 3.; y = 2. }
           && near (Camera.local reversed point) { x = -3.; y = -2. })
    "the transform must translate by the weighted barycenter and flip both axes when swapped";
  require (Camera.frame_at pair (fun _ -> Some point) = None
           && Camera.frame_at pair (fun id -> if id = first.id then Some point else None) = None)
    "a coincident or unavailable pair must have no projection";
  require (Session.update rotating (Session.Set_rotation (first.id, first.id)) == rotating
           && Session.update rotating (Session.Set_rotation (first.id, 999)) == rotating
           && (Session.update swapped Session.Toggle_rotation).rotation = None
           && (Session.update swapped (Session.Remove second.id)).rotation = None)
    "removing a rotation or submitting an invalid axis must leave valid camera state"

let () =
  test_moon ();
  test_tracers ();
  test_creation ();
  test_lagrange ();
  test_camera ()
