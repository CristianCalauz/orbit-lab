open Orbit
open Physics
open Telemetry

let require condition message = if not condition then failwith message

let world id x vx vy =
  { id; name = Printf.sprintf "World %d" id; mass = 1.; radius = 0.001
  ; position = { x; y = 0. }; velocity = { x = vx; y = vy }; spin = 0.; phase = 0.
  }

let track energy =
  let bodies = [| world 1 0. 3. 4.; world 2 1. 0. 0. |] in
  Replay.create ~duration:2. ~intervals:2 ~recipes:[] { time = 0.; bodies; energy }

let append track frame ?(impacts = []) values =
  let data = Replay.buffer (List.length values) in
  List.iteri (fun index value -> data.{index} <- value) values;
  require (Replay.append track ~start:frame ~impacts data) "test frame should append"

let test_stream () =
  let track = track (-100.) in
  let speeds = create track (Speed 1) in
  let distance = create track (Separation (1, 2)) in
  let drift = create track Energy_drift in
  let refresh_all () = List.iter refresh [ speeds; distance; drift ] in
  refresh_all ();
  require (value speeds ~frame:0 = Some 5. && value distance ~frame:0 = Some 1.)
    "initial speed and separation should match the initial state";
  require (value speeds ~frame:1 = None && Replay.velocity track ~frame:1 ~body:1 = None)
    "unsaved frames must stay unavailable";
  let partial = csv speeds in
  require (partial.filename = "orbit-lab-speed.csv"
           && partial.contents = "frame,time_years,body_id,speed_au_per_year\r\n0,0,1,5\r\n")
    "an export should only include frames that have arrived";
  append track 1 [ -98.; 0.; 0.; 0.; 2.; 3.; 0.; 0.; 0. ];
  refresh_all ();
  let speed_range = Option.get (bounds speeds) and distance_range = Option.get (bounds distance) in
  require (speed_range.lowest = { frame = 1; value = 2. } && speed_range.highest = { frame = 0; value = 5. })
    "speed extrema should keep the exact frame";
  require (distance_range.highest = { frame = 1; value = 3. } && value drift ~frame:1 = Some 2.)
    "separation and energy should extend as soon as the frame is saved";
  let remnant = world 3 1. 4. 0. in
  let hit = { time = 1.75; first_slot = 0; second_slot = 1; outcome = Merger remnant; kinetic_loss = 25.; energy_change = -25. } in
  append track 2 ~impacts:[ 2, hit ] [ -123.; 1.; 0.; 4.; 0.; 0.; 0.; 0.; 0. ];
  refresh_all ();
  let new_body = create track (Speed 3) in
  refresh new_body;
  require (value speeds ~frame:1 = Some 2. && value speeds ~frame:2 = None
           && value distance ~frame:2 = None)
    "retired bodies cannot inherit the remnant's saved values";
  require (value new_body ~frame:1 = None && value new_body ~frame:2 = Some 4.)
    "the remnant should have its own trace after the impact";
  require (value drift ~frame:2 = Some 2. && Replay.energy_drift track ~frame:2 = Some 2.)
    "the impact energy change should be accounted for before computing drift";
  require ((Option.get (bounds drift)).highest.frame = 1) "ties should point to the first saved frame";
  require ((csv distance).contents =
           "frame,time_years,body_id,reference_body_id,separation_au\r\n0,0,1,2,1\r\n1,1,1,2,3\r\n2,2,1,2,\r\n")
    "an export should preserve reference IDs and gaps after a merger";
  require (encounters distance ~within:4. =
    [ { first_frame = 0; last_frame = 1; closest = { frame = 0; value = 1. }; relative_speed = Some 5. } ])
    "a merger should close the pass at the last frame containing both bodies";
  require ((csv new_body).contents = "frame,time_years,body_id,speed_au_per_year\r\n0,0,3,\r\n1,1,3,\r\n2,2,3,4\r\n")
    "the remnant CSV should leave pre-merger samples empty";
  require ((csv drift).contents = "frame,time_years,energy_drift_percent\r\n0,0,0\r\n1,1,2\r\n2,2,2\r\n")
    "drift export should include the same impact correction as the chart"

let test_zero_energy () =
  let drift = create (track 0.) Energy_drift in
  refresh drift;
  require (bounds drift = None && value drift ~frame:0 = None) "zero reference energy is undefined"

let test_tidal_stream () =
  let first = world 1 0. 0. 0. and reference = world 2 0.01 0. 0. in
  let tracer = { (world 3 1. 0. 0.) with mass = 0.; radius = 0. } in
  let bodies = [| first; reference; tracer |] in
  let track = Replay.create ~duration:3. ~intervals:3 ~recipes:[] { time = 0.; bodies; energy = 0. } in
  let original = create track (Near_tide (1, 2)) in
  let product = create track (Near_tide (4, 5)) in
  let estimate reference body = (Option.get (Tides.estimate ~reference body)).near_outward in
  refresh original;
  require (value original ~frame:0 = Some (estimate reference first) && value original ~frame:1 = None)
    "the tide should match the Inspector calculation and skip frames that have not arrived";
  append track 1 [ 0.; 0.; 0.; 0.; 0.; 0.005; 0.; 0.; 0.; 1.; 0.; 0.; 0. ];
  refresh original;
  let maximum = (Option.get (bounds original)).highest in
  require (maximum.frame = 1 && maximum.value = estimate { reference with position = { x = 0.005; y = 0. } } first)
    "the peak should point to the nearer saved frame";
  let remnant = { (world 4 0. 0. 0.) with mass = 1.6 } in
  let debris = { (world 5 0.006 0. 0.) with mass = 0.4 } in
  let hit = { time = 1.5; first_slot = 0; second_slot = 1; outcome = Breakup { remnant; debris }
    ; kinetic_loss = 1.; energy_change = -1. } in
  append track 2 ~impacts:[ 2, hit ] [ -1.; 0.; 0.; 0.; 0.; 0.006; 0.; 0.; 0.; 1.; 0.; 0.; 0. ];
  append track 3 [ -1.; 0.; 0.; 0.; 0.; 0.001; 0.; 0.; 0.; 1.; 0.; 0.; 0. ];
  List.iter refresh [ original; product ];
  let products = Replay.products (List.hd (Replay.events track)) in
  require (List.map (fun body -> body.id) products = [ 4; 5 ]) "both breakup products must be selectable";
  require (value original ~frame:2 = None && value product ~frame:1 = None
    && value product ~frame:2 = Some (estimate debris remnant) && value product ~frame:3 = None)
    "tides must leave gaps before a body exists, after it retires, and during overlap";
  let tracer_series = create track (Near_tide (3, 1)) in
  refresh tracer_series;
  require (bounds tracer_series = None) "massless tracers have no surface tide";
  let archive = csv product in
  require (archive.filename = "orbit-lab-near-side-tide.csv"
    && archive.contents = Printf.sprintf
      "frame,time_years,body_id,reference_body_id,near_side_tide_m_per_s2\r\n0,0,4,5,\r\n1,1,4,5,\r\n2,2,4,5,%.17g\r\n3,3,4,5,\r\n"
      (estimate debris remnant))
    "the CSV must retain both exact identities, units, and gaps"

let test_encounters () =
  let bodies = [| world 1 0. 3. 4.; world 2 3. 0. 0. |] in
  let track = Replay.create ~duration:7. ~intervals:7 ~recipes:[] { time = 0.; bodies; energy = 0. } in
  let series = create track (Separation (1, 2)) in
  let save frame distance =
    append track frame [ 0.; 0.; 0.; 6.; 8.; distance; 0.; 3.; 4. ]
  in
  save 1 2.;
  save 2 1.;
  let first = { first_frame = 1; last_frame = 2; closest = { frame = 2; value = 1. }; relative_speed = Some 5. } in
  require (encounters series ~within:2. = [ first ]) "a stream reports the part of a pass saved so far";
  save 3 1.;
  save 4 2.;
  save 5 3.;
  save 6 2.;
  save 7 3.;
  let second = { first_frame = 6; last_frame = 6; closest = { frame = 6; value = 2. }; relative_speed = Some 5. } in
  require (encounters series ~within:2. = [ { first with last_frame = 4 }; second ])
    "threshold equality counts, ties keep the first minimum, and passes can be a single frame";
  require (encounters series ~within:0.5 = [] && encounters series ~within:nan = []
           && encounters series ~within:infinity = []
           && encounters (create track (Speed 1)) ~within:2. = [])
    "invalid thresholds, unmatched distances, and other metrics yield no passes";
  let reversed = create track (Separation (2, 1)) in
  require (encounters reversed ~within:2. = encounters series ~within:2.)
    "separation and relative speed do not depend on which body is the reference"

let test_roche_passages () =
  let moon = { (world 1 0. 0. 0.) with mass = 0.001 } in
  let primary = world 2 0.0366 0. 0. in
  let reference = Option.get (Tides.estimate ~reference:primary moon) in
  let limit = Option.get reference.fluid_roche_distance in
  let track = Replay.create ~duration:5. ~intervals:5 ~recipes:[]
    { time = 0.; bodies = [| moon; primary |]; energy = 0. } in
  let ratios = create track (Roche_ratio (1, 2)) in
  let save frame separation = append track frame [ 0.; 0.; 0.; 0.; 0.; separation; 0.; 0.; 0. ] in
  save 1 (0.75 *. limit);
  require (List.length (encounters ratios ~within:1.) = 1
    && crossing_time ratios ~before:1 ~threshold:1. = None)
    "the streamed pass should start before an exit sample is available";
  save 2 (0.5 *. limit);
  save 3 (1.25 *. limit);
  save 4 0.001;
  save 5 (0.5 *. limit);
  let passes = encounters ratios ~within:1. in
  (match passes with
   | [ first; second ] ->
     require (first.first_frame = 1 && first.last_frame = 2 && first.closest.frame = 2
       && first.closest.value = 0.5 && second.first_frame = 5 && second.last_frame = 5)
       "Roche bands should use the deepest saved frame and stop at any sample gap"
   | _ -> failwith "expected one continuous pass and a later isolated frame");
  let close actual expected = abs_float (Option.get actual -. expected) < 1e-12 in
  require (close (crossing_time ratios ~before:0 ~threshold:1.) (2. /. 3.)
    && close (crossing_time ratios ~before:2 ~threshold:1.) (2. +. (2. /. 3.)))
    "entry and exit should interpolate across adjacent saved readings";
  require (crossing_time ratios ~before:1 ~threshold:1. = None
    && crossing_time ratios ~before:4 ~threshold:1. = None
    && crossing_time ratios ~before:5 ~threshold:1. = None)
    "the pass should not extrapolate a crossing across a gap or the end of replay";
  let unavailable = create track (Roche_ratio (2, 1)) in
  require (encounters unavailable ~within:1. = [] && bounds unavailable = None)
    "the small-satellite estimate should be unavailable when the reference is too light"

let () =
  test_stream ();
  test_zero_energy ();
  test_tidal_stream ();
  test_encounters ();
  test_roche_passages ()
