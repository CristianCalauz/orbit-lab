open Orbit
open Physics

let require condition message = if not condition then failwith message
let valid = function Ok setup -> setup | Error message -> failwith message

let compare (original : Shared_setup.t) (restored : Shared_setup.t) =
  require (original.preset = restored.preset && original.selected = restored.selected
           && original.collision = restored.collision && original.maneuvers = restored.maneuvers
           && original.frame = restored.frame && original.rotation = restored.rotation
           && original.magnetic_probe = restored.magnetic_probe
           && original.tidal_telemetry = restored.tidal_telemetry
           && original.tidal_locking = restored.tidal_locking)
    "setup metadata changed on restore";
  require (original.system.bodies = restored.system.bodies) "starting conditions changed on restore";
  Array.iter (fun body ->
    let first = original.system and second = restored.system in
    require (Scenario.kind first body.id = Scenario.kind second body.id
             && List.assoc_opt body.id first.recipes = List.assoc_opt body.id second.recipes
             && List.assoc_opt body.id first.elemental_references = List.assoc_opt body.id second.elemental_references
             && List.assoc_opt body.id first.magnetism = List.assoc_opt body.id second.magnetism)
      "body metadata changed on restore")
    original.system.bodies

let test_roundtrip () =
  List.iter (fun preset ->
    let snapshot = Session.shared_setup (Session.make preset) in
    let start = { snapshot with frame = Some 207 } in
    let short = Shared_setup.encode ~compact:true start in
    let file = Shared_setup.encode ~compact:false start in
    require (String.length short < 140 && String.length file < Shared_setup.max_bytes)
      "a preset should have a compact link and an explicit setup file";
    compare start (valid (Shared_setup.decode short));
    compare start (valid (Shared_setup.decode file));
    require (Shared_setup.encode ~compact:true (valid (Shared_setup.decode file)) = short)
      "the full preset file should still produce a compact link")
    Scenario.presets;
  List.iter (fun (preset, separation) ->
    let old = Printf.sprintf "{\"version\":1,\"preset\":\"%s\",\"selected\":1,\"frame\":128,\"bodies\":null}"
      (Scenario.key preset) |> Shared_setup.decode |> valid in
    let bodies = old.system.bodies in
    require (old.frame = Some 128 && old.system.elemental_references = []
      && abs_float (Physics.distance bodies.(0).position bodies.(1).position -. separation) < 1e-12)
      "old compact saves should still restore their original circular orbit";
    compare old (valid (Shared_setup.decode (Shared_setup.encode ~compact:true old))))
    [ Scenario.Solar, 1.; Moon_demo, Materials.au_of_kilometers 384_400. ];
  let base = Scenario.initial Scenario.Solar in
  let recipe =
    match Materials.make_layers ~core:Iron ~mantle:Forsterite ~core_share:2750 with
    | Ok recipe -> recipe
    | Error _ -> failwith "invalid test recipe"
  in
  let field : Magnetism.settings =
    { field = Option.get (Magnetism.dipole 40.); core = Some { conducting_liquid = true; convection = false } }
  in
  let planet : Scenario.planet =
    { name = "Glacé \"🌑\""; kind = Planet; mass = 3e-6; size = Composition recipe
    ; parent = 0; distance = 1.7; phase = 161.; spin_hours = -0.01 }
  in
  let system = Scenario.remove (valid (Scenario.add ~magnetism:field base planet)) ~id:1 in
  let setup : Shared_setup.t =
    { preset = Solar; system; collision = Merge; maneuvers = []; selected = 2; frame = None
    ; rotation = Default; magnetic_probe = Shared_setup.default_magnetic_probe
    ; tidal_telemetry = None; tidal_locking = None }
  in
  compare setup (valid (Shared_setup.decode (Shared_setup.encode ~compact:true setup)));
  compare setup (valid (Shared_setup.decode (Shared_setup.encode ~compact:false setup)));
  let impact = Session.make Scenario.Impact_demo in
  let rebound = Session.update impact (Session.Set_collision Elastic) |> Session.shared_setup in
  let rebound = { rebound with frame = Some 128 } in
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:true rebound)) in
  compare rebound restored;
  require ((Session.update impact (Session.Load_shared restored)).collision = Elastic)
    "loading a rebound frame should configure the solver"

let replace key value = function
  | `Assoc fields -> `Assoc ((key, value) :: List.remove_assoc key fields)
  | _ -> failwith "expected object"

let test_magnetic_probe_archive () =
  let model = Session.make Scenario.Interior_demo in
  let original = Session.shared_setup model in
  let encoded = Shared_setup.encode ~compact:true original |> Yojson.Safe.from_string in
  require (Yojson.Safe.Util.member "magnetic_probe" encoded = `Null)
    "the default probe adds no field to a compact setup";
  require ((valid (Shared_setup.decode (Yojson.Safe.to_string encoded))).magnetic_probe = Shared_setup.default_magnetic_probe)
    "a legacy setup restores the default probe";
  let magnetic_probe : Shared_setup.magnetic_probe =
    { distance_radii = 2.95; latitude_degrees = -44; left = true
    ; pinned_distance_radii = Some 1.05; latitude_profile_open = true }
  in
  let setup = { (Session.shared_setup ~magnetic_probe model) with frame = Some 207 } in
  List.iter (fun compact ->
    compare setup (valid (Shared_setup.decode (Shared_setup.encode ~compact setup)));
    let cleared = { setup with magnetic_probe = { magnetic_probe with pinned_distance_radii = None } } in
    compare cleared (valid (Shared_setup.decode (Shared_setup.encode ~compact cleared))))
    [ true; false ];
  let encoded = Shared_setup.encode ~compact:true setup |> Yojson.Safe.from_string in
  let probe = Yojson.Safe.Util.member "magnetic_probe" encoded in
  List.iter (fun (key, value) ->
    let input = replace "magnetic_probe" (replace key value probe) encoded |> Yojson.Safe.to_string in
    require (Result.is_error (Shared_setup.decode input)) ("invalid magnetic probe " ^ key))
    [ "distance_radii", `Float 4.05; "distance_radii", `Float 2.01
    ; "pinned_distance_radii", `Float 0.95; "pinned_distance_radii", `Float 2.001
    ; "latitude_degrees", `Int (-91); "latitude_degrees", `Float 1.5
    ; "left", `Int 1; "latitude_profile_open", `String "true"
    ]

let test_tidal_telemetry_archive () =
  let setup = { (Session.shared_setup (Session.make Scenario.Tidal_demo)) with selected = 1; frame = Some 426 } in
  let legacy = Shared_setup.encode ~compact:true setup |> Yojson.Safe.from_string in
  require (Yojson.Safe.Util.member "tidal_telemetry" legacy = `Null)
    "an ordinary replay must keep the compact setup encoding";
  compare setup (valid (Shared_setup.decode (Yojson.Safe.to_string legacy)));
  let view : Shared_setup.tidal_telemetry = { reference_id = 0; pinned_frame = Some 800; roche_open = true } in
  let setup = { setup with tidal_telemetry = Some view } in
  List.iter (fun compact ->
    compare setup (valid (Shared_setup.decode (Shared_setup.encode ~compact setup)));
    let cleared = { setup with tidal_telemetry = Some { view with pinned_frame = None; roche_open = false } } in
    compare cleared (valid (Shared_setup.decode (Shared_setup.encode ~compact cleared))))
    [ true; false ];
  let fragment = { (Session.shared_setup (Session.make Scenario.Fragmentation_demo)) with
    selected = 2; frame = Some 500; tidal_telemetry = Some { view with reference_id = 3 } } in
  compare fragment (valid (Shared_setup.decode (Shared_setup.encode ~compact:false fragment)));
  let json = Shared_setup.encode ~compact:true setup |> Yojson.Safe.from_string in
  let metadata = Yojson.Safe.Util.member "tidal_telemetry" json in
  List.iter (fun (key, value) ->
    let invalid = replace "tidal_telemetry" (replace key value metadata) json |> Yojson.Safe.to_string in
    require (Result.is_error (Shared_setup.decode invalid)) ("invalid tidal view " ^ key))
    [ "reference", `Int 1; "reference", `Int (-1); "reference", `Int 9999
    ; "pin", `Int (-1); "pin", `Int 961; "roche_open", `String "true" ];
  require (Result.is_error (Shared_setup.decode (Shared_setup.encode ~compact:true { setup with frame = None })))
    "a tidal view is only valid on a saved replay";
  let belt = Session.shared_setup (Session.make Scenario.Large_belt) in
  let tracer = Option.get (Array.find_opt Physics.is_tracer belt.system.bodies) in
  let invalid = { belt with selected = 0; frame = Some 400
    ; tidal_telemetry = Some { view with reference_id = tracer.id } } in
  require (Result.is_error (Shared_setup.decode (Shared_setup.encode ~compact:true invalid)))
    "a massless reference cannot be stored in a tidal view"

let test_tidal_locking_archive () =
  let model = Session.make Scenario.Tidal_lock_demo in
  let legacy = { (Session.shared_setup model) with selected = 1 } in
  let encoded = Shared_setup.encode ~compact:true legacy |> Yojson.Safe.from_string in
  require (Yojson.Safe.Util.member "tidal_locking" encoded = `Null)
    "a setup without an open forecast needs no extra metadata";
  compare legacy (valid (Shared_setup.decode (Yojson.Safe.to_string encoded)));
  let view : Shared_setup.tidal_locking =
    { reference_id = 0; response_seconds = 2.125; forecast_step = 500; preview_span = 20; reduction_percent = 99.99
    ; comparison_seconds = Some 4.25; heat_target_percent = Some 87.5
    ; heat_interval = Tides.heat_interval ~start_years:10.25 ~end_years:50.75
    ; heating_open = true; curves_open = true } in
  let setup = { (Session.shared_setup ~tidal_locking:view model) with selected = 1 } in
  let replay =
    { setup with frame = Some 384
    ; tidal_locking = Some { view with forecast_step = 0; heating_open = false } } in
  List.iter (fun compact ->
    List.iter (fun archive -> compare archive (valid (Shared_setup.decode (Shared_setup.encode ~compact archive))))
      [ setup; replay ])
    [ true; false ];
  let encoded = Shared_setup.encode ~compact:true setup |> Yojson.Safe.from_string in
  let metadata = Yojson.Safe.Util.member "tidal_locking" encoded in
  let default_view = { setup with tidal_locking =
    Some { view with reduction_percent = Tides.default_reduction_percent; comparison_seconds = None
                   ; heat_target_percent = None; heat_interval = None; preview_span = Tides.default_preview_span } } in
  let default_archive = Shared_setup.encode ~compact:true default_view in
  let default_metadata = Yojson.Safe.Util.member "tidal_locking" (Yojson.Safe.from_string default_archive) in
  require (Yojson.Safe.Util.member "reduction_percent" default_metadata = `Null
    && Yojson.Safe.Util.member "comparison_seconds" default_metadata = `Null
    && Yojson.Safe.Util.member "heat_target_percent" default_metadata = `Null
    && Yojson.Safe.Util.member "heat_interval" default_metadata = `Null
    && Yojson.Safe.Util.member "preview_span" default_metadata = `Null)
    "default settings should keep older forecasts compact";
  compare default_view (valid (Shared_setup.decode default_archive));
  List.iter (fun (key, value) ->
    let input = replace "tidal_locking" (replace key value metadata) encoded |> Yojson.Safe.to_string in
    require (Result.is_error (Shared_setup.decode input)) ("invalid locking forecast " ^ key))
    [ "reference", `Int 1; "reference", `Int 2; "step", `Int (-1); "step", `Int 501
    ; "step", `Float 0.5; "response_seconds", `Float 0.; "response_seconds", `Float (-2.)
    ; "preview_span", `Int 0; "preview_span", `Int 15; "preview_span", `Float 10.
    ; "reduction_percent", `Int 0; "reduction_percent", `Int 100; "reduction_percent", `String "50"
    ; "comparison_seconds", `Float (-0.5); "comparison_seconds", `Int 0; "comparison_seconds", `String "2"
    ; "heat_target_percent", `Int 0; "heat_target_percent", `Int 100; "heat_target_percent", `String "90"
    ; "heat_interval", `Assoc [ "start_years", `Int 50; "end_years", `Int 10 ]
    ; "heat_interval", `Assoc [ "start_years", `Int (-1); "end_years", `Int 10 ]
    ; "heat_interval", `Assoc [ "start_years", `Int 10 ]
    ; "heating_open", `Int 1; "curves_open", `String "true"
    ];
  let overflow = {|{"version":1,"preset":"tidal-lock","selected":1,"frame":null,"bodies":null,
    "tidal_locking":{"reference":0,"response_seconds":1e999,"step":100,"heating_open":true,"curves_open":true}}|} in
  require (Result.is_error (Shared_setup.decode overflow)) "the response must be finite";
  let belt = Session.shared_setup (Session.make Scenario.Large_belt) in
  let tracer = Option.get (Array.find_opt Physics.is_tracer belt.system.bodies) in
  let invalid = { belt with selected = tracer.id; tidal_locking = Some view } in
  require (Result.is_error (Shared_setup.decode (Shared_setup.encode ~compact:true invalid)))
    "a massless selection cannot be stored in a tidal locking forecast";
  let fragment = { (Session.shared_setup (Session.make Scenario.Fragmentation_demo)) with
    selected = 2; frame = Some 500; tidal_locking = Some { view with reference_id = 3 } } in
  compare fragment (valid (Shared_setup.decode (Shared_setup.encode ~compact:false fragment)))

let test_rotation_archive () =
  let model = Session.make Scenario.Belt_demo in
  let rotating = Session.update model (Session.Set_rotation (1, 0)) in
  let snapshot = Session.shared_setup rotating in
  let maneuvers = [ { frame = 240; body_id = 1; delta = { x = 0.; y = 0.1 } } ] in
  let setup = { snapshot with frame = Some 720; maneuvers; collision = Elastic } in
  let compact = Shared_setup.encode ~compact:true setup in
  let json = Yojson.Safe.from_string compact in
  require (snapshot.rotation = Pair (1, 0) && Yojson.Safe.Util.member "version" json = `Int 5)
    "a rotated pair must be written to a version-five setup";
  List.iter (fun compact ->
    let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact setup)) in
    compare setup restored;
    let session = Session.update model (Session.Load_shared restored) in
    require (session.rotation = rotating.rotation && session.followed = None)
      "both setup formats must restore the rotated pair in order")
    [ true; false ];
  List.iter (fun (primary, secondary) ->
    let pair = `Assoc [ "primary", `Int primary; "secondary", `Int secondary ] in
    let invalid = Yojson.Safe.to_string (replace "rotation" pair json) in
    require (Result.is_error (Shared_setup.decode invalid))
      "duplicate, missing, and massless reference bodies must be rejected")
    [ 1, 1; 0, 999; 0, 2 ];
  let lagrange = Session.make Scenario.Lagrange_demo in
  let off = Session.update lagrange Session.Toggle_rotation |> Session.shared_setup in
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:true off)) in
  require (restored.rotation = Off && (Session.update model (Session.Load_shared restored)).rotation = None)
    "turning off a preset's rotating view must survive sharing"

let test_rejection () =
  let setup = Session.shared_setup (Session.make Scenario.Solar) in
  let json = Yojson.Safe.from_string (Shared_setup.encode ~compact:false setup) in
  let reject input = require (Result.is_error (Shared_setup.decode input)) "invalid setup was accepted" in
  let reject_json json = reject (Yojson.Safe.to_string json) in
  let bodies = match Yojson.Safe.Util.member "bodies" json with `List bodies -> bodies | _ -> assert false in
  let first, second = match bodies with [ first; second ] -> first, second | _ -> assert false in
  reject "not JSON";
  reject (String.make (Shared_setup.max_bytes + 1) ' ');
  reject_json (replace "version" (`Int 3) json);
  reject_json (replace "collision" (`String "invalid") (replace "version" (`Int 2) json));
  reject_json (replace "frame" (`Int 961) json);
  reject_json (replace "bodies" (`List []) json);
  reject_json (replace "bodies" (`List [ first; first ]) json);
  reject_json (replace "bodies" (`List [ first; replace "mass" (`Intlit "1e999") second ]) json);
  reject_json (replace "bodies" (`List [ first; replace "kind" (`String "tracer") second ]) json);
  let center = Yojson.Safe.Util.member "position" first in
  reject_json (replace "bodies" (`List [ first; replace "position" center second ]) json);
  reject_json (replace "bodies" (`List (List.init (Scenario.tracer_limit + Scenario.massive_limit + 1) (fun _ -> first))) json);
  let encoded =
    let maneuvers = [ { frame = 24; body_id = 1; delta = { x = 0.; y = 0.1 } } ] in
    Shared_setup.encode ~compact:false { setup with maneuvers } |> Yojson.Safe.from_string
  in
  let maneuver = Yojson.Safe.Util.member "maneuver" encoded in
  List.iter (fun (key, value) -> reject_json (replace "maneuver" (replace key value maneuver) encoded))
    [ "frame", `Int 0; "frame", `Int 961; "body", `Int (-1)
    ; "delta_velocity", `List [ `Int 0; `Int 0 ]; "delta_velocity", `List [ `Int 0 ] ];
  let sequence = replace "version" (`Int 4) encoded in
  let later = replace "frame" (`Int 25) maneuver in
  List.iter (fun invalid_order -> reject_json (replace "maneuvers" (`List invalid_order) sequence))
    [ []; [ maneuver; maneuver ]; [ later; maneuver ] ]

let test_restore_replay () =
  let model = Session.make Scenario.Impact_demo in
  let { Scenario.duration; intervals; max_step } = model.timeline in
  let init = model.initial.bodies in
  let run = prepare ~duration ~intervals ~max_step init in
  let width = Replay.width (Array.length init) in
  let buffer = Replay.buffer (width * intervals) in
  let impacts = ref [] in
  for frame = 1 to intervals do
    next_frame run;
    List.iter (fun impact -> impacts := (frame, impact) :: !impacts) (take_impacts run);
    write_frame run (fun offset value -> buffer.{((frame - 1) * width) + offset} <- value)
  done;
  let remnant =
    match !impacts with [ _, { outcome = Merger body; _ } ] -> body.id | _ -> failwith "expected one merger"
  in
  let setup = { (Session.shared_setup model) with frame = Some intervals; selected = remnant; rotation = Pair (0, 1) } in
  let restored = Session.update (Session.make Scenario.Solar) (Load_shared setup) in
  require ((Session.current restored).time = 0.) "loading should wait for available data";
  let restored = Session.update restored (Receive (1, buffer, List.rev !impacts, [])) in
  let after = Session.update restored (Tick 8) in
  require (after == restored && after.selected = remnant
           && (Session.shared_setup after).frame = Some intervals
           && Array.length (Session.current after).bodies = 1)
    "shared merger frame and selection must restore paused";
  let frame model = Option.bind model.Session.rotation
      (fun pair -> Camera.frame_at pair (Session.body_position (Session.current model))) in
  require (after.rotation = restored.rotation && frame after = None
           && Option.is_some (frame (Session.update after (Session.Seek 0))))
    "the chosen pair should resume rotating when seeking before a merger"

let () =
  test_roundtrip ();
  test_magnetic_probe_archive ();
  test_tidal_telemetry_archive ();
  test_tidal_locking_archive ();
  test_rotation_archive ();
  test_rejection ();
  test_restore_replay ()
