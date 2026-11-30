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
  let { Scenario.duration; intervals; max_step } = Scenario.timeline Scenario.Moon_demo system in
  let frames = trajectory ~duration ~intervals ~max_step system.bodies in
  let finer = trajectory ~duration ~intervals ~max_step:(max_step /. 2.) system.bodies in
  let period_days frames = 365.25 *. first_revolution frames in
  let radius = norm (relative_moon frames.(0)) in
  let reference = 365.25 *. sqrt (radius ** 3. /. (system.bodies.(0).mass +. system.bodies.(1).mass)) in
  require (abs_float (period_days frames -. reference) < 0.01) "moon period disagrees with Kepler's law";
  require (abs_float (period_days frames -. 27.3217) < 0.1) "moon period should be near 27.32 days";
  require (abs_float (period_days frames -. period_days finer) < 0.01)
    "moon period did not converge with a smaller step";
  Array.iter
    (fun frame ->
      require (abs_float (norm (relative_moon frame) /. radius -. 1.) < 0.001)
        "moon orbit drifted more than 0.1% in radius")
    frames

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

let () =
  test_moon ();
  test_tracers ();
  test_creation ()
