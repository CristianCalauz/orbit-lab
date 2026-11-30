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
  require ((csv new_body).contents = "frame,time_years,body_id,speed_au_per_year\r\n0,0,3,\r\n1,1,3,\r\n2,2,3,4\r\n")
    "the remnant CSV should leave pre-merger samples empty";
  require ((csv drift).contents = "frame,time_years,energy_drift_percent\r\n0,0,0\r\n1,1,2\r\n2,2,2\r\n")
    "drift export should include the same impact correction as the chart"

let test_zero_energy () =
  let drift = create (track 0.) Energy_drift in
  refresh drift;
  require (bounds drift = None && value drift ~frame:0 = None) "zero reference energy is undefined"

let () =
  test_stream ();
  test_zero_energy ()
