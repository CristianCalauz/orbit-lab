open Physics

type sizing = Manual | Recipe | Layered
type field =
  | Name | Mass | Radius | Parent | Distance | Angle | Spin_hours | Spin_direction
  | Eccentricity | Orbit_direction
  | Percentage of Materials.ingredient
  | Core | Mantle | Core_share | Conducting_liquid | Convection | Field_mode | Field_strength
  | Dynamo_flux | Dynamo_ohmic | Dynamo_equatorial

type draft =
  { name : string
  ; kind : Scenario.kind
  ; mass : string
  ; radius : string
  ; sizing : sizing
  ; percentages : (Materials.ingredient * string) list
  ; core : Materials.ingredient
  ; mantle : Materials.ingredient
  ; core_share : string
  ; core_assumptions : Magnetism.conditions
  ; dipole : bool
  ; field_strength : string
  ; dynamo_flux : string
  ; dynamo_ohmic : string
  ; dynamo_equatorial : string
  ; parent : int
  ; distance : string
  ; angle : string
  ; eccentricity : string
  ; orbit_direction : Orbit_shape.direction
  ; spin_hours : string
  ; clockwise : bool
  }

type replay =
  { track : Replay.t; index : int; sample : sample; playing : bool; requested : (int * int) option }
type recipe_edit =
  { target : int
  ; starting_radius : float
  ; starting_spin : float
  ; starting_phase : float
  ; orientation_input : string
  ; recipe_draft : draft
  ; prepared_formats : sizing list
  ; recipe_error : string option
  }
type mode = Setup | Replay of replay
type experiment = Sandbox | Lagrange | Flyby

type t =
  { preset : Scenario.preset
  ; system : Scenario.system
  ; collision : collision_rule
  ; maneuvers : maneuver list
  ; timeline : Scenario.timeline
  ; initial : sample
  ; selected : int
  ; mode : mode
  ; draft : draft
  ; form_open : bool
  ; recipe_edit : recipe_edit option
  ; error : string option
  ; undo_velocity : (int * vector) option
  ; speed : int
  ; trails : bool
  ; followed : int option
  ; rotation : Camera.pair option
  ; zoom : float
  }

type action =
  | Load of Scenario.preset
  | Load_shared of Shared_setup.t
  | Select of int
  | Toggle_form
  | Use_recipe
  | Open_recipe_editor
  | Change_orientation of string
  | Set_recipe_sizing of sizing
  | Change_recipe of field * string
  | Apply_edit_dynamo
  | Save_recipe
  | Close_recipe_editor
  | Set_sizing of sizing
  | Set_kind of Scenario.kind
  | Change of field * string
  | Pick_orbit_position of float * float
  | Apply_dynamo
  | Add
  | Remove of int
  | Change_velocity of int * Maneuver.direction * float
  | Undo_velocity
  | Remove_maneuvers_from of int
  | Set_collision of collision_rule
  | Start
  | Receive of int * Replay.buffer * (int * Physics.impact) list * Physics.maneuver_event list
  | Calculation_failed
  | Toggle_play
  | Tick of int
  | Seek of int
  | Jump of int * int
  | Step
  | Restart
  | Edit
  | Speed of int
  | Toggle_trails
  | Toggle_follow
  | Toggle_rotation
  | Set_rotation of int * int
  | Zoom of float
  | Fit
  | Fit_solar of [ `Inner | `All ]

let initial_sample bodies = { time = 0.; bodies; energy = energy bodies }

let defaults = function
  | Scenario.Moon -> "3.694e-8", "0.00001161", "0.00257"
  | Scenario.Asteroid | Scenario.Tracer -> "4.72e-10", "0.00000314", "2.8"
  | Scenario.Star | Scenario.Planet -> "0.001", "0.0005", "1.6"

let default_draft ~kind bodies =
  let mass, radius, distance = defaults kind in
  { name = ""
  ; kind
  ; mass
  ; radius
  ; sizing = Manual
  ; percentages =
      [ Materials.Iron, "70"; Materials.Nickel, "10"; Materials.Silicon, "20"; Materials.Carbon, "0"
      ; Materials.Quartz, "0"; Materials.Forsterite, "0" ]
  ; core = Iron
  ; mantle = Forsterite
  ; core_share = "32.5"
  ; core_assumptions = { conducting_liquid = false; convection = false }
  ; dipole = false
  ; field_strength = "25"
  ; dynamo_flux = ""
  ; dynamo_ohmic = "100"
  ; dynamo_equatorial = "10"
  ; parent = (Option.get (Array.find_opt (fun body -> not (is_tracer body)) bodies)).id
  ; distance
  ; angle = "140"
  ; eccentricity = "0"
  ; orbit_direction = Counterclockwise
  ; spin_hours = "0"
  ; clockwise = false
  }

let default_rotation preset (system : Scenario.system) =
  if preset = Scenario.Lagrange_demo && Scenario.lagrange_baseline system then Camera.default_pair system.bodies
  else None

let sun preset bodies =
  match preset with
  | Scenario.Solar | Solar_system ->
    Array.find_opt (fun body -> body.id = Planetary_ephemeris.sun_id && body.name = "Sun") bodies
  | _ -> None

let solar_inner_zoom = 16.

let make_system preset (system : Scenario.system) =
  let bodies = system.bodies in
  let lunar = preset = Scenario.Moon_demo in
  let flyby = preset = Scenario.Flyby_demo && Scenario.flyby_baseline system in
  let rotation = default_rotation preset system in
  let selected =
    if Option.is_some rotation then Lagrange.l4_probe_id
    else if flyby then Flyby.probe_id Behind
    else if preset = Solar_system && Array.exists (fun body -> body.id = Planetary_ephemeris.earth_id) bodies
    then Planetary_ephemeris.earth_id
    else bodies.(if lunar then 0 else min 1 (Array.length bodies - 1)).id
  in
  { preset
  ; system
  ; collision = (if preset = Scenario.Fragmentation_demo then Fragmentation else Merge)
  ; maneuvers = []
  ; timeline = Scenario.timeline preset system
  ; initial = initial_sample bodies
  ; selected
  ; mode = Setup
  ; draft = default_draft ~kind:(if lunar then Scenario.Moon else Scenario.Planet) bodies
  ; form_open = false
  ; recipe_edit = None
  ; error = None
  ; undo_velocity = None
  ; speed = 1
  ; trails = true
  ; followed = (if lunar then Some selected else if flyby then Some Flyby.giant_id
                else if preset = Solar_system then Option.map (fun body -> body.id) (sun preset bodies) else None)
  ; rotation
  ; zoom = 1.
  }

let make preset = make_system preset (Scenario.initial preset)

let current model =
  match model.mode with Setup -> model.initial | Replay replay -> replay.sample

let experiment model =
  match model.preset with
  | Scenario.Lagrange_demo when model.maneuvers = [] && Scenario.lagrange_baseline model.system -> Lagrange
  | Scenario.Flyby_demo when model.maneuvers = [] && Scenario.flyby_baseline model.system -> Flyby
  | _ -> Sandbox

let body_position (sample : sample) id =
  Option.map (fun body -> body.position) (Array.find_opt (fun body -> body.id = id) sample.bodies)

let shared_setup ?(magnetic_probe = Shared_setup.default_magnetic_probe) ?tidal_telemetry ?tidal_locking model : Shared_setup.t =
  let frame = match model.mode with Setup -> None | Replay replay -> Some replay.index in
  let default = if model.maneuvers = [] then default_rotation model.preset model.system else None in
  let rotation =
    if model.rotation = default then Shared_setup.Default
    else match model.rotation with
    | Some pair -> Shared_setup.Pair (pair.primary, pair.secondary)
    | None -> Shared_setup.Off
  in
  { preset = model.preset; system = model.system; collision = model.collision; maneuvers = model.maneuvers
  ; selected = model.selected; frame; rotation; magnetic_probe; tidal_telemetry; tidal_locking }

let edit_draft draft field value =
  match field with
  | Name -> { draft with name = value }
  | Mass -> { draft with mass = value }
  | Radius -> { draft with radius = value }
  | Parent -> { draft with parent = Option.value (int_of_string_opt value) ~default:draft.parent }
  | Distance -> { draft with distance = value }
  | Angle -> { draft with angle = value }
  | Eccentricity -> { draft with eccentricity = value }
  | Orbit_direction ->
    { draft with orbit_direction = (if value = "clockwise" then Clockwise else Counterclockwise) }
  | Spin_hours -> { draft with spin_hours = value }
  | Spin_direction -> { draft with clockwise = (value = "clockwise") }
  | Core -> { draft with core = Option.value (Materials.find value) ~default:draft.core }
  | Mantle -> { draft with mantle = Option.value (Materials.find value) ~default:draft.mantle }
  | Core_share -> { draft with core_share = value }
  | Conducting_liquid ->
    { draft with core_assumptions = { draft.core_assumptions with conducting_liquid = (value = "true") } }
  | Convection -> { draft with core_assumptions = { draft.core_assumptions with convection = (value = "true") } }
  | Field_mode -> { draft with dipole = (value = "dipole") }
  | Field_strength -> { draft with field_strength = value }
  | Dynamo_flux -> { draft with dynamo_flux = value }
  | Dynamo_ohmic -> { draft with dynamo_ohmic = value }
  | Dynamo_equatorial -> { draft with dynamo_equatorial = value }
  | Percentage element ->
    let percentages =
      List.map (fun (key, old) -> key, (if key = element then value else old)) draft.percentages
    in
    { draft with percentages }

let ( let* ) = Result.bind

let draft_recipe draft =
  let rec parse amounts = function
    | [] -> Materials.make_recipe (List.rev amounts)
    | (element, value) :: remaining ->
      match Materials.parse_percentage value with
      | None -> Error Materials.Invalid_percentage
      | Some parts -> parse ((element, parts) :: amounts) remaining
  in
  parse [] draft.percentages

let parse_number name value =
  match float_of_string_opt (String.trim value) with
  | Some number -> Ok number
  | None -> Error ("Enter a number for " ^ name ^ ".")

let draft_layers draft =
  let layers =
    match Materials.parse_percentage draft.core_share with
    | Some share -> Materials.make_layers ~core:draft.core ~mantle:draft.mantle ~core_share:share
    | None -> Error Materials.Invalid_percentage
  in
  Result.map_error (fun _ -> "Enter a core mass greater than 0% and less than 100%, with up to two decimal places.") layers

let draft_composition draft =
  if draft.sizing = Layered then draft_layers draft
  else
    match draft_recipe draft with
    | Ok recipe -> Ok recipe
    | Error (Materials.Total _) -> Error "Composition must total 100% by mass."
    | Error Materials.Invalid_percentage ->
      Error "Enter 0–100% for each ingredient, with up to two decimal places."
    | Error Materials.Repeated_element -> Error "Each ingredient can appear once in the recipe."

let draft_size draft =
  match draft.sizing with
  | Manual ->
    let* radius = parse_number "body radius" draft.radius in
    if Scenario.valid_radius radius then Ok (Scenario.Radius radius)
    else Error Scenario.radius_error
  | Layered | Recipe -> Result.map (fun recipe -> Scenario.Composition recipe) (draft_composition draft)

let draft_mass draft =
  let* mass = parse_number "mass" draft.mass in
  if Scenario.valid_mass mass then Ok mass else Error Scenario.mass_error

let draft_body draft =
  if draft.kind = Scenario.Tracer then Ok (0., Scenario.Radius 0.)
  else
    let* mass = draft_mass draft in
    let* size = draft_size draft in
    Ok (mass, size)

let draft_spin_hours draft =
  let* hours = if draft.kind = Scenario.Tracer then Ok 0. else parse_number "spin period" draft.spin_hours in
  if hours < 0. then Error "Spin period must be zero or positive."
  else Ok (if draft.clockwise then -.hours else hours)

let draft_spin draft =
  let* hours = draft_spin_hours draft in
  if Scenario.valid_spin_hours hours then Ok (spin_from_hours hours) else Error Scenario.spin_hours_error

let edited_spin edit =
  let draft = edit.recipe_draft in
  let value = String.trim draft.spin_hours in
  let old_period = spin_hours edit.starting_spin in
  let unchanged_period =
    if Float.is_finite old_period then float_of_string_opt value = Some old_period
    else value = ""
  in
  (* Preserve the exact rate, including imported periods beyond the editor's input range. *)
  if unchanged_period then
    Ok (if (edit.starting_spin < 0.) = draft.clockwise || edit.starting_spin = 0.
      then edit.starting_spin else -.edit.starting_spin)
  else draft_spin draft

let edited_orientation edit =
  let* degrees = parse_number "starting orientation" edit.orientation_input in
  if not (Float.is_finite degrees) then Error "Enter a finite starting orientation in degrees."
  else if degrees = orientation_degrees edit.starting_phase then Ok edit.starting_phase
  else Ok (phase_from_degrees degrees)

let draft_path draft =
  let* distance = parse_number "starting distance" draft.distance in
  let* angle = parse_number "starting angle" draft.angle in
  let* eccentricity = parse_number "eccentricity" draft.eccentricity in
  let* shape = Orbit_shape.make ~eccentricity ~direction:draft.orbit_direction in
  Ok (distance, angle, shape)

let orbit_preview model =
  let draft = model.draft in
  let* mass, size = draft_body draft in
  let radius = Scenario.radius_of_size ~mass size in
  let* () =
    if draft.kind = Scenario.Tracer || Scenario.valid_radius radius then Ok ()
    else Error Scenario.radius_error
  in
  let* distance, angle, shape = draft_path draft in
  let* primary = Scenario.orbit_primary model.system ~parent:draft.parent ~radius ~distance ~phase:angle in
  let estimate = Orbit_shape.estimate shape ~primary_mass:primary.mass ~mass ~distance in
  Ok (shape, angle, primary.name, estimate)

let draft_magnetism ?(keep_empty_core = true) draft =
  if draft.kind = Scenario.Tracer then Ok Magnetism.none
  else
    let* field =
      if not draft.dipole then Ok Magnetism.unspecified
      else
        let strength = Option.bind (float_of_string_opt draft.field_strength) Magnetism.dipole in
        match strength with
        | Some field -> Ok field
        | None -> Error "Enter a surface field strength greater than 0 µT."
    in
    let assumptions = draft.core_assumptions in
    let has_assumptions = keep_empty_core || assumptions.conducting_liquid || assumptions.convection in
    let core = if draft.sizing = Layered && has_assumptions then Some assumptions else None in
    Ok { Magnetism.field; core }

let draft_dynamo draft spin =
  let* rate = spin in
  let missing = Magnetism.missing_conditions ~rotating:(rate <> 0.) (Some draft.core_assumptions) in
  if draft.sizing <> Layered || draft.kind = Scenario.Tracer then Error "Choose core + mantle sizing."
  else if missing <> [] then Error ("Required for the estimate: " ^ String.concat ", " missing ^ ".")
  else
    let* recipe = draft_layers draft in
    let* effective_flux = parse_number "effective convective flux" draft.dynamo_flux in
    let* ohmic_percent = parse_number "Ohmic dissipation share" draft.dynamo_ohmic in
    let* equatorial_percent = parse_number "equatorial dipole share" draft.dynamo_equatorial in
    let estimate = Option.bind (Materials.layers recipe) (fun layers ->
      Magnetism.estimate_dynamo layers ~effective_flux
        ~ohmic_fraction:(ohmic_percent /. 100.) ~equatorial_fraction:(equatorial_percent /. 100.)) in
    match estimate with
    | Some estimate -> Ok estimate
    | None -> Error "Use positive flux and shares above 0% and at most 100%."

let with_dynamo_estimate draft (estimate : Magnetism.dynamo_estimate) =
  { draft with dipole = true; field_strength = Printf.sprintf "%.17g" estimate.surface_equator_microteslas }

let set_system model (system : Scenario.system) =
  { model with system; timeline = Scenario.timeline model.preset system
  ; initial = initial_sample system.bodies; undo_velocity = None; maneuvers = [] }

let set_velocity model ~id velocity =
  let bodies =
    Array.map (fun body -> if body.id = id then { body with velocity } else body) model.initial.bodies
  in
  set_system model { model.system with bodies }

let pair (sample : sample) first second =
  let find id = Array.find_opt (fun body -> body.id = id) sample.bodies in
  match find first, find second with Some first, Some second -> Some (first, second) | _ -> None

let change_velocity model reference direction delta_km_s =
  match pair model.initial model.selected reference with
  | Some (body, reference) ->
    (match Maneuver.change ~reference body ~direction ~delta_km_s with
     | Ok velocity -> { (set_velocity model ~id:body.id velocity) with undo_velocity = Some (body.id, body.velocity) }
     | Error _ -> model)
  | None -> model

let change_kind model kind =
  let draft = model.draft in
  let old_mass, old_radius, old_distance = defaults draft.kind in
  let mass, radius, distance = defaults kind in
  let prefer_default current previous next = if current = previous then next else current in
  let parent =
    if kind = Scenario.Moon && Scenario.kind model.system draft.parent = Scenario.Star
       && Scenario.kind model.system model.selected = Scenario.Planet
    then model.selected
    else draft.parent
  in
  { model with
    draft =
      { draft with
        kind
      ; mass = prefer_default draft.mass old_mass mass
      ; radius = prefer_default draft.radius old_radius radius
      ; distance = prefer_default draft.distance old_distance distance
      ; parent
      }
  ; error = None
  }

let recipe_target_kind model =
  match model.draft.kind with
  | Scenario.Tracer when not model.form_open -> Scenario.Planet
  | kind -> kind

let reusable_recipe model =
  match model.mode with
  | Replay _ -> None
  | Setup ->
    let kind = recipe_target_kind model in
    match List.assoc_opt model.selected model.system.recipes with
    | Some _ as recipe when kind <> Scenario.Tracer && Scenario.can_add model.system kind -> recipe
    | _ -> None

let percentage parts = Printf.sprintf "%g" (float_of_int parts /. 100.)

let mixed_draft draft recipe =
  let ingredients = Materials.ingredients recipe in
  let percentages = List.map (fun ingredient ->
    let parts = Option.value (List.assoc_opt ingredient ingredients) ~default:0 in
    ingredient, percentage parts)
    Materials.catalog
  in
  { draft with sizing = Recipe; percentages }

let draft_with_recipe draft recipe =
  match Materials.layers recipe with
  | Some layers ->
    { draft with sizing = Layered; core = layers.core; mantle = layers.mantle
    ; core_share = percentage layers.core_share
    }
  | None -> mixed_draft draft recipe

let layered_draft draft recipe =
  let ingredients =
    Materials.ingredients recipe |> List.stable_sort (fun (_, a) (_, b) -> Int.compare b a)
  in
  match ingredients with
  | [ material, _ ] -> { draft with sizing = Layered; core = material; mantle = material; core_share = "50" }
  | (first, first_parts) :: (second, second_parts) :: remaining ->
    let core, mantle, parts =
      if (Materials.describe first).density >= (Materials.describe second).density
      then first, second, first_parts
      else second, first, second_parts
    in
    let core_share = if remaining = [] then percentage parts else "" in
    { draft with sizing = Layered; core; mantle; core_share }
  | [] -> { draft with sizing = Layered; core_share = "" }

let use_recipe model =
  match reusable_recipe model with
  | None -> model
  | Some recipe ->
    let kind = recipe_target_kind model in
    let model = if model.draft.kind = kind then model else change_kind model kind in
    let draft = draft_with_recipe model.draft recipe in
    { model with draft; form_open = true; error = None }

let open_recipe_editor model =
  match Array.find_opt (fun body -> body.id = model.selected) model.initial.bodies with
  | Some body when not (is_tracer body) ->
    let draft = default_draft ~kind:(Scenario.kind model.system body.id) model.initial.bodies in
    let draft =
      match List.assoc_opt body.id model.system.recipes with
      | Some recipe -> draft_with_recipe draft recipe
      | None ->
        let percentages = List.map (fun material -> material, "") Materials.catalog in
        { draft with percentages; core_share = "" }
    in
    let settings = Body_properties.magnetism model.system body.id in
    let strength = Magnetism.surface_strength settings.field in
    let period = spin_hours body.spin in
    let recipe_draft =
      { draft with name = body.name; mass = Printf.sprintf "%.17g" body.mass
      ; radius = Printf.sprintf "%.17g" body.radius
      ; spin_hours = if Float.is_finite period then Printf.sprintf "%.17g" period else ""
      ; clockwise = body.spin < 0.
      ; dipole = Option.is_some strength
      ; field_strength = Option.fold ~none:draft.field_strength ~some:(Printf.sprintf "%.17g") strength
      ; core_assumptions = Option.value settings.core ~default:draft.core_assumptions
      }
    in
    let prepared_formats = if draft.sizing = Manual then [] else [ draft.sizing ] in
    { model with recipe_edit = Some
        { target = body.id; starting_radius = body.radius; starting_spin = body.spin
        ; starting_phase = body.phase; orientation_input = Printf.sprintf "%.17g" (orientation_degrees body.phase)
        ; recipe_draft
        ; prepared_formats; recipe_error = None
        } }
  | _ -> model

let set_recipe_sizing model edit sizing =
  let draft = edit.recipe_draft in
  if sizing = draft.sizing then model
  else
    let recipe_draft, prepared_formats =
      if sizing = Manual || List.mem sizing edit.prepared_formats then { draft with sizing }, edit.prepared_formats
      else
        let other = if sizing = Layered then Recipe else Layered in
        let saved = List.assoc_opt edit.target model.system.recipes in
        let recipe =
          if List.mem other edit.prepared_formats then
            match draft_composition { draft with sizing = other } with
            | Ok recipe -> Some recipe
            | Error _ -> saved
          else saved
        in
        let next = match recipe with
          | Some recipe -> if sizing = Layered then layered_draft draft recipe else mixed_draft draft recipe
          | None -> { draft with sizing }
        in
        next, sizing :: edit.prepared_formats
    in
    { model with recipe_edit = Some { edit with recipe_draft; prepared_formats; recipe_error = None } }

let save_recipe model edit =
  let result =
    let* mass, size = draft_body edit.recipe_draft in
    let* spin = edited_spin edit in
    let* phase = edited_orientation edit in
    let saved = Body_properties.magnetism model.system edit.target in
    let* magnetism = draft_magnetism ~keep_empty_core:(Option.is_some saved.core) edit.recipe_draft in
    Scenario.set_body_properties model.system ~id:edit.target ~mass ~spin ~phase ~magnetism size
  in
  match result with
  | Ok system ->
    { model with system; timeline = Scenario.timeline model.preset system
    ; initial = initial_sample system.bodies; recipe_edit = None }
  | Error message -> { model with recipe_edit = Some { edit with recipe_error = Some message } }

let submit model =
  let draft = model.draft in
  let bodies = model.initial.bodies in
  let name = String.trim draft.name in
  let name =
    if name = "" then Printf.sprintf "%s %d" (Scenario.kind_label draft.kind) (Array.length bodies + 1)
    else name
  in
  let result =
    let* mass, size = draft_body draft in
    let* distance, phase, shape = draft_path draft in
    let* spin_hours = draft_spin_hours draft in
    let planet : Scenario.planet =
      { name; kind = draft.kind; mass; size; parent = draft.parent; distance; phase; spin_hours }
    in
    let* magnetism = draft_magnetism draft in
    let* system = Scenario.add ~shape ~magnetism model.system planet in
    Ok (system, phase)
  in
  match result with
  | Error message -> { model with error = Some message }
  | Ok (system, phase) ->
    { (set_system model system) with
      selected = system.bodies.(Array.length system.bodies - 1).id
    ; draft = { draft with name = ""; angle = Printf.sprintf "%.0f" (mod_float (phase +. 57.) 360.) }
    ; form_open = false
    ; error = None
    }

let last replay = Replay.available replay.track
let replay model value =
  let resolve = Replay.resolve value.track ~frame:value.index in
  let selected = Option.value (resolve model.selected) ~default:value.sample.bodies.(0).id in
  { model with mode = Replay value; selected; followed = Option.bind model.followed resolve }

let return_to_setup model value =
  let resolve = Replay.resolve value.track ~frame:0 in
  { model with mode = Setup
  ; selected = Option.value (resolve model.selected) ~default:model.initial.bodies.(0).id
  ; followed = Option.bind model.followed resolve
  }
let select_frame value index =
  let index = max 0 (min (last value) index) in
  if index = value.index then value
  else { value with index; sample = Replay.sample value.track index }

let seek value index = { (select_frame value index) with playing = false; requested = None }

let can_schedule_maneuver model =
  match model.mode with
  | Replay value ->
    value.index > 0 && not value.playing && value.requested = None
    && List.for_all (fun (plan : Physics.maneuver) -> plan.frame < value.index) model.maneuvers
  | _ -> false

let start_run ?requested model =
  let { Scenario.duration; intervals; _ } = model.timeline in
  let track = Replay.create ~maneuvers:model.maneuvers ~duration ~intervals ~recipes:model.system.recipes
    ~elemental_references:model.system.elemental_references model.initial in
  let playing = Option.is_none requested in
  let requested = match requested with Some (0, _) -> None | _ -> requested in
  replay { model with form_open = false; recipe_edit = None; error = None }
    { track; index = 0; sample = model.initial; playing; requested }

let schedule_maneuver model run reference direction delta_km_s =
  match pair run.sample model.selected reference with
  | None -> model
  | Some (body, reference) ->
    match Maneuver.increment ~reference body ~direction ~delta_km_s with
    | Error _ -> model
    | Ok delta ->
      let maneuver : Physics.maneuver = { frame = run.index; body_id = body.id; delta } in
      start_run ~requested:(run.index, body.id) { model with maneuvers = model.maneuvers @ [ maneuver ] }

let load_shared model (setup : Shared_setup.t) =
  let fresh = make_system setup.preset setup.system in
  let selected = if Array.exists (fun body -> body.id = setup.selected) setup.system.bodies then setup.selected else fresh.selected in
  let rotation, followed =
    match setup.rotation with
    | Default ->
      let followed =
        if setup.preset = Scenario.Moon_demo then Option.map (fun _ -> selected) fresh.followed
        else fresh.followed
      in
      (if setup.maneuvers = [] then fresh.rotation else None), followed
    | Off -> None, None
    | Pair (primary, secondary) -> Camera.pair setup.system.bodies ~primary ~secondary, None
  in
  let fresh = { fresh with collision = setup.collision; maneuvers = setup.maneuvers; selected; followed; rotation
              ; speed = model.speed; trails = model.trails } in
  match setup.frame with None -> fresh | Some index -> start_run ~requested:(index, setup.selected) fresh

let update model action =
  match action, model.mode with
  | Load preset, _ -> { (make preset) with speed = model.speed; trails = model.trails }
  | Load_shared setup, _ -> load_shared model setup
  | Select id, _ -> if id = model.selected then model else { model with selected = id }
  | Toggle_form, Setup -> { model with form_open = not model.form_open; error = None }
  | Use_recipe, Setup -> use_recipe model
  | Open_recipe_editor, Setup when Option.is_none model.recipe_edit -> open_recipe_editor model
  | Change_orientation orientation_input, Setup ->
    (match model.recipe_edit with
     | Some edit -> { model with recipe_edit = Some { edit with orientation_input; recipe_error = None } }
     | None -> model)
  | Set_recipe_sizing sizing, Setup ->
    Option.fold ~none:model ~some:(fun edit -> set_recipe_sizing model edit sizing) model.recipe_edit
  | Change_recipe ((Mass | Radius | Spin_hours | Spin_direction | Percentage _ | Core | Mantle | Core_share
                   | Field_mode | Field_strength | Conducting_liquid | Convection
                   | Dynamo_flux | Dynamo_ohmic | Dynamo_equatorial) as field, value), Setup ->
    (match model.recipe_edit with
     | Some edit ->
       let recipe_draft = edit_draft edit.recipe_draft field value in
       { model with recipe_edit = Some { edit with recipe_draft; recipe_error = None } }
     | None -> model)
  | Apply_edit_dynamo, Setup ->
    (match model.recipe_edit with
     | Some edit ->
       (match draft_dynamo edit.recipe_draft (edited_spin edit) with
        | Ok estimate ->
          let recipe_draft = with_dynamo_estimate edit.recipe_draft estimate in
          { model with recipe_edit = Some { edit with recipe_draft; recipe_error = None } }
        | Error _ -> model)
     | None -> model)
  | Save_recipe, Setup -> Option.fold ~none:model ~some:(save_recipe model) model.recipe_edit
  | Close_recipe_editor, Setup when Option.is_some model.recipe_edit -> { model with recipe_edit = None }
  | Set_sizing sizing, Setup -> { model with draft = { model.draft with sizing }; error = None }
  | Set_kind kind, Setup -> change_kind model kind
  | Change (field, value), Setup -> { model with draft = edit_draft model.draft field value; error = None }
  | Pick_orbit_position (distance, angle), Setup when model.form_open
      && Float.is_finite distance && distance > 0. && Float.is_finite angle ->
    let draft = { model.draft with distance = Printf.sprintf "%.17g" distance; angle = Printf.sprintf "%.17g" angle } in
    { model with draft; error = None }
  | Apply_dynamo, Setup ->
    (match draft_dynamo model.draft (draft_spin model.draft) with
     | Ok estimate -> { model with draft = with_dynamo_estimate model.draft estimate; error = None }
     | Error _ -> model)
  | Add, Setup -> submit model
  | Change_velocity (reference, direction, delta_km_s), Setup ->
    change_velocity model reference direction delta_km_s
  | Change_velocity (reference, direction, delta_km_s), Replay run when can_schedule_maneuver model ->
    schedule_maneuver model run reference direction delta_km_s
  | Undo_velocity, Setup ->
    (match model.undo_velocity with
     | Some (id, velocity) when id = model.selected -> set_velocity model ~id velocity
     | _ -> model)
  | Remove_maneuvers_from frame, _ when List.exists (fun (plan : Physics.maneuver) -> plan.frame = frame) model.maneuvers ->
    let maneuvers = List.filter (fun (plan : Physics.maneuver) -> plan.frame < frame) model.maneuvers in
    let next = { model with maneuvers } in
    (match model.mode with
     | Setup -> next
     | Replay run ->
       let requested = Option.value run.requested ~default:(run.index, model.selected) in
       start_run ~requested next)
  | Set_collision collision, Setup when collision <> model.collision ->
    { model with collision; maneuvers = []; error = None }
  | Set_collision _, Setup -> { model with error = None }
  | Remove id, Setup when Scenario.can_remove model.system ~id ->
    let system = Scenario.remove model.system ~id in
    let primary = Option.get (Array.find_opt (fun body -> not (is_tracer body)) system.bodies) in
    let fallback value = if value = id then primary.id else value in
    { (set_system model system) with
      selected = fallback model.selected
    ; draft = { model.draft with parent = fallback model.draft.parent }
    ; followed = (if model.followed = Some id then None else model.followed)
    ; rotation = (match model.rotation with
        | Some pair when id = pair.primary || id = pair.secondary -> None
        | rotation -> rotation)
    ; error = None
    }
  | Start, Setup when Array.length model.initial.bodies >= 2 ->
    start_run model
  | Receive (start, chunk, impacts, maneuvers), Replay value ->
    if Replay.append ~maneuvers value.track ~start ~impacts chunk then
      match value.requested with
      | Some (index, selected) when index <= last value ->
        let selected = Option.value (Replay.resolve value.track ~frame:index selected) ~default:model.selected in
        replay { model with selected } (seek value index)
      | _ -> replay model value
    else model
  | Calculation_failed, Replay value ->
    { (return_to_setup model value) with error = Some "The simulation stopped before finishing. Start again to retry." }
  | Toggle_play, Replay value ->
    let at_end = Replay.complete value.track && value.index = last value in
    let next = if at_end then select_frame value 0 else value in
    replay model { next with playing = not value.playing; requested = None }
  | Tick periods, Replay value when value.playing && periods > 0 ->
    let ready = last value in
    let index =
      if periods > (ready - value.index) / model.speed then ready
      else value.index + (periods * model.speed) in
    if index = value.index then model
    else
      let next = select_frame value index in
      replay model { next with playing = index < ready || not (Replay.complete value.track) }
  | Seek index, Replay value -> replay model (seek value index)
  | Jump (index, selected), Replay value -> replay { model with selected } (seek value index)
  | Step, Replay value -> replay model (seek value (value.index + 1))
  | Restart, Replay value -> replay model (seek value 0)
  | Edit, Replay value -> return_to_setup model value
  | Speed speed, _ when List.mem speed [ 1; 2; 4 ] -> { model with speed }
  | Toggle_trails, _ -> { model with trails = not model.trails }
  | Toggle_follow, _ ->
    { model with followed = (if Option.is_some model.followed then None else Some model.selected)
    ; rotation = None; zoom = 1. }
  | Toggle_rotation, _ ->
    (match model.rotation, Camera.default_pair model.initial.bodies with
     | Some _, _ -> { model with followed = None; rotation = None; zoom = 1. }
     | None, Some pair -> { model with followed = None; rotation = Some pair; zoom = 1. }
     | None, None -> model)
  | Set_rotation (primary, secondary), _ ->
    (match Camera.pair model.initial.bodies ~primary ~secondary with
     | Some pair -> { model with followed = None; rotation = Some pair }
     | None -> model)
  | Zoom amount, _ -> { model with zoom = max 0.15 (min 32. (model.zoom *. amount)) }
  | Fit, _ -> { model with zoom = 1. }
  | Fit_solar fit, _ when model.preset = Solar_system ->
    let followed = Option.map (fun body -> body.id) (sun model.preset (current model).bodies) in
    { model with followed; rotation = None; zoom = (if fit = `Inner then solar_inner_zoom else 1.) }
  | _ -> model

let radial_extent ~rotating model =
  let bodies = model.initial.bodies in
  let extent_from origin =
    Array.fold_left (fun bound body -> max bound (distance origin body.position +. body.radius)) 1e-4 bodies
  in
  let focus_bodies =
    match model.mode with
    | Replay value when Option.is_some (Option.bind model.followed (Replay.remnant_inventory value.track)) ->
      value.sample.bodies
    | _ -> bodies
  in
  match Option.bind model.followed (fun id -> Array.find_opt (fun body -> body.id = id) focus_bodies) with
  | None ->
    let rotation =
      if rotating then Option.bind model.rotation (fun pair -> Camera.frame_at pair (body_position model.initial))
      else None
    in
    let origin = match rotation with Some frame -> frame.origin | None -> { x = 0.; y = 0. } in
    extent_from origin
  | Some origin when model.preset = Solar_system && origin.id = Planetary_ephemeris.sun_id ->
    extent_from origin.position
  | Some origin ->
    let closest =
      Array.fold_left
        (fun bound body ->
          if body.id = origin.id then bound else min bound (distance origin.position body.position))
        infinity focus_bodies
    in
    max (max 1e-4 (3. *. origin.radius)) (if Float.is_finite closest then closest else 0.)

let energy_drift model =
  match model.mode with
  | Setup -> if model.initial.energy = 0. then None else Some 0.
  | Replay value -> Replay.energy_drift value.track ~frame:value.index
