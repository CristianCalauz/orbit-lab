open Physics

type rotation = Default | Off | Pair of int * int

type magnetic_probe =
  { distance_radii : float
  ; latitude_degrees : int
  ; left : bool
  ; pinned_distance_radii : float option
  ; latitude_profile_open : bool
  }

let default_magnetic_probe =
  { distance_radii = 2.; latitude_degrees = 0; left = false
  ; pinned_distance_radii = None; latitude_profile_open = false }

type tidal_telemetry =
  { reference_id : int
  ; pinned_frame : int option
  ; roche_open : bool
  }

type tidal_locking =
  { reference_id : int
  ; response_seconds : float
  ; forecast_step : int
  ; preview_span : int
  ; reduction_percent : float
  ; comparison_seconds : float option
  ; heat_target_percent : float option
  ; heat_interval : Tides.heat_interval option
  ; heating_open : bool
  ; curves_open : bool
  }

type t =
  { preset : Scenario.preset
  ; system : Scenario.system
  ; collision : collision_rule
  ; maneuvers : maneuver list
  ; selected : int
  ; frame : int option
  ; rotation : rotation
  ; magnetic_probe : magnetic_probe
  ; tidal_telemetry : tidal_telemetry option
  ; tidal_locking : tidal_locking option
  }

let max_bytes = 512 * 1024
let max_body_id = 1_000_000_000

let kind_key = function
  | Scenario.Star -> "star"
  | Planet -> "planet"
  | Moon -> "moon"
  | Asteroid -> "asteroid"
  | Tracer -> "tracer"

let kinds = [ Scenario.Star; Planet; Moon; Asteroid; Tracer ]
let ingredient value = `String (Materials.key value)
let nullable encode = function None -> `Null | Some value -> encode value
let vector { x; y } = `List [ `Float x; `Float y ]

let collision_key = function Merge -> "merge" | Elastic -> "elastic" | Fragmentation -> "fragmentation"

let encode_magnetic_probe probe =
  [ "magnetic_probe", `Assoc
      [ "distance_radii", `Float probe.distance_radii
      ; "latitude_degrees", `Int probe.latitude_degrees
      ; "left", `Bool probe.left
      ; "pinned_distance_radii", nullable (fun value -> `Float value) probe.pinned_distance_radii
      ; "latitude_profile_open", `Bool probe.latitude_profile_open
      ] ]

let encode_tidal_telemetry (view : tidal_telemetry) =
  [ "tidal_telemetry", `Assoc
      [ "reference", `Int view.reference_id
      ; "pin", nullable (fun frame -> `Int frame) view.pinned_frame
      ; "roche_open", `Bool view.roche_open
      ] ]

let encode_tidal_locking view =
  [ "tidal_locking", `Assoc
      ([ "reference", `Int view.reference_id
      ; "response_seconds", `Float view.response_seconds
      ; "step", `Int view.forecast_step
      ; "heating_open", `Bool view.heating_open
      ; "curves_open", `Bool view.curves_open
      ] @ (if view.preview_span = Tides.default_preview_span then []
           else [ "preview_span", `Int view.preview_span ])
      @ (if view.reduction_percent = Tides.default_reduction_percent then []
           else [ "reduction_percent", `Float view.reduction_percent ])
      @ Option.fold ~none:[] ~some:(fun seconds -> [ "comparison_seconds", `Float seconds ]) view.comparison_seconds
      @ Option.fold ~none:[] ~some:(fun percent -> [ "heat_target_percent", `Float percent ]) view.heat_target_percent
      @ Option.fold ~none:[] ~some:(fun (interval : Tides.heat_interval) ->
        [ "heat_interval", `Assoc [ "start_years", `Float interval.start_years; "end_years", `Float interval.end_years ] ])
        view.heat_interval) ]

let encode_maneuver (maneuver : Physics.maneuver) =
  `Assoc [ "frame", `Int maneuver.frame; "body", `Int maneuver.body_id; "delta_velocity", vector maneuver.delta ]

let recipe value =
  match Materials.layers value with
  | Some layers ->
    `Assoc [ "core", ingredient layers.core; "mantle", ingredient layers.mantle; "core_share", `Int layers.core_share ]
  | None ->
    `List (List.map (fun (material, share) -> `List [ ingredient material; `Int share ]) (Materials.ingredients value))

let magnetism (settings : Magnetism.settings) =
  `Assoc
    [ "surface_ut", nullable (fun value -> `Float value) (Magnetism.surface_strength settings.field)
    ; "core", nullable (fun (core : Magnetism.conditions) ->
        `Assoc [ "conducting_liquid", `Bool core.conducting_liquid; "convection", `Bool core.convection ]) settings.core
    ]

let body (system : Scenario.system) body =
  let reference = Option.fold ~none:[] ~some:(fun value ->
    [ "elemental_reference", `String (Materials.reference_key value) ])
    (List.assoc_opt body.id system.elemental_references) in
  `Assoc
    ([ "id", `Int body.id; "name", `String body.name; "kind", `String (kind_key (Scenario.kind system body.id))
    ; "mass", `Float body.mass; "radius", `Float body.radius
    ; "position", vector body.position; "velocity", vector body.velocity
    ; "spin", `Float body.spin; "phase", `Float body.phase
    ; "composition", nullable recipe (List.assoc_opt body.id system.recipes)
    ; "magnetism", nullable magnetism (List.assoc_opt body.id system.magnetism)
    ] @ reference)

let encode ~compact setup =
  let built_in () =
    let base = Scenario.initial setup.preset in
    setup.system.bodies = base.bodies
    && List.sort compare setup.system.recipes = List.sort compare base.recipes
    && List.sort compare setup.system.elemental_references = List.sort compare base.elemental_references
    && List.sort compare setup.system.magnetism = List.sort compare base.magnetism
    && Array.for_all (fun body -> Scenario.kind setup.system body.id = Scenario.kind base body.id) base.bodies
  in
  let bodies =
    if compact && built_in () then `Null
    else `List (Array.to_list (Array.map (body setup.system) setup.system.bodies))
  in
  let preset_revision =
    let revision = Scenario.revision setup.preset in
    if bodies = `Null && revision <> 1 then [ "preset_revision", `Int revision ] else [] in
  let json : Yojson.Safe.t =
    let version =
      let encode_rotation = function
        | Pair (primary, secondary) -> `Assoc [ "primary", `Int primary; "secondary", `Int secondary ]
        | Off | Default -> `Null
      in
      match setup.rotation, setup.maneuvers, setup.collision with
      | rotation, maneuvers, Fragmentation ->
        [ "version", `Int 6; "collision", `String "fragmentation" ]
        @ (if maneuvers = [] then [] else [ "maneuvers", `List (List.map encode_maneuver maneuvers) ])
        @ (if rotation = Default then [] else [ "rotation", encode_rotation rotation ])
      | Default, [], Merge -> [ "version", `Int 1 ]
      | Default, [], Elastic -> [ "version", `Int 2; "collision", `String "elastic" ]
      | Default, [ maneuver ], collision ->
        [ "version", `Int 3; "collision", `String (collision_key collision); "maneuver", encode_maneuver maneuver ]
      | Default, maneuvers, collision ->
        [ "version", `Int 4; "collision", `String (collision_key collision)
        ; "maneuvers", `List (List.map encode_maneuver maneuvers) ]
      | rotation, maneuvers, collision ->
        [ "version", `Int 5; "collision", `String (collision_key collision)
        ; "maneuvers", `List (List.map encode_maneuver maneuvers); "rotation", encode_rotation rotation ]
    in
    `Assoc (version @
      [ "preset", `String (Scenario.key setup.preset)
      ; "selected", `Int setup.selected; "frame", nullable (fun value -> `Int value) setup.frame
      ; "bodies", bodies
      ] @ preset_revision
      @ (if setup.magnetic_probe = default_magnetic_probe then [] else encode_magnetic_probe setup.magnetic_probe)
      @ Option.fold ~none:[] ~some:encode_tidal_telemetry setup.tidal_telemetry
      @ Option.fold ~none:[] ~some:encode_tidal_locking setup.tidal_locking)
  in
  if compact then Yojson.Safe.to_string json else Yojson.Safe.pretty_to_string json

exception Invalid of string
let invalid message = raise (Invalid message)
let require condition message = if not condition then invalid message
let object_fields = function `Assoc fields -> fields | _ -> invalid "Expected a JSON object."
let read fields key =
  match List.assoc_opt key fields with Some value -> value | None -> invalid ("Missing “" ^ key ^ "”.")
let string = function `String value -> value | _ -> invalid "Expected text."
let int = function `Int value -> value | _ -> invalid "Expected an integer."
let bool = function `Bool value -> value | _ -> invalid "Expected a boolean."
let float = function
  | `Int value -> float_of_int value
  | `Float value when Float.is_finite value -> value
  | _ -> invalid "Expected a finite number."

let option read = function `Null -> None | value -> Some (read value)

let read_probe_distance value =
  let ratio = float value in
  let step = Float.round (ratio *. 20.) /. 20. in
  require (ratio >= 1. && ratio <= 4. && abs_float (ratio -. step) <= 1e-12)
    "Magnetic probe distances must be between 1 and 4 body radii in steps of 0.05.";
  step

let read_magnetic_probe value =
  let fields = object_fields value in
  let latitude_degrees = int (read fields "latitude_degrees") in
  require (latitude_degrees >= -90 && latitude_degrees <= 90) "Magnetic probe latitude must be between −90 and 90 degrees.";
  { distance_radii = read_probe_distance (read fields "distance_radii"); latitude_degrees
  ; left = bool (read fields "left")
  ; pinned_distance_radii = option read_probe_distance (read fields "pinned_distance_radii")
  ; latitude_profile_open = bool (read fields "latitude_profile_open")
  }

let massive_pair (system : Scenario.system) ~generated_ids selected reference_id =
  let highest = Array.fold_left (fun highest body -> max highest body.id) (-1) system.bodies in
  let massive id =
    match Array.find_opt (fun body -> body.id = id) system.bodies with
    | Some body -> not (is_tracer body)
    | None -> id > highest && id <= highest + generated_ids
  in
  reference_id <> selected && massive reference_id && massive selected

let read_tidal_telemetry ~system ~selected ~frame ~intervals ~generated_ids value =
  let fields = object_fields value in
  let reference_id = int (read fields "reference") in
  let pinned_frame = option int (read fields "pin") in
  require (Option.is_some frame) "Tidal telemetry needs a saved replay frame.";
  require (massive_pair system ~generated_ids selected reference_id)
    "Tidal telemetry needs two distinct massive bodies.";
  Option.iter (fun index -> require (index >= 0 && index <= intervals) "The pinned tidal frame is out of range.") pinned_frame;
  { reference_id; pinned_frame; roche_open = bool (read fields "roche_open") }

let read_tidal_locking ~system ~selected ~frame ~generated_ids value =
  let fields = object_fields value in
  let reference_id = int (read fields "reference") in
  let response_seconds = float (read fields "response_seconds") in
  let forecast_step = int (read fields "step") in
  let preview_span =
    Option.fold ~none:Tides.default_preview_span ~some:int (List.assoc_opt "preview_span" fields) in
  let reduction_percent =
    Option.fold ~none:Tides.default_reduction_percent ~some:float
      (List.assoc_opt "reduction_percent" fields) in
  let comparison_seconds = Option.map float (List.assoc_opt "comparison_seconds" fields) in
  let heat_target_percent = Option.map float (List.assoc_opt "heat_target_percent" fields) in
  let heat_interval = Option.map (fun value ->
    let fields = object_fields value in
    let start_years = float (read fields "start_years") and end_years = float (read fields "end_years") in
    match Tides.heat_interval ~start_years ~end_years with
    | Some interval -> interval
    | None -> invalid "The heat interval needs a nonnegative start and an end at or after the start.")
    (List.assoc_opt "heat_interval" fields) in
  let generated_ids = if Option.is_some frame then generated_ids else 0 in
  require (massive_pair system ~generated_ids selected reference_id)
    "A tidal locking forecast needs two distinct massive bodies.";
  require (response_seconds > 0.) "The tidal response must be greater than zero.";
  require (forecast_step >= 0 && forecast_step <= Tides.preview_steps) "The tidal forecast time is out of range.";
  require (Tides.valid_preview_span preview_span) "The tidal forecast span is unsupported.";
  require (Tides.valid_target_percent reduction_percent)
    "The spin reduction target must be greater than 0 and less than 100.";
  Option.iter (fun seconds -> require (seconds > 0.) "The comparison response must be greater than zero.")
    comparison_seconds;
  Option.iter (fun percent -> require (Tides.valid_target_percent percent)
    "The heat target must be greater than 0 and less than 100.") heat_target_percent;
  { reference_id; response_seconds; forecast_step; preview_span; reduction_percent; comparison_seconds; heat_target_percent; heat_interval
  ; heating_open = bool (read fields "heating_open")
  ; curves_open = bool (read fields "curves_open")
  }

let find key value items message =
  match List.find_opt (fun item -> key item = value) items with Some item -> item | None -> invalid message

let read_vector bound = function
  | `List [ x; y ] ->
    let x = float x and y = float y in
    require (abs_float x <= bound && abs_float y <= bound) "A position or velocity is out of range.";
    { x; y }
  | _ -> invalid "Expected two coordinates."

let read_material value =
  match Materials.find (string value) with Some material -> material | None -> invalid "Unknown material."

let read_recipe value =
  let recipe =
    match value with
    | `List parts ->
      let read_part = function
        | `List [ material; share ] -> read_material material, int share
        | _ -> invalid "Invalid material percentage."
      in
      require (List.length parts <= List.length Materials.catalog) "Too many recipe ingredients.";
      Materials.make_recipe (List.map read_part parts)
    | _ ->
      let fields = object_fields value in
      Materials.make_layers ~core:(read_material (read fields "core"))
        ~mantle:(read_material (read fields "mantle")) ~core_share:(int (read fields "core_share"))
  in
  match recipe with Ok value -> value | Error _ -> invalid "Invalid composition."

let read_magnetism value : Magnetism.settings =
  let fields = object_fields value in
  let field =
    match read fields "surface_ut" with
    | `Null -> Magnetism.unspecified
    | value ->
      match Magnetism.dipole (float value) with Some field -> field | None -> invalid "Invalid dipole strength."
  in
  let read_core value : Magnetism.conditions =
    let fields = object_fields value in
    { conducting_liquid = bool (read fields "conducting_liquid"); convection = bool (read fields "convection") }
  in
  { field; core = option read_core (read fields "core") }

let read_body value =
  let fields = object_fields value in
  let body =
    { id = int (read fields "id"); name = string (read fields "name")
    ; mass = float (read fields "mass"); radius = float (read fields "radius")
    ; position = read_vector 1e4 (read fields "position")
    ; velocity = read_vector velocity_component_limit (read fields "velocity")
    ; spin = float (read fields "spin"); phase = float (read fields "phase")
    }
  in
  let kind = find kind_key (string (read fields "kind")) kinds "Unknown body type." in
  let composition = option read_recipe (read fields "composition") in
  let elemental_reference =
    match List.assoc_opt "elemental_reference" fields with
    | None -> None
    | Some value ->
      let reference = Materials.reference_of_key (string value) in
      require (composition = None &&
        (match reference with
         | Some Materials.Earth_bulk -> kind = Planet
         | Some Solar_photosphere -> kind = Star
         | Some Moon_silicate -> kind = Moon
         | None -> false)) "Invalid elemental reference for this body.";
      reference in
  let field = option read_magnetism (read fields "magnetism") in
  require (body.id >= 0 && body.id <= max_body_id) "A body ID is out of range.";
  require (Scenario.valid_name body.name) "A body name must contain 1–40 bytes.";
  require (abs_float body.phase <= 2. *. Float.pi) "A rotation phase is out of range.";
  if kind = Tracer then
    require (body.mass = 0. && body.radius = 0. && body.spin = 0. && composition = None && field = None)
      "Tracers cannot have mass, radius, spin, composition, or a field."
  else (
    require (Scenario.valid_mass body.mass && Scenario.valid_radius body.radius) "A mass or radius is out of range.";
    require (abs_float body.spin <= spin_from_hours 0.01) "A spin period is out of range.";
    Option.iter (fun recipe ->
      let radius = Materials.radius_au ~mass:body.mass recipe in
      require (abs_float (body.radius -. radius) <= radius *. 1e-12) "The radius does not match the composition.")
      composition;
    Option.iter (fun (settings : Magnetism.settings) ->
      require (settings.core = None || Option.is_some (Option.bind composition Materials.layers))
        "Dynamo assumptions require a layered body.")
      field);
  body, kind, composition, elemental_reference, field

let read_system preset revision = function
  | `Null -> if revision = 1 then Scenario.legacy_initial preset else Scenario.initial preset
  | `List bodies ->
    let count = List.length bodies in
    require (count > 0 && count <= Scenario.massive_limit + Scenario.tracer_limit) "Invalid number of bodies.";
    let entries = List.map read_body bodies in
    let ids = Hashtbl.create count in
    let massive = ref 0 in
    let bodies = Array.of_list (List.map (fun (body, _, _, _, _) ->
      require (not (Hashtbl.mem ids body.id)) "Body IDs must be unique.";
      Hashtbl.add ids body.id ();
      if not (is_tracer body) then incr massive;
      body) entries) in
    require (!massive > 0 && !massive <= Scenario.massive_limit && count - !massive <= Scenario.tracer_limit)
      "The setup exceeds the massive-body or tracer limit.";
    require (overlap bodies = None) "Massive bodies overlap at the start.";
    let recipes = List.filter_map (fun (body, _, recipe, _, _) -> Option.map (fun r -> body.id, r) recipe) entries in
    let elemental_references = List.filter_map (fun (body, _, _, reference, _) ->
      Option.map (fun value -> body.id, value) reference) entries in
    let magnetism = List.filter_map (fun (body, _, _, _, field) -> Option.map (fun f -> body.id, f) field) entries in
    let kinds = List.map (fun (body, kind, _, _, _) -> body.id, kind) entries in
    { Scenario.bodies; recipes; elemental_references; magnetism; kinds }
  | _ -> invalid "Expected a list of bodies."

let read_maneuver value =
  let fields = object_fields value in
  let plan : Physics.maneuver =
    { frame = int (read fields "frame")
    ; body_id = int (read fields "body")
    ; delta = read_vector max_float (read fields "delta_velocity")
    }
  in
  require (plan.body_id <= max_body_id + (2 * Scenario.massive_limit))
    "The scheduled maneuver is out of range.";
  plan

let decode input =
  if String.length input > max_bytes then Error "Setup files must be 512 KiB or smaller."
  else
    try
      let fields = object_fields (Yojson.Safe.from_string input) in
      let version = int (read fields "version") in
      let collision =
        match version with
        | 1 -> Merge
        | 6 when string (read fields "collision") = "fragmentation" -> Fragmentation
        | 2 | 3 | 4 | 5 ->
          (match string (read fields "collision") with
           | "elastic" -> Elastic
           | "merge" when version >= 3 -> Merge
           | _ -> invalid "Unknown collision rule.")
        | _ -> invalid "This setup version is unsupported."
      in
      let preset = find Scenario.key (string (read fields "preset")) Scenario.presets "Unknown scenario." in
      let revision = Option.fold ~none:1 ~some:int (List.assoc_opt "preset_revision" fields) in
      require (revision = 1 || revision = Scenario.revision preset) "Unknown preset revision.";
      let system = read_system preset revision (read fields "bodies") in
      let selected = int (read fields "selected") in
      let frame = option int (read fields "frame") in
      let intervals = (Scenario.timeline preset system).intervals in
      let maneuvers =
        match version with
        | 3 -> [ read_maneuver (read fields "maneuver") ]
        | 6 when not (List.mem_assoc "maneuvers" fields) -> []
        | 4 | 5 | 6 ->
          (match read fields "maneuvers" with
           | `List values when (version >= 5 || values <> []) && List.length values <= intervals ->
             List.map read_maneuver values
           | _ -> invalid "Expected a list of scheduled maneuvers.")
        | _ -> []
      in
      require (maneuvers = [] || Array.length system.bodies >= 2) "Maneuvers need a runnable setup.";
      require (valid_maneuvers ~intervals maneuvers) "Maneuvers must use distinct saved frames in chronological order.";
      let generated_ids = (if collision = Fragmentation then 2 else 1) * Scenario.massive_limit in
      require (selected >= 0 && selected <= max_body_id + generated_ids) "The selected body ID is out of range.";
      require (List.for_all (fun (plan : Physics.maneuver) -> plan.body_id <= max_body_id + generated_ids) maneuvers)
        "The scheduled maneuver is out of range.";
      Option.iter (fun index ->
        require (Array.length system.bodies >= 2 && index >= 0 && index <= intervals)
          "This replay frame is unavailable.") frame;
      let rotation =
        if version < 5 || (version = 6 && not (List.mem_assoc "rotation" fields)) then Default
        else match read fields "rotation" with
        | `Null -> Off
        | value ->
          let fields = object_fields value in
          let primary = int (read fields "primary") and secondary = int (read fields "secondary") in
          require (Option.is_some (Camera.pair system.bodies ~primary ~secondary))
            "Choose distinct massive bodies for the rotating view.";
          Pair (primary, secondary)
      in
      let magnetic_probe =
        match List.assoc_opt "magnetic_probe" fields with
        | None -> default_magnetic_probe
        | Some value -> read_magnetic_probe value
      in
      let tidal_telemetry =
        Option.map (read_tidal_telemetry ~system ~selected ~frame ~intervals ~generated_ids)
          (List.assoc_opt "tidal_telemetry" fields)
      in
      let tidal_locking =
        Option.map (read_tidal_locking ~system ~selected ~frame ~generated_ids)
          (List.assoc_opt "tidal_locking" fields)
      in
      Ok { preset; system; collision; maneuvers; selected; frame; rotation; magnetic_probe; tidal_telemetry; tidal_locking }
    with
    | Invalid message -> Error message
    | Yojson.Json_error _ | Stack_overflow -> Error "This file does not contain a valid Orbit Lab setup."
