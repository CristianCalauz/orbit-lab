open Orbit
open Comparison
open Physics

let require condition message = if not condition then failwith message

let run ?(step_scale = 1.) multiplier =
  let bodies, track = start multiplier in
  let { Scenario.duration; intervals; max_step } = timeline in
  let run = prepare ~duration ~intervals ~max_step:(max_step *. step_scale) bodies in
  let width = Replay.width (Array.length bodies) in
  let frames = Replay.buffer (width * intervals) in
  for frame = 1 to intervals do
    next_frame run;
    require (take_impacts run = []) "the guided flyby should keep all three bodies";
    write_frame run (fun index value -> frames.{((frame - 1) * width) + index} <- value)
  done;
  require (Replay.append track ~start:1 ~impacts:[] frames) "the replay should accept the run";
  track

let verify_change multiplier =
  let check original variant =
    if original.id = outer then
      require ({ variant with mass = original.mass } = original && variant.mass = outer_mass *. float_of_int (factor multiplier))
        "outer mass should be the only changed initial condition"
    else require (original = variant) "a held initial condition changed"
  in
  Array.iter2 check (initial One) (initial multiplier)

let test_comparison () =
  let reference = run One in
  List.iter (fun multiplier ->
    verify_change multiplier;
    let variant = run multiplier in
    let moments = moments ~reference ~variant in
    let at frame = Option.get (measure ~reference ~variant frame) in
    require ((at 0).path_gap = 0.) "initial Earth positions should coincide";
    require (measure ~reference ~variant (timeline.intervals + 1) = None) "invalid frame should have no measurements";
    require (moments.closest_pass > 0 && moments.closest_pass < timeline.intervals) "expected a close pass inside the replay";
    let smallest = (at moments.closest_pass).variant_pass and largest = (at moments.widest_gap).path_gap in
    for frame = 0 to timeline.intervals do
      let values = at frame in
      require (Float.is_finite values.path_gap && values.path_gap <= largest && values.variant_pass >= smallest)
        "key moments should point to extrema in the saved frames"
    done;
    if multiplier = One then require (largest = 0.) "identical setups must replay identically"
    else (
      require (largest > 0.01) "changing the mass should visibly change Earth's path";
      let finer = run ~step_scale:0.5 multiplier in
      let finer_moments = Comparison.moments ~reference ~variant:finer in
      require (moments.closest_pass = finer_moments.closest_pass && moments.widest_gap = finer_moments.widest_gap)
        "key timeline moments should be stable at half the integration step";
      let max_error = ref 0. in
      for frame = 0 to timeline.intervals do
        let position track = Option.get (relative track ~frame ~body:earth) in
        max_error := max !max_error (distance (position variant) (position finer))
      done;
      require (!max_error < 0.005)
        (Printf.sprintf "%dx trajectory changed by %.5f AU at half the integration step" (factor multiplier) !max_error)))
    [ One; Two; Five; Ten ]

let test_links () =
  List.iter (fun multiplier ->
    List.iter (fun frame ->
      let setup = { multiplier; frame } in
      require (from_query (query setup) = Some setup) "link should restore setup and exact frame")
      [ None; Some 0; Some 207; Some timeline.intervals ])
    [ One; Two; Five; Ten ];
  require (from_query "?compare=mass-v2&mass=10" = None) "unknown experiment version should open the sandbox";
  require (from_query "?compare=mass-v1&mass=999&frame=900" = Some default) "invalid fields should use safe defaults";
  require (from_query "?compare=mass-v1&mass=2&frame=-1" = Some { multiplier = Two; frame = None })
    "negative time should use the guided starting moment"

let () =
  test_comparison ();
  test_links ()
