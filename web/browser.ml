open Js_of_ocaml
open Orbit
open Physics
open Session

let document = Dom_html.document
let get = Dom_html.getElementById
let string = Js.string
let text node value = node##.textContent := Js.some (string value)
let set id value =
  let node = get id in
  if (Js.Opt.to_option node##.textContent |> Option.map Js.to_string) <> Some value then text node value
let attribute node key value =
  let key = string key and value = string value in
  if Js.Opt.to_option (node##getAttribute key) <> Some value then node##setAttribute key value
let add parent child = Dom.appendChild parent child

let flag_node node key value =
  let key = string key in
  if Js.to_bool (node##hasAttribute key) <> value then
    if value then node##setAttribute key (string "") else node##removeAttribute key

let flag id key value = flag_node (get id) key value
let hide id = flag id "hidden"
let disable id = flag id "disabled"
let input id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.input |> Option.get
let select id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.select |> Option.get

let render_field_validation id error_id result =
  let node = get id in
  match result with
  | Ok _ ->
    flag_node node "aria-invalid" false;
    hide error_id true;
    set error_id ""
  | Error message ->
    attribute node "aria-invalid" "true";
    hide error_id false;
    set error_id message

let on node event f =
  ignore (Dom_html.addEventListener node event (Dom_html.handler (fun e -> f e; Js._true)) Js._false)

let click id f = on (get id) Dom_html.Event.click (fun _ -> f ())

let simulation_skip target =
  let skip = get "skip-simulation" in
  attribute skip "href" ("#" ^ target);
  on skip Dom_html.Event.click (fun event ->
    Dom.preventDefault event;
    (get target)##focus)

let download_csv ~link_id ~filename contents =
  let link = Dom_html.getElementById_coerce link_id Dom_html.CoerceTo.a |> Option.get in
  let window = Dom_html.window in
  let urls = window##._URL in
  let blob = File.blob_from_string ~contentType:"text/csv;charset=utf-8" contents in
  let href = urls##createObjectURL blob in
  link##.href := href;
  attribute link "download" filename;
  link##click;
  ignore (window##setTimeout (Js.wrap_callback (fun () -> urls##revokeObjectURL href)) (Js.number_of_float 10_000.))

let numeric value = Printf.sprintf "%.4g" value
let time_unit model =
  let duration = model.timeline.duration in
  if duration >= 2. then 1., "yr"
  else if duration *. 365.25 >= 2. then 365.25, "d"
  else if duration *. 8766. >= 2. then 8766., "hr"
  else 525_960., "min"

let time model value =
  let scale, unit = time_unit model in
  Printf.sprintf "%.2f %s" (value *. scale) unit
let percent parts = Printf.sprintf "%g%%" (float_of_int parts /. 100.)
let density value = numeric value ^ " g/cm³"
let radius_km au = Printf.sprintf "%.0f km" (Materials.kilometers au)
let length au =
  let km = Materials.kilometers au in
  if au >= 0.01 then numeric au ^ " AU"
  else if km >= 1. then radius_km au
  else Printf.sprintf "%.0f m" (km *. 1000.)

let body_kinds =
  [ "planet", Scenario.Planet; "moon", Scenario.Moon; "asteroid", Scenario.Asteroid; "tracer", Scenario.Tracer ]

let set_input id value =
  let node = input id in
  if Js.to_string node##.value <> value then node##.value := string value

let get_select id = Js.to_string (select id)##.value
let set_select id value =
  let node = select id in
  if Js.to_string node##.value <> value then node##.value := string value
let set_checked id checked = (input id)##.checked := Js.bool checked

let recipe_input_id ingredient = "recipe-" ^ Materials.key ingredient

let estimated_radius draft recipe =
  match float_of_string_opt draft.mass with
  | Some mass when Scenario.valid_mass mass -> radius_km (Materials.radius_au ~mass recipe)
  | _ -> "—"

let core_radius layers = Printf.sprintf "%.1f%% of body radius" (100. *. Materials.core_radius_fraction layers)

let details_open id = Js.to_bool ((get id)##hasAttribute (string "open"))

let render_elemental_shares ~bar ~shares ~mass (inventory : Materials.inventory) =
  let element_name = function
    | Materials.Fe -> "Iron" | Ni -> "Nickel" | Si -> "Silicon"
    | C -> "Carbon" | Mg -> "Magnesium" | O -> "Oxygen"
    | S -> "Sulfur" | Ca -> "Calcium" | Al -> "Aluminum"
    | H -> "Hydrogen" | He -> "Helium"
  in
  let known = List.map (fun (element, mass) -> element_name element, mass)
    (Materials.elemental_masses inventory)
    |> List.stable_sort (fun (_, first) (_, second) -> Float.compare second first) in
  let bar = get bar and shares = get shares in
  text bar "";
  text shares "";
  List.iter (fun (name, element_mass) ->
    if element_mass > 0. then (
      let percent = 100. *. (element_mass /. mass) in
      let element = String.lowercase_ascii name in
      let segment = Dom_html.createSpan document in
      attribute segment "data-element" element;
      attribute segment "style" (Printf.sprintf "width: %.12g%%" percent);
      add bar segment;
      let row = Dom_html.createDiv document in
      let label = document##createElement (string "dt") in
      let value = document##createElement (string "dd") in
      attribute row "class" "elemental-share";
      attribute row "data-element" element;
      text label name;
      text value (if percent < 0.01 then "<0.01%" else Printf.sprintf "%.2f%%" percent);
      add row label;
      add row value;
      add shares row))
    (known @ [ "Other elements", inventory.other; "Unknown", inventory.unknown ])

let last_elemental_preview = ref None

let render_elemental_preview recipe =
  if details_open "draft-elemental-composition" then (
    let valid = Option.is_some recipe in
    hide "draft-elemental-empty" valid;
    hide "draft-elemental-bar" (not valid);
    hide "draft-elemental-shares" (not valid);
    Option.iter (fun current ->
      if !last_elemental_preview <> recipe then (
        (* Mass fractions depend only on the recipe, so preview with unit mass. *)
        let inventory = Materials.inventory ~mass:1. (Some current) in
        render_elemental_shares ~bar:"draft-elemental-bar" ~shares:"draft-elemental-shares" ~mass:1. inventory;
        last_elemental_preview := recipe))
      recipe)

let render_recipe ?(prefix = "") draft =
  List.iter (fun (element, value) -> set_input (prefix ^ recipe_input_id element) value) draft.percentages;
  let recipe = draft_recipe draft in
  let status =
    match recipe with
    | Ok _ -> "Total 100%"
    | Error (Materials.Total total) when total < 10_000 ->
      Printf.sprintf "Total %s · %s remaining" (percent total) (percent (10_000 - total))
    | Error (Materials.Total total) ->
      Printf.sprintf "Total %s · %s over" (percent total) (percent (total - 10_000))
    | Error Materials.Invalid_percentage -> "Use 0–100%, with up to two decimal places."
    | Error Materials.Repeated_element -> "Each ingredient can appear once."
  in
  let output = get (prefix ^ "recipe-total") in
  if (Js.Opt.to_option output##.textContent |> Option.map Js.to_string) <> Some status
  then text output status;
  attribute output "data-valid" (string_of_bool (Result.is_ok recipe));
  hide (prefix ^ "recipe-estimate") (Result.is_error recipe);
  match recipe with
  | Error _ -> None
  | Ok recipe ->
    set (prefix ^ "recipe-density") (density (Materials.density recipe));
    set (prefix ^ "recipe-radius") (estimated_radius draft recipe);
    Some recipe

let render_layers ?(prefix = "") draft =
  set_select (prefix ^ "core-material") (Materials.key draft.core);
  set_select (prefix ^ "mantle-material") (Materials.key draft.mantle);
  set_input (prefix ^ "core-share") draft.core_share;
  let recipe = draft_layers draft in
  hide (prefix ^ "layer-error") (Result.is_ok recipe);
  hide (prefix ^ "layer-estimate") (Result.is_error recipe);
  match recipe with
  | Error error ->
    set (prefix ^ "layer-error") error;
    None
  | Ok recipe ->
    set (prefix ^ "layer-density") (density (Materials.density recipe));
    set (prefix ^ "layer-radius") (estimated_radius draft recipe);
    Option.iter (fun layers -> set (prefix ^ "layer-core-radius") (core_radius layers)) (Materials.layers recipe);
    Some recipe

let sizing_key = function Manual -> "manual" | Recipe -> "recipe" | Layered -> "layered"

let dynamo_status ~rotating core =
  match Magnetism.missing_conditions ~rotating core with
  | [] -> "Dynamo inputs present · conducting liquid and convection assumed, body rotating."
  | missing -> "Dynamo inputs missing · " ^ String.concat ", " missing ^ "."

let render_dynamo ?(prefix = "") draft spin =
  let id name = prefix ^ "dynamo-" ^ name in
  let layered = draft.sizing = Layered && draft.kind <> Scenario.Tracer in
  hide (id "estimate") (not layered);
  if layered && details_open (id "estimate") then (
    set_input (id "flux") draft.dynamo_flux;
    set_input (id "ohmic") draft.dynamo_ohmic;
    set_input (id "equatorial") draft.dynamo_equatorial;
    let estimate = draft_dynamo draft spin in
    disable (id "apply") (Result.is_error estimate);
    set (id "result")
      (match estimate with
       | Ok reading ->
         Printf.sprintf "Core RMS %.4g mT · Surface equator %.4g µT"
           (reading.core_rms_microteslas /. 1000.) reading.surface_equator_microteslas
       | Error message -> message))

let render_field_editor draft spin =
  let layered = draft.sizing = Layered in
  set_select "edit-field-mode" (if draft.dipole then "dipole" else "unspecified");
  set_input "edit-field-strength" draft.field_strength;
  hide "edit-dipole-input" (not draft.dipole);
  disable "edit-field-strength" (not draft.dipole);
  hide "edit-core-options" (not layered);
  disable "edit-core-options" (not layered);
  set_checked "edit-core-liquid" draft.core_assumptions.conducting_liquid;
  set_checked "edit-core-convection" draft.core_assumptions.convection;
  hide "edit-dynamo-preview" (not layered || Result.is_error spin);
  if layered then Result.iter (fun rate ->
    set "edit-dynamo-preview" (dynamo_status ~rotating:(rate <> 0.) (Some draft.core_assumptions))) spin;
  render_dynamo ~prefix:"edit-" draft spin;
  let magnetism = draft_magnetism draft in
  let field_at_two = Option.bind (Result.to_option magnetism) (fun settings ->
    Magnetism.equatorial_at ~radius_ratio:2. settings.Magnetism.field) in
  hide "edit-field-preview" (Option.is_none field_at_two);
  Option.iter (fun field -> set "edit-field-two" (numeric field ^ " µT")) field_at_two;
  render_field_validation "edit-field-strength" "edit-field-error" magnetism;
  Result.is_ok magnetism

let render_recipe_editor model =
  let dialog : Dom_html.dialogElement Js.t = Js.Unsafe.coerce (get "recipe-editor") in
  let open_ = Js.to_bool dialog##.open_ in
  match model.recipe_edit with
  | None -> if open_ then dialog##close
  | Some edit ->
    let draft = edit.recipe_draft in
    set "recipe-editor-title" ("Edit body " ^ draft.name);
    set "recipe-editor-radius" (length edit.starting_radius);
    set_input "edit-mass" draft.mass;
    let mass_check = draft_mass draft in
    render_field_validation "edit-mass" "edit-mass-error" mass_check;
    let mass = Result.to_option mass_check in
    set_select "edit-sizing" (sizing_key draft.sizing);
    let settings = Body_properties.magnetism model.system edit.target in
    let core_assumptions = Option.is_some settings.core in
    let note = match draft.sizing with
      | Manual when List.mem_assoc edit.target model.system.recipes ->
        Some (if core_assumptions then "Saving a manual radius clears the recipe and the core's dynamo assumptions."
          else "Saving a manual radius clears the recipe.")
      | Recipe when core_assumptions -> Some "Saving a mixed recipe clears the core's dynamo assumptions."
      | _ -> None
    in
    hide "edit-sizing-note" (Option.is_none note);
    Option.iter (set "edit-sizing-note") note;
    List.iter (fun (id, sizing) ->
      let inactive = sizing <> draft.sizing in
      hide id inactive;
      disable id inactive)
      [ "edit-radius-fields", Manual; "edit-recipe-fields", Recipe; "edit-layer-fields", Layered ];
    let valid = match draft.sizing with
      | Recipe -> Option.is_some (render_recipe ~prefix:"edit-" draft)
      | Layered -> Option.is_some (render_layers ~prefix:"edit-" draft)
      | Manual ->
        set_input "edit-radius" draft.radius;
        let size = draft_size draft in
        render_field_validation "edit-radius" "edit-radius-error" size;
        let radius = match size with
          | Ok (Scenario.Radius radius) -> Some radius
          | _ -> None
        in
        let estimate = Option.bind radius (fun radius ->
          Option.map (fun mass -> Materials.bulk_density ~mass ~radius) mass) in
        hide "edit-radius-estimate" (Option.is_none estimate);
        Option.iter (fun value -> set "edit-radius-density" (density value)) estimate;
        Option.is_some radius
    in
    set_input "edit-spin-hours" draft.spin_hours;
    set_select "edit-spin-direction" (if draft.clockwise then "clockwise" else "counterclockwise");
    let legacy_period = not (Float.is_finite (spin_hours edit.starting_spin)) in
    attribute (input "edit-spin-hours") "placeholder" (if legacy_period then "Existing period" else "");
    let spin = edited_spin edit in
    render_field_validation "edit-spin-hours" "edit-spin-error" spin;
    set_input "edit-orientation" edit.orientation_input;
    let orientation = edited_orientation edit in
    render_field_validation "edit-orientation" "edit-orientation-error" orientation;
    hide "edit-orientation-preview" (Result.is_error orientation);
    (match orientation with
     | Error _ -> ()
     | Ok phase ->
       attribute (get "edit-orientation-preview") "style"
         (Printf.sprintf "--orientation: %.8fdeg" (-. (orientation_degrees phase))));
    let field_valid = render_field_editor draft spin in
    disable "recipe-editor-save" (not valid || Option.is_none mass || Result.is_error spin
      || Result.is_error orientation || not field_valid);
    hide "recipe-editor-error" (Option.is_none edit.recipe_error);
    Option.iter (set "recipe-editor-error") edit.recipe_error;
    if not open_ then dialog##showModal

let period_label years =
  let days = years *. 365.25 in
  if years >= 1. then numeric years ^ " yr"
  else if days >= 1. then numeric days ^ " d"
  else if days *. 24. >= 1. then numeric (days *. 24.) ^ " hr"
  else numeric (days *. 1440.) ^ " min"

let render_orbit ~show_error model =
  let draft = model.draft in
  set_input "orbit-eccentricity" draft.eccentricity;
  set_select "orbit-direction" (if draft.orbit_direction = Clockwise then "clockwise" else "counterclockwise");
  let elliptical =
    Option.fold ~none:false ~some:(fun value -> value > 0. && value < 1.) (float_of_string_opt draft.eccentricity)
  in
  set "orbit-distance-label" (if elliptical then "Periapsis (AU)" else "Orbit radius (AU)");
  set "orbit-angle-label" (if elliptical then "Periapsis angle (°)" else "Starting angle (°)");
  let preview = orbit_preview model in
  hide "orbit-preview" (Result.is_error preview);
  hide "orbit-estimate" (Result.is_error preview);
  hide "orbit-preview-error" (not show_error || Result.is_ok preview);
  match preview with
  | Error message -> set "orbit-preview-error" (if show_error then message else "")
  | Ok (shape, angle, primary, estimate) ->
    set "orbit-preview-error" "";
    set "orbit-preview-primary" primary;
    set "orbit-periapsis" (length estimate.periapsis);
    set "orbit-apoapsis" (length estimate.apoapsis);
    set "orbit-period" (period_label estimate.period);
    Orbit_preview_plot.draw shape angle

let picking_orbit = ref false

let set_orbit_picker active =
  picking_orbit := active;
  hide "orbit-pick-panel" (not active);
  flag Plot.element "data-picking-orbit" active;
  attribute (get "orbit-pick-position") "aria-pressed" (string_of_bool active);
  if active then set "orbit-pick-hint" "Select the starting point in the orbit view."

let render_form model setup =
  let open_ = setup && model.form_open in
  if not open_ && !picking_orbit then set_orbit_picker false;
  hide "planet-form" (not open_);
  hide "add-planet" (not setup);
  hide "edit-system" setup;
  let at_capacity = not (Scenario.can_add model.system Scenario.Planet || Scenario.can_add model.system Scenario.Tracer) in
  disable "add-planet" (not open_ && at_capacity);
  set "add-planet" (if open_ then "Cancel" else "Add body");
  attribute (get "add-planet") "aria-expanded" (string_of_bool open_);
  if open_ then (
    let draft = model.draft in
    let tracer = draft.kind = Scenario.Tracer in
    let using_recipe = not tracer && draft.sizing = Recipe in
    let using_layers = not tracer && draft.sizing = Layered in
    let using_dipole = not tracer && draft.dipole in
    let body_kind =
      List.find_map (fun (key, kind) -> if kind = draft.kind then Some key else None) body_kinds
      |> Option.value ~default:"planet"
    in
    set_select "body-kind" body_kind;
    hide "physical-fields" tracer;
    hide "tracer-note" (not tracer);
    disable "planet-mass" tracer;
    disable "spin-hours" tracer;
    set_input "planet-name" draft.name;
    set_input "planet-mass" draft.mass;
    set_input "planet-radius" draft.radius;
    set_input "spin-hours" draft.spin_hours;
    set_select "spin-direction" (if draft.clockwise then "clockwise" else "counterclockwise");
    set_select "planet-sizing" (sizing_key draft.sizing);
    hide "manual-radius" (draft.sizing <> Manual);
    disable "planet-radius" (tracer || draft.sizing <> Manual);
    hide "recipe-fields" (not using_recipe);
    disable "recipe-fields" (not using_recipe);
    hide "layer-fields" (not using_layers);
    disable "layer-fields" (not using_layers);
    hide "draft-elemental-composition" (not (using_recipe || using_layers));
    if using_recipe then render_elemental_preview (render_recipe draft)
    else if using_layers then (
      set_checked "core-liquid" draft.core_assumptions.conducting_liquid;
      set_checked "core-convection" draft.core_assumptions.convection;
      render_elemental_preview (render_layers draft));
    set_select "field-mode" (if draft.dipole then "dipole" else "unspecified");
    hide "dipole-input" (not using_dipole);
    disable "field-strength" (not using_dipole);
    set_input "field-strength" draft.field_strength;
    let spin = draft_spin draft in
    render_dynamo draft spin;
    set_input "orbit-distance" draft.distance;
    set_input "orbit-angle" draft.angle;
    set_select "orbit-parent" (string_of_int draft.parent);
    let mass = if tracer then Ok 0. else draft_mass draft in
    let radius = if tracer || draft.sizing <> Manual then Ok (Scenario.Radius 0.) else draft_size draft in
    let magnetism = draft_magnetism draft in
    render_field_validation "planet-mass" "planet-mass-error" mass;
    render_field_validation "planet-radius" "planet-radius-error" radius;
    render_field_validation "spin-hours" "spin-error" spin;
    render_field_validation "field-strength" "field-strength-error" magnetism;
    let size_valid = Result.is_ok mass && Result.is_ok radius in
    render_orbit ~show_error:size_valid model;
    let error = if size_valid && Result.is_ok spin && Result.is_ok magnetism then model.error else None in
    hide "form-error" (Option.is_none error);
    set "form-error" (Option.value error ~default:""))

let followed_body model (sample : sample) =
  Option.bind model.followed (fun id -> Array.find_opt (fun body -> body.id = id) sample.bodies)

let last_rotation_choices = ref None

let render_rotation model sample =
  let initial = model.initial.bodies in
  hide "rotate-frame" (Option.is_none (Camera.default_pair initial));
  attribute (get "rotate-frame") "aria-pressed" (string_of_bool (Option.is_some model.rotation));
  hide "rotation-controls" (Option.is_none model.rotation);
  let caption =
    match model.rotation with
    | None ->
      (match followed_body model sample with None -> "Simulation frame" | Some body -> "Following " ^ body.name)
    | Some pair ->
      let unchanged =
        match !last_rotation_choices with
        | Some (old_bodies, old_pair) -> old_bodies == initial && old_pair = pair
        | None -> false
      in
      if not unchanged then (
        last_rotation_choices := Some (initial, pair);
        let fill id selected excluded =
          let menu = select id in
          text menu "";
          Array.iter (fun (body : body) ->
            if not (is_tracer body) then (
              let option = Dom_html.createOption document in
              option##.value := string (string_of_int body.id);
              option##.disabled := Js.bool (body.id = excluded);
              text option body.name;
              add menu option)) initial;
          set_select id (string_of_int selected)
        in
        fill "rotation-primary" pair.primary pair.secondary;
        fill "rotation-secondary" pair.secondary pair.primary);
      let available = Option.is_some (Camera.frame_at pair (Session.body_position sample)) in
      hide "rotation-unavailable" available;
      if available then (
        let name id = (Option.get (Array.find_opt (fun body -> body.id = id) initial)).name in
        "Rotating with " ^ name pair.primary ^ " and " ^ name pair.secondary)
      else "Simulation frame"
  in
  set "reference-frame" caption;
  attribute (get "reference-frame") "title" caption

let disable_playback_control id unavailable ~fallback =
  let control = get id in
  if unavailable && Js.Opt.case document##.activeElement (fun () -> false) (fun active -> active == control)
  then (get fallback)##focus;
  flag_node control "disabled" unavailable

let render_timeline model (sample : sample) setup =
  let planned = model.timeline.intervals in
  let index, last, playing, calculating, restoring =
    match model.mode with
    | Setup -> 0, planned, false, false, false
    | Replay replay -> replay.index, Session.last replay, replay.playing, not (Replay.complete replay.track), Option.is_some replay.requested
  in
  hide "run-progress" (not calculating);
  set "replay-announcement"
    (if setup then "" else if restoring then "Restoring shared frame" else if calculating then "Calculating orbits" else "Replay ready");
  if calculating then set "run-progress"
    (Printf.sprintf "%s · %d%% ready" (if restoring then "Restoring shared frame" else "Calculating orbits") (100 * last / planned));
  disable "share-setup" restoring;
  let error = if setup && not model.form_open then model.error else None in
  hide "run-error" (Option.is_none error);
  Option.iter (set "run-error") error;
  set "sim-time" (time model sample.time);
  set "plot-status" (if setup then "Setup" else if playing then "Playing" else "Paused");
  attribute (get "plot-status") "class" (if playing then "status playing" else "status");
  set "play" (if setup then "Start simulation" else if playing then "Pause" else "Play");
  disable "play" (setup && Array.length sample.bodies < 2);
  let seek_unavailable = setup || last = 0 in
  disable "simulation-seek-time" seek_unavailable;
  disable "simulation-seek-go" seek_unavailable;
  set "simulation-seek-label" ("Go to time (" ^ snd (time_unit model) ^ ")");
  if seek_unavailable then set "simulation-seek-note" "Start the simulation to seek a saved frame."
  else if index = 0 && Js.to_string (input "simulation-seek-time")##.value = "" then
    set "simulation-seek-note" "Enter elapsed time to jump to the nearest saved frame.";
  let playhead = get "playhead" in
  attribute playhead "max" (string_of_int planned);
  attribute playhead "aria-valuetext" (time model sample.time);
  let percent value = 100. *. float_of_int value /. float_of_int planned in
  attribute playhead "style" (Printf.sprintf "--progress:%.3f%%;--ready:%.3f%%" (percent index) (percent last));
  set_input "playhead" (string_of_int index);
  disable_playback_control "playhead" seek_unavailable ~fallback:"play";
  disable_playback_control "restart" (setup || (index = 0 && not playing)) ~fallback:"play";
  disable_playback_control "step" (setup || index = last)
    ~fallback:(if seek_unavailable then "play" else "playhead");
  set_select "speed" (string_of_int model.speed);
  attribute (get "trails") "aria-pressed" (string_of_bool model.trails);
  let followed = followed_body model sample in
  let follow = get "follow" in
  attribute follow "aria-pressed" (string_of_bool (Option.is_some followed));
  attribute follow "title"
    (if Option.is_some followed then "Return to the center of mass view" else "Center the view on the selected body");
  render_rotation model sample;
  disable "zoom-out" (model.zoom <= 0.15);
  disable "zoom-in" (model.zoom >= 32.)

let probe_left = ref false
let pinned_field_distance = ref None

let probe_distance_label ratio =
  numeric ratio ^ (if ratio = 1. then " radius" else " radii")

let probe_coordinates () =
  let read_slider id default =
    Option.value (float_of_string_opt (Js.to_string (input id)##.value)) ~default
  in
  read_slider "field-probe-distance" 2., read_slider "field-probe-latitude" 0.

let magnetic_probe_view () : Shared_setup.magnetic_probe =
  let distance_radii, latitude = probe_coordinates () in
  { distance_radii; latitude_degrees = int_of_float latitude; left = !probe_left
  ; pinned_distance_radii = !pinned_field_distance
  ; latitude_profile_open = details_open "field-latitude-profile"
  }

let restore_magnetic_probe (view : Shared_setup.magnetic_probe) =
  (input "field-probe-distance")##.valueAsNumber := Js.number_of_float view.distance_radii;
  (input "field-probe-latitude")##.valueAsNumber := Js.number_of_float (float_of_int view.latitude_degrees);
  probe_left := view.left;
  pinned_field_distance := view.pinned_distance_radii;
  flag "field-latitude-profile" "open" view.latitude_profile_open

let inspected_body model (sample : sample) =
  Array.find_opt (fun body -> body.id = model.selected) sample.bodies

let export_field_profile ~link_id export model =
  let sample = current model in
  Option.iter (fun body ->
    let frame = match model.mode with Setup -> 0 | Replay replay -> replay.index in
    let probe_radius_ratio, latitude_degrees = probe_coordinates () in
    export ~system:model.system ~preset:model.preset ~frame ~time:sample.time
      ~probe_radius_ratio ~latitude_degrees body
    |> Option.iter (fun (csv : System_csv.t) ->
      download_csv ~link_id ~filename:csv.filename csv.contents))
    (inspected_body model sample)

let render_field_profile ~radius_ratio ~latitude_degrees field =
  let at radius_ratio = Magnetism.strength_at ~radius_ratio ~latitude_degrees field in
  match at 1., at 2., at 4. with
  | Some surface, Some middle, Some outer when outer > 0. ->
    hide "field-profile-plot" false;
    Interior_plot.draw_profile ~radius_ratio ~surface ~middle ~outer;
    set "field-profile-range"
      (Printf.sprintf "%s µT at the surface · %s µT at 4 radii" (numeric surface) (numeric outer))
  | _ ->
    hide "field-profile-plot" true;
    set "field-profile-range" "The strength range is out of bounds at this latitude."

let render_latitude_profile ~radius_ratio ~latitude_degrees field (sample : Magnetism.sample option) =
  Interior_plot.draw_inclination_profile ~latitude_degrees
    ~inclination:(Option.map (fun sample -> sample.Magnetism.inclination_degrees) sample);
  let magnitude = Option.map (fun sample -> sample.Magnetism.magnitude) sample in
  let current = Interior_plot.latitude_sweep ~radius_ratio ~magnitude field in
  let pinned = !pinned_field_distance in
  let pinned_magnitude = Option.bind pinned (fun radius_ratio ->
    Magnetism.strength_at ~radius_ratio ~latitude_degrees field)
  in
  let reference = Option.bind pinned (fun radius_ratio ->
    Interior_plot.latitude_sweep ~radius_ratio ~magnitude:pinned_magnitude field)
  in
  let no_sweep = Option.is_none current && Option.is_none reference in
  hide "field-latitude-plot" no_sweep;
  if not no_sweep then Interior_plot.draw_latitude_profile ~field ~latitude_degrees ~current ~reference;
  set "field-latitude-range"
    (match current with
     | Some sweep -> Printf.sprintf "At %s · Equator %s µT · Poles %s µT"
         (probe_distance_label radius_ratio) (numeric sweep.equator) (numeric sweep.pole)
     | None -> "The strength range at this distance cannot be plotted.");
  hide "field-latitude-reference" (Option.is_none pinned);
  hide "field-latitude-ratio" (Option.is_none pinned);
  hide "field-latitude-clear-pin" (Option.is_none pinned);
  hide "field-latitude-comparison-export" (Option.is_none pinned);
  Option.iter (fun radius_ratio ->
    let strength = match pinned_magnitude with
      | Some value ->
        let range_note = if Option.is_none reference then " · Strength range unavailable" else "" in
        numeric value ^ " µT at the probe latitude" ^ range_note
      | None -> "Strength range unavailable"
    in
    set "field-latitude-reference" (Printf.sprintf "Pinned at %s · %s" (probe_distance_label radius_ratio) strength);
    let ratio = Magnetism.strength_ratio ~current:magnitude ~pinned:pinned_magnitude in
    set "field-latitude-strength-ratio" (Option.fold ~none:"Unavailable" ~some:(fun ratio -> numeric ratio ^ "×") ratio))
    pinned

let render_interior model body recipe =
  let settings = Body_properties.magnetism model.system body.id in
  let layers = Option.bind recipe Materials.layers in
  let strength = Magnetism.surface_strength settings.field in
  let probe = Option.map (fun _ -> probe_coordinates ()) strength in
  let field_sample = Option.bind probe (fun (radius_ratio, latitude_degrees) ->
    Magnetism.sample_at ~radius_ratio ~latitude_degrees settings.field) in
  let layered = Option.is_some layers and dipole = Option.is_some probe in
  hide "field-stat" (is_tracer body);
  set "selected-field"
    (match strength with None -> "Unspecified" | Some value -> numeric value ^ " µT · illustrative");
  hide "interior-panel" (not (layered || dipole));
  flag "interior-canvas" "data-probe" dipole;
  hide "field-profile" (not dipole);
  hide "field-latitude-profile" (not dipole);
  if layered || dipole then (
    hide "mantle-key" (not layered);
    hide "core-key" (not layered);
    hide "dipole-key" (not dipole);
    hide "field-probe-key" (not dipole);
    hide "field-direction-key" (Option.is_none field_sample);
    hide "layer-stats" (not layered);
    hide "dynamo-status" (not layered);
    hide "dipole-stats" (not dipole);
    Interior_plot.draw ~layers ~probe ~left:!probe_left
      ~direction:(Option.map (fun sample -> sample.Magnetism.direction) field_sample);
    Option.iter
      (fun (layers : Materials.layers) ->
        let layer ingredient share = (Materials.describe ingredient).name ^ " · " ^ percent share ^ " by mass" in
        set "selected-core" (layer layers.core layers.core_share);
        set "selected-mantle" (layer layers.mantle (10_000 - layers.core_share));
        set "selected-core-radius" (core_radius layers);
        set "dynamo-status" (dynamo_status ~rotating:(body.spin <> 0.) settings.core))
      layers;
    Option.iter (fun (radius_ratio, latitude_degrees) ->
      let ratio = probe_distance_label radius_ratio in
      let latitude, announcement =
        if latitude_degrees = 0. then "0°", "At the magnetic equator"
        else
          let degrees = numeric (abs_float latitude_degrees) in
          if latitude_degrees < 0. then degrees ^ "° S", degrees ^ " degrees south"
          else degrees ^ "° N", degrees ^ " degrees north"
      in
      set "field-probe-ratio" ratio;
      attribute (input "field-probe-distance") "aria-valuetext" (ratio ^ " from center");
      set "field-probe-angle" latitude;
      attribute (input "field-probe-latitude") "aria-valuetext" announcement;
      set "field-probe-length" (length (body.radius *. radius_ratio));
      let reading, inclination =
        match field_sample with
        | None -> "Out of range", "Unavailable"
        | Some sample ->
          let inward = sample.inclination_degrees in
          let slope = if inward > 0. then "inward" else if inward < 0. then "outward" else "horizontal" in
          numeric sample.magnitude ^ " µT", Printf.sprintf "%.1f° %s" (abs_float inward) slope
      in
      set "field-probe-strength" reading;
      set "field-probe-inclination" inclination;
      (if details_open "field-profile" then
        render_field_profile ~radius_ratio ~latitude_degrees settings.field);
      if details_open "field-latitude-profile" then
        render_latitude_profile ~radius_ratio ~latitude_degrees settings.field field_sample)
      probe)

type body_type = Body_kind of Scenario.kind | Massless_probe | Impact_remnant

let remnant_inventory model id =
  match model.mode with Setup -> None | Replay replay -> Replay.remnant_inventory replay.track id

let body_type system ~experiment ~remnant body =
  if remnant then Impact_remnant
  else if is_tracer body then (if experiment = Sandbox then Body_kind Scenario.Tracer else Massless_probe)
  else Body_kind (Scenario.kind system body.id)

let body_type_label = function
  | Body_kind kind -> Scenario.kind_label kind
  | Massless_probe -> "Massless probe"
  | Impact_remnant -> "Impact remnant"

let body_type_key = function
  | Body_kind Scenario.Star -> "star"
  | Body_kind Scenario.Planet -> "planet"
  | Body_kind Scenario.Moon -> "moon"
  | Body_kind Scenario.Asteroid -> "asteroid"
  | Body_kind Scenario.Tracer -> "tracer"
  | Massless_probe -> "probe"
  | Impact_remnant -> "remnant"

let body_type_at model ~experiment body =
  let remnant = not (is_tracer body) && Option.is_some (remnant_inventory model body.id) in
  body_type model.system ~experiment ~remnant body

let last_elemental_composition = ref None

let render_elemental_composition (body : body) recipe reference remnant =
  if details_open "elemental-composition" then (
    let mass = if Option.is_some remnant then body.mass else 1. in
    let key = Some (mass, recipe, reference, remnant) in
    if !last_elemental_composition <> key then (
      let inventory, basis, source = match remnant, reference with
        | Some inventory, _ -> inventory, "Impact inventory · shares of total mass", None
        | None, Some Materials.Earth_bulk ->
          Materials.reference_inventory ~mass Earth_bulk, "Bulk Earth estimate · shares of total mass",
          Some ("McDonough (2003), Table 3", "https://www.mso.anu.edu.au/PSI/PSI_Meetings/Entries/2007/6/27_The_bulk_composition_of_the_Earth_%282%29_files/Treatise%20on%20Geochemistry%202003%20McDonough.pdf")
        | None, Some Solar_photosphere ->
          Materials.reference_inventory ~mass Solar_photosphere, "Solar photosphere · shares of surface-layer mass",
          Some ("Asplund, Amarsi & Grevesse (2021)", "https://arxiv.org/abs/2105.01661")
        | None, Some Moon_silicate ->
          Materials.reference_inventory ~mass Moon_silicate, "Lunar silicate estimate · shares of crust and mantle mass",
          Some ("O’Neill model in Charlier et al. (2018), Table 1", "https://orbi.uliege.be/bitstream/2268/240256/1/Charlier%20et%20al%202018%20LMO.pdf#page=3")
        | None, None ->
          Materials.inventory ~mass recipe,
          (if Option.is_some recipe then "Recipe · shares of total mass" else "Composition unavailable · shares of total mass"),
          None in
      set "elemental-basis" basis;
      attribute (get "elemental-shares") "aria-label" basis;
      hide "elemental-source" (Option.is_none source);
      Option.iter (fun (label, url) ->
        attribute (get "elemental-source") "href" url;
        set "elemental-source" label) source;
      render_elemental_shares ~bar:"elemental-bar" ~shares:"elemental-shares" ~mass inventory;
      last_elemental_composition := key))

let render_solar_distance model (sample : sample) selected =
  let bodies = model.initial.bodies in
  let estimate =
    match Session.sun model.preset bodies, selected with
    | Some original_sun, Some current ->
      (match Session.sun model.preset sample.bodies, Array.find_opt (fun body -> body.id = current.id) bodies with
       | Some sun, Some initial ->
         (match Orbit_estimate.estimate ~reference:original_sun initial with
          | Some { periapsis = Some near; apoapsis = Some far; eccentricity = Some eccentricity; _ }
            when eccentricity >= 0.001 && far > near ->
            Some (near, far, eccentricity, distance current.position sun.position)
          | _ -> None)
       | _ -> None)
    | _ -> None
  in
  hide "solar-distance" (Option.is_none estimate);
  Option.iter (fun (near, far, eccentricity, current) ->
    let reading radius =
      Printf.sprintf "%.4f AU · %.1f million km" radius (Materials.kilometers radius /. 1e6) in
    set "solar-perihelion" (reading near);
    set "solar-aphelion" (reading far);
    set "solar-current-distance" (reading current);
    set "solar-eccentricity" (Printf.sprintf "%.4f" eccentricity);
    let fraction = max 0. (min 1. ((current -. near) /. (far -. near))) in
    attribute (get "solar-distance-bar") "style" (Printf.sprintf "--distance:%.2f%%" (100. *. fraction)))
    estimate

let render_inspector model (sample : sample) ~experiment setup =
  let energy_change = energy_drift model in
  let drift =
    match energy_change with
    | None -> "—"
    | Some 0. -> "0%"
    | Some value -> if abs_float value < 0.00001 then "< 0.00001%" else Printf.sprintf "%+.5g%%" value
  in
  set "inspector-time" (time model sample.time);
  set "energy-drift" drift;
  attribute (get "energy-drift") "class"
    (if Option.fold ~none:false ~some:(fun change -> abs_float change >= 0.5) energy_change
     then "large-drift" else "");
  let body = inspected_body model sample in
  render_solar_distance model sample body;
  hide "elemental-composition" (Option.fold ~none:true ~some:is_tracer body);
  hide "recipe-actions" (not setup || Option.fold ~none:true ~some:is_tracer body);
  hide "reuse-recipe" (Option.is_none (Session.reusable_recipe model));
  Option.iter
    (fun body ->
      let tracer = is_tracer body in
      let remnant = remnant_inventory model body.id in
      attribute (get "selected-swatch") "style" ("--swatch:" ^ Plot.body_color ~experiment body);
      set "selected-name" body.name;
      set "selected-kind" (body_type_label (body_type model.system ~experiment ~remnant:(Option.is_some remnant) body));
      set "selected-speed" (numeric (norm body.velocity) ^ " AU/yr");
      let distance_label, separation =
        match followed_body model sample with
        | Some target when body.id <> target.id ->
          "Distance to " ^ target.name, distance body.position target.position
        | _ when (model.preset = Scenario.Solar || model.preset = Scenario.Moon_demo)
                 && Array.length sample.bodies = 2 && Array.for_all (fun body -> not (is_tracer body)) sample.bodies ->
          let other = sample.bodies.(if sample.bodies.(0).id = body.id then 1 else 0) in
          "Distance to " ^ other.name, distance body.position other.position
        | _ ->
          (match Session.sun model.preset sample.bodies with
           | Some sun when body.id <> sun.id -> "Distance to Sun", distance body.position sun.position
           | _ -> "Distance from origin", norm body.position)
      in
      set "selected-distance-label" distance_label;
      set "selected-distance" (length separation);
      let planetary_model = model.preset = Scenario.Solar_system && body.id >= 1 && body.id <= 8 in
      set "selected-mass-label" (if planetary_model then "Model mass" else "Mass");
      set "selected-mass" (numeric body.mass ^ " M☉");
      set "selected-radius-label" (if planetary_model then "Planet radius" else "Body radius");
      set "selected-radius" (length body.radius);
      hide "radius-stat" tracer;
      hide "density-stat" tracer;
      hide "spin-stat" tracer;
      hide "orientation-stat" tracer;
      if not tracer then (
        let degrees = orientation_degrees (orientation_at ~time:sample.time body) in
        let rounded = mod_float (Float.round (degrees *. 10.) /. 10.) 360. in
        set "selected-orientation" (Printf.sprintf "%.1f°" rounded));
      let rotation =
        match Body_properties.rotation body with
        | No_spin -> "No spin"
        | Spinning (hours, direction) ->
          numeric hours ^ " hr · " ^ (match direction with Clockwise -> "CW" | Counterclockwise -> "CCW")
      in
      set "selected-spin" rotation;
      let recipe = List.assoc_opt body.id model.system.recipes in
      let reference = List.assoc_opt body.id model.system.elemental_references in
      if not tracer then render_elemental_composition body recipe reference remnant;
      render_interior model body recipe;
      hide "selected-recipe" (Option.is_none recipe && Option.is_none remnant);
      (match remnant, recipe with
        | Some inventory, _ ->
          let fraction mass = Printf.sprintf "%.2f%%" (100. *. mass /. body.mass) in
          let ingredients =
            List.map (fun (element, mass) -> (Materials.describe element).symbol ^ " " ^ fraction mass) inventory.known
          in
          let referenced = List.fold_left (fun total (_, mass) -> total +. mass) inventory.other inventory.elemental in
          let ingredients =
            if referenced > 0. then ingredients @ [ "Reference composition " ^ fraction referenced ] else ingredients in
          let ingredients = if inventory.unknown > 0. then ingredients @ [ "Unknown " ^ fraction inventory.unknown ] else ingredients in
          set "selected-ingredients" (String.concat " · " ingredients)
        | None, None -> ()
        | None, Some recipe ->
          let ingredients =
            Materials.ingredients recipe
            |> List.map (fun (element, parts) -> (Materials.describe element).symbol ^ " " ^ percent parts)
            |> String.concat " · "
          in
          set "selected-ingredients" ingredients);
      let label, value =
        match Body_properties.density model.system body with
        | Some (value, Composition) -> "Estimated density", value
        | Some (value, Mass_radius) -> (if planetary_model then "Model density" else "Mean density"), value
        | None -> "Mean density", 0.
      in
      set "selected-density-label" label;
      set "selected-density" (density value);
      set "selected-position" (Printf.sprintf "x % .6f AU    y % .6f AU" body.position.x body.position.y);
      set "remove-body" ("Remove " ^ body.name))
    body;
  hide "remove-body" (not setup || not (Scenario.can_remove model.system ~id:model.selected));
  let overlap_text =
    Option.map (fun ((first : body), (second : body)) -> first.name ^ " and " ^ second.name ^ " overlap in this frame.")
      (overlap sample.bodies)
  in
  hide "overlap" (Option.is_none overlap_text);
  set "overlap" (Option.value overlap_text ~default:"")

type body_row =
  { body_id : int
  ; search_name : Js.js_string Js.t
  ; type_key : string
  ; tracer : bool
  ; elements : (Dom_html.liElement Js.t * Dom_html.buttonElement Js.t) Lazy.t
  }

let searchable_name value = (value##normalize)##toLowerCase
let last_selected = ref None

let make_body_entry dispatch ~experiment ~tracer body =
  let item = Dom_html.createLi document in
  let button = Dom_html.createButton document in
  let dot = Dom_html.createSpan document in
  let name = Dom_html.createSpan document in
  let mass = Dom_html.createSpan document in
  attribute button "class" "body-entry";
  attribute button "type" "button";
  attribute button "aria-pressed" (string_of_bool (!last_selected = Some body.id));
  attribute dot "class" "swatch";
  attribute dot "style" ("--swatch:" ^ Plot.body_color ~experiment body);
  attribute name "class" "body-name";
  attribute mass "class" "body-mass";
  text name body.name;
  text mass (if tracer then "" else numeric body.mass ^ " M☉");
  on button Dom_html.Event.click (fun _ -> dispatch (Select body.id));
  add button dot;
  add button name;
  add button mass;
  add item button;
  item, button

let build_body_list dispatch model ~experiment bodies =
  let list = get "body-list" in
  let tracer_list = get "tracer-list" in
  let menu = select "orbit-parent" in
  text list "";
  text tracer_list "";
  text menu "";
  Array.to_list
    (Array.map
       (fun body ->
         let tracer = is_tracer body in
         let type_key = body_type_key (body_type_at model ~experiment body) in
         let elements = lazy (make_body_entry dispatch ~experiment ~tracer body) in
         if not tracer then (
           let option = Dom_html.createOption document in
           option##.value := string (string_of_int body.id);
           text option body.name;
           add list (fst (Lazy.force elements));
           add menu option);
         { body_id = body.id; search_name = searchable_name (string body.name); type_key; tracer; elements })
       bodies)

let handler = ref (fun (_ : Session.action) -> ())
let last_bodies = ref [||]
let last_body_topology = ref (None, 0)
let last_experiment = ref Sandbox
let body_rows = ref []
let tracer_open_before_filter = ref None
let last_impacts = ref (None, 0)

let body_filter () =
  let value = (input "body-search")##.value in
  let query = searchable_name (value##trim) in
  let type_key = get_select "body-type-filter" in
  let by_name = query##.length > 0 and by_type = type_key <> "all" in
  let matches ~name ~kind =
    (not by_type || kind = type_key) && (not by_name || name##indexOf query >= 0) in
  matches, by_name || by_type, value##.length > 0 || by_type

let render_body_filters ?(reveal_matches = true) () =
  let matches_body, filtering, can_clear = body_filter () in
  let details = get "tracer-details" in
  let is_open () = Js.to_bool (details##hasAttribute (string "open")) in
  if filtering then (
    if Option.is_none !tracer_open_before_filter then
      tracer_open_before_filter := Some (is_open ()))
  else (
    Option.iter (flag_node details "open") !tracer_open_before_filter;
    tracer_open_before_filter := None);
  let reveal = filtering && reveal_matches in
  let expanded = reveal || is_open () in
  let tracer_list = get "tracer-list" and next_tracer = ref Js.null in
  let count, tracers = List.fold_right (fun row (count, tracers) ->
    let matches = matches_body ~name:row.search_name ~kind:row.type_key in
    let mounted = Lazy.is_val row.elements in
    if mounted || (row.tracer && matches && expanded) then (
      let item, _ = Lazy.force row.elements in
      if row.tracer then (
        if not mounted then Dom.insertBefore tracer_list item !next_tracer;
        next_tracer := Js.some item);
      flag_node item "hidden" (not matches));
    if matches then count + 1, tracers + Bool.to_int row.tracer else count, tracers)
    !body_rows (0, 0) in
  if reveal then flag_node details "open" (tracers > 0);
  flag_node details "hidden" (tracers = 0);
  set "tracer-summary" (Printf.sprintf "%s (%d)" (if !last_experiment = Sandbox then "Asteroid tracers" else "Probes") tracers);
  hide "clear-body-search" (not can_clear);
  disable "bodies-export" (count = 0);
  let status =
    if not filtering then ""
    else if count = 0 then "No bodies match."
    else Printf.sprintf "%d %s" count (if count = 1 then "match" else "matches") in
  set "body-search-status" status

let export_bodies model =
  let matches, _, _ = body_filter () in
  let sample = current model and experiment = Session.experiment model in
  let rows = Array.fold_right (fun body rows ->
    let remnant_inventory = if is_tracer body then None else remnant_inventory model body.id in
    let remnant = Option.is_some remnant_inventory in
    let kind = body_type_key (body_type model.system ~experiment ~remnant body) in
    if matches ~name:(searchable_name (string body.name)) ~kind
    then { System_csv.kind; body; remnant_inventory } :: rows
    else rows)
    sample.bodies [] in
  if rows <> [] then (
    let frame = match model.mode with Setup -> 0 | Replay replay -> replay.index in
    let csv = System_csv.snapshot ~system:model.system ~preset:model.preset ~frame ~time:sample.time rows in
    download_csv ~link_id:"bodies-download" ~filename:csv.filename csv.contents)

let same_track first second =
  match first, second with None, None -> true | Some a, Some b -> a == b | _ -> false

let maneuver_body_name model track id =
  match Array.find_opt (fun body -> body.id = id) model.initial.bodies with
  | Some body -> body.name
  | None ->
    let remnant = Option.bind track (fun track ->
      Replay.events track |> List.find_map (fun event ->
        match Replay.remnant event with Some body when body.id = id -> Some body | _ -> None))
    in
    Option.fold ~none:(Printf.sprintf "Body %d" id) ~some:(fun (body : Physics.body) -> body.name) remnant

let maneuver_rows = ref (None, [], [])
let maneuver_ready = ref (-2)

let build_maneuvers model track =
  let rows = get "scheduled-maneuver-list" and markers = get "maneuver-markers" in
  text rows "";
  text markers "";
  let count = List.length model.maneuvers in
  hide "scheduled-maneuver" (count = 0);
  set "scheduled-maneuver-heading" (if count = 1 then "Scheduled maneuver" else "Scheduled maneuvers");
  let can_extend =
    match List.rev model.maneuvers with
    | (plan : Physics.maneuver) :: _ -> plan.frame < model.timeline.intervals
    | [] -> false
  in
  hide "scheduled-maneuver-help" (Option.is_none track || not can_extend);
  let make_row index (plan : Physics.maneuver) =
    let identify node id = if index = 0 then attribute node "id" id in
    let button id kind label action =
      let node = Dom_html.createButton document in
      identify node id;
      attribute node "type" "button";
      attribute node "class" kind;
      text node label;
      on node Dom_html.Event.click (fun _ -> !handler action);
      node
    in
    let item = Dom_html.createLi document in
    attribute item "data-frame" (string_of_int plan.frame);
    attribute item "class" "scheduled-maneuver-row";
    let detail = Dom_html.createP document and status = Dom_html.createP document in
    identify detail "scheduled-maneuver-detail";
    identify status "scheduled-maneuver-status";
    attribute detail "class" "field-note";
    attribute status "class" "field-note";
    attribute status "role" "status";
    add item detail;
    add item status;
    let actions = Dom_html.createDiv document in
    attribute actions "class" "maneuver-actions";
    let jump offset = Jump (plan.frame + offset, plan.body_id) in
    let before = button "scheduled-maneuver-before" "button small" "Previous frame" (jump (-1)) in
    let after = button "scheduled-maneuver-jump" "button small" "Maneuver frame" (jump 0) in
    let remove = if index = count - 1 then "Remove maneuver" else "Remove this and later" in
    if Option.is_none track then (
      attribute before "hidden" "";
      attribute after "hidden" "");
    add actions before;
    add actions after;
    add actions (button "scheduled-maneuver-remove" "button small" remove (Remove_maneuvers_from plan.frame));
    add item actions;
    add rows item;
    let marker = button "maneuver-marker" "maneuver-mark" "" (jump 0) in
    let progress = float_of_int plan.frame /. float_of_int model.timeline.intervals in
    let label = time model (model.timeline.duration *. progress) in
    attribute marker "style" (Printf.sprintf "left:%.3f%%" (100. *. progress));
    add markers marker;
    fun previous ready ->
      before##.disabled := Js.bool (ready < plan.frame - 1);
      after##.disabled := Js.bool (ready < plan.frame);
      marker##.disabled := Js.bool (ready < plan.frame);
      if previous = -2 || (previous < plan.frame && plan.frame <= ready) then (
        let name = maneuver_body_name model track plan.body_id in
        let summary = Printf.sprintf "%s · %s · frame %d · %s km/s Δv" name label plan.frame
            (numeric (Maneuver.speed_km_s plan.delta)) in
        text detail summary;
        attribute marker "aria-label" ("Jump to scheduled maneuver for " ^ name ^ " at " ^ label);
        attribute marker "title" summary;
        text status
          (match track, Option.bind track (fun track -> Replay.maneuver_event track ~frame:plan.frame) with
           | None, _ -> "Applies on the next run. Editing the starting setup clears the sequence."
           | Some _, None -> "Calculating the maneuver frame…"
           | _, Some { outcome = Physics.Applied _; _ } -> "Velocity change applied."
           | _, Some { outcome = Body_missing; _ } -> "Skipped. The body is unavailable at this frame."
           | _, Some { outcome = Velocity_out_of_range; _ } -> "Skipped. The resulting velocity is out of range."))
  in
  List.mapi make_row model.maneuvers

let render_maneuvers model =
  let track = match model.mode with Setup -> None | Replay replay -> Some replay.track in
  let previous, plans, updates = !maneuver_rows in
  let updates =
    if same_track track previous && plans == model.maneuvers then updates
    else (
      let updates = build_maneuvers model track in
      maneuver_rows := (track, model.maneuvers, updates);
      maneuver_ready := -2;
      updates)
  in
  let ready = Option.fold ~none:(-1) ~some:Replay.available track in
  if ready <> !maneuver_ready then (
    List.iter (fun update -> update !maneuver_ready ready) updates;
    maneuver_ready := ready)

let render_impacts model =
  let track = match model.mode with Setup -> None | Replay value -> Some value.track in
  let old, count = !last_impacts in
  let same_track = same_track track old in
  let next_count = Option.fold ~none:0 ~some:Replay.event_count track in
  if not same_track || count <> next_count then (
    last_impacts := track, next_count;
    let list = get "impact-list" and markers = get "impact-markers" in
    hide "impact-section" (next_count = 0);
    if not same_track then (text list ""; text markers "");
    let added = if same_track then next_count - count else next_count in
    let events = Option.fold ~none:[] ~some:(fun track -> Replay.recent_events track added) track in
    let button kind label description action =
      let node = Dom_html.createButton document in
      attribute node "type" "button";
      attribute node "class" kind;
      attribute node "aria-label" description;
      text node label;
      on node Dom_html.Event.click (fun _ -> !handler action);
      node
    in
    List.iter
      (fun (event : Replay.event) ->
        let before = Jump (event.frame - 1, event.first.id) in
        let after_id = Option.fold ~none:event.first.id ~some:(fun body -> body.id) (Replay.remnant event) in
        let after = Jump (event.frame, after_id) in
        let timestamp = time model event.impact.time in
        let names = event.first.name ^ " + " ^ event.second.name in
        let outcome, marker_class, message =
          match event.impact.outcome with
          | Merger _ ->
            "Merger", "impact-mark", "Kinetic energy lost " ^ numeric event.impact.kinetic_loss ^ " M☉·AU²/yr²"
          | Elastic_rebound { normal_speed } ->
            "Elastic rebound", "impact-mark rebound",
            "Normal speed " ^ numeric normal_speed ^ " AU/yr before and after"
          | Breakup { debris; remnant } ->
            let percent = 100. *. debris.mass /. (debris.mass +. remnant.mass) in
            "Fragmentation", "impact-mark fragment", Printf.sprintf "%.1f%% of mass in debris" percent
        in
        let marker = button marker_class "" ("Jump after " ^ names ^ " impact at " ^ timestamp ^ " · " ^ outcome) after in
        attribute marker "title" (names ^ " · " ^ outcome ^ " · " ^ timestamp);
        attribute marker "style"
          (Printf.sprintf "left:%.3f%%" (100. *. event.impact.time /. model.timeline.duration));
        add markers marker;
        let row = Dom_html.createLi document in
        let description = Dom_html.createDiv document in
        let title = document##createElement (string "strong") in
        let detail = Dom_html.createDiv document in
        let actions = Dom_html.createDiv document in
        attribute row "class" "impact-entry";
        attribute detail "class" "impact-meta";
        attribute actions "class" "impact-actions";
        text title names;
        text detail (timestamp ^ " · " ^ outcome ^ " · " ^ message);
        add description title;
        add description detail;
        add actions (button "button small impact-before" "Before" ("Frame before " ^ names ^ " impact") before);
        add actions (button "button small impact-after" "After" ("Frame after " ^ names ^ " impact") after);
        add row description;
        add row actions;
        add list row)
      events)

let render_comparison model =
  let composed_bodies =
    Array.to_list model.initial.bodies
    |> List.filter (fun body -> List.mem_assoc body.id model.system.recipes)
  in
  match composed_bodies with
  | first :: second :: _ when model.preset = Scenario.Composition_demo && first.mass = second.mass ->
    hide "radius-comparison" false;
    set "comparison-mass" (numeric first.mass ^ " M☉ each");
    let container = get "comparison-bodies" in
    text container "";
    let max_radius = max first.radius second.radius in
    let draw (body : Physics.body) =
      let row = Dom_html.createDiv document in
      let disc = Dom_html.createSpan document in
      let name = Dom_html.createSpan document in
      let radius = Dom_html.createSpan document in
      attribute row "class" "comparison-body";
      attribute disc "class" "comparison-disc";
      attribute disc "aria-hidden" "true";
      attribute disc "style"
        (Printf.sprintf "--diameter:%.2fpx;--swatch:%s"
           (54. *. body.radius /. max_radius) (Plot.color body.id));
      attribute name "class" "comparison-name";
      attribute radius "class" "comparison-radius";
      text name body.name;
      text radius (radius_km body.radius);
      add row disc;
      add row name;
      add row radius;
      add container row
    in
    List.iter draw [ first; second ]
  | _ -> hide "radius-comparison" true

let render_lagrange model sample active =
  hide "lagrange-panel" (not active);
  if active then (
    let position = Session.body_position sample in
    let frame = Lagrange.frame_at position in
    let show id probe equilibrium =
      let drift =
        Option.bind frame (fun frame -> Option.map (Lagrange.displacement frame ~equilibrium) (position probe))
      in
      set id (Option.fold ~none:"—" ~some:(Printf.sprintf "%.5f AU") drift)
    in
    show "lagrange-l1" Lagrange.l1_probe_id Lagrange.l1;
    show "lagrange-l4" Lagrange.l4_probe_id Lagrange.l4;
    disable "lagrange-end" (match model.mode with Setup -> true | Replay replay -> not (Replay.complete replay.track)))

let render model =
  let sample = current model in
  let setup = model.mode = Setup in
  let collision =
    match model.collision with Merge -> "merge" | Elastic -> "elastic" | Fragmentation -> "fragmentation"
  in
  if get_select "collision-rule" <> collision then set_select "collision-rule" collision;
  disable "collision-rule" (not setup);
  let bodies = sample.bodies in
  let count = Array.length bodies in
  let track, topology_frame =
    match model.mode with
    | Replay replay ->
      let frame = Replay.topology_frame replay.track replay.index in
      if frame = 0 then None, 0 else Some replay.track, frame
    | Setup -> None, 0
  in
  let experiment = Session.experiment model in
  let previous_selected = !last_selected in
  last_selected := Some model.selected;
  let previous_track, previous_frame = !last_body_topology in
  let rebuilt = model.initial.bodies != !last_bodies || topology_frame <> previous_frame
    || not (same_track track previous_track) || experiment <> !last_experiment in
  if rebuilt then (
    if model.initial.bodies != !last_bodies then
      flag "body-filters" "open" (count > 8 && model.preset <> Scenario.Solar_system);
    last_bodies := model.initial.bodies;
    last_body_topology := (track, topology_frame);
    last_experiment := experiment;
    body_rows := build_body_list !handler model ~experiment bodies;
    render_body_filters ();
    set "body-count" (Printf.sprintf "%d %s" count (if count = 1 then "body" else "bodies"));
    set_select "scenario" (Scenario.key model.preset);
    let solar_system = model.preset = Scenario.Solar_system in
    let sourced = solar_system && Scenario.solar_system_baseline model.system in
    hide "open-solar-system" (model.preset <> Scenario.Solar);
    hide "solar-epoch" (not sourced);
    if sourced then set "solar-epoch-date" Planetary_ephemeris.epoch;
    set "scenario-description"
      (match model.preset, experiment with
       | Scenario.Lagrange_demo, Sandbox -> "Custom system based on the Lagrange points preset."
       | Scenario.Flyby_demo, Sandbox -> "Custom system based on the Gravity assist preset."
       | Scenario.Solar_system, _ when not sourced -> "Custom system based on the Solar System preset."
       | _ -> Scenario.description model.preset);
    let scale, unit = time_unit model in
    for tick = 0 to 4 do
      let value = model.timeline.duration *. scale *. float_of_int tick /. 4. in
      set (Printf.sprintf "timeline-tick-%d" tick) (Printf.sprintf "%.4g %s" value unit)
    done;
    render_comparison model);
  let sun = Session.sun model.preset sample.bodies in
  hide "solar-map-key" (Option.is_none sun);
  let show_scales = model.preset = Scenario.Solar_system && Option.is_some sun in
  hide "solar-map-controls" (not show_scales);
  if show_scales then (
    let follows_sun = model.followed = Some Planetary_ephemeris.sun_id in
    attribute (get "solar-overview") "aria-pressed" (string_of_bool (follows_sun && model.zoom = 1.));
    attribute (get "solar-inner") "aria-pressed" (string_of_bool (follows_sun && model.zoom = Session.solar_inner_zoom)));
  if not rebuilt && previous_selected <> !last_selected then
    List.iter (fun row ->
      let selected = row.body_id = model.selected in
      if (selected || previous_selected = Some row.body_id) && Lazy.is_val row.elements then
        attribute (snd (Lazy.force row.elements)) "aria-pressed" (string_of_bool selected))
      !body_rows;
  render_form model setup;
  render_recipe_editor model;
  render_timeline model sample setup;
  render_inspector model sample ~experiment setup;
  render_lagrange model sample (experiment = Lagrange);
  render_maneuvers model;
  render_impacts model;
  Plot.draw model

let bind_material_inputs ?(prefix = "") change =
  let container = get (prefix ^ "recipe-inputs") in
  List.iter
    (fun element ->
      let material = Materials.describe element in
      let label = Dom_html.createLabel document in
      let field = Dom_html.createInput document in
      attribute label "class" "field";
      attribute label "title" (material.symbol ^ " · Solid reference density " ^ density material.density);
      text label material.name;
      attribute field "id" (prefix ^ recipe_input_id element);
      attribute field "type" "number";
      attribute field "inputmode" "decimal";
      attribute field "min" "0";
      attribute field "max" "100";
      attribute field "step" "any";
      on field Dom_html.Event.input
        (fun _ -> change (Percentage element, Js.to_string field##.value));
      add label field;
      add container label)
    Materials.catalog;

  List.iter
    (fun (id, field) ->
      let id = prefix ^ id in
      let menu = select id in
      List.iter
        (fun ingredient ->
          let option = Dom_html.createOption document in
          option##.value := string (Materials.key ingredient);
          text option (Materials.describe ingredient).name;
          add menu option)
        Materials.catalog;
      on menu Dom_html.Event.change (fun _ -> change (field, get_select id)))
    [ "core-material", Core; "mantle-material", Mantle ]

let bind_dynamo ?(prefix = "") ~change ~apply refresh =
  List.iter (fun (id, field) ->
    let target = input (prefix ^ "dynamo-" ^ id) in
    on target Dom_html.Event.input (fun _ -> change (field, Js.to_string target##.value)))
    [ "flux", Dynamo_flux; "ohmic", Dynamo_ohmic; "equatorial", Dynamo_equatorial ];
  on (get (prefix ^ "dynamo-estimate")) (Dom_html.Event.make "toggle") (fun _ ->
    if details_open (prefix ^ "dynamo-estimate") then refresh ());
  click (prefix ^ "dynamo-apply") (fun () ->
    apply ();
    (input (prefix ^ "field-strength"))##focus)

let bind ~model ~probe_changed dispatch =
  handler := dispatch;
  let refresh_probe () =
    let state = model () in
    Option.iter (fun body ->
      render_interior state body (List.assoc_opt body.id state.system.recipes))
      (inspected_body state (current state));
    probe_changed ()
  in
  let distance = input "field-probe-distance" and latitude = input "field-probe-latitude" in
  List.iter (fun slider -> on slider Dom_html.Event.input (fun _ -> refresh_probe ())) [ distance; latitude ];
  List.iter (fun id ->
    on (get id) (Dom_html.Event.make "toggle")
      (fun _ -> if details_open id then refresh_probe () else probe_changed ()))
    [ "field-profile"; "field-latitude-profile" ];
  click "field-latitude-pin" (fun () ->
    let radius_ratio, _ = probe_coordinates () in
    pinned_field_distance := Some radius_ratio;
    refresh_probe ());
  click "field-latitude-clear-pin" (fun () ->
    pinned_field_distance := None;
    refresh_probe ();
    (get "field-latitude-pin")##focus);
  click "field-profile-export" (fun () ->
    export_field_profile ~link_id:"field-profile-download" System_csv.field_profile (model ()));
  click "field-latitude-export" (fun () ->
    export_field_profile ~link_id:"field-latitude-download" System_csv.field_latitude_profile (model ()));
  click "field-latitude-comparison-export" (fun () ->
    Option.iter (fun pinned_radius_ratio ->
      export_field_profile ~link_id:"field-latitude-comparison-download"
        (System_csv.field_latitude_comparison ~pinned_radius_ratio) (model ()))
      !pinned_field_distance);
  let cutaway = Interior_plot.canvas () in
  let active_pointer = ref None in
  let has_probe () = Js.to_bool (cutaway##hasAttribute (string "data-probe")) in
  let move_probe event =
    if has_probe () then
      Interior_plot.probe_at cutaway
        ~client_x:(Js.float_of_number event##.clientX) ~client_y:(Js.float_of_number event##.clientY)
      |> Option.iter (fun (radius_ratio, latitude_degrees, left) ->
        distance##.valueAsNumber := Js.number_of_float radius_ratio;
        latitude##.valueAsNumber := Js.number_of_float latitude_degrees;
        probe_left := left;
        refresh_probe ())
  in
  let controls_probe event = !active_pointer = Some event##.pointerId in
  let finish_probe event = if controls_probe event then active_pointer := None in
  on cutaway Dom_html.Event.pointerdown (fun event ->
    if event##.button = 0 && Option.is_none !active_pointer && has_probe () then (
      cutaway##setPointerCapture event##.pointerId;
      active_pointer := Some event##.pointerId;
      move_probe event));
  on cutaway Dom_html.Event.pointermove (fun event -> if controls_probe event then move_probe event);
  on cutaway Dom_html.Event.pointerup (fun event ->
    if controls_probe event then (
      move_probe event;
      finish_probe event));
  on cutaway Dom_html.Event.pointercancel finish_probe;
  on cutaway Dom_html.Event.lostpointercapture finish_probe;
  bind_material_inputs (fun (field, value) -> dispatch (Change (field, value)));
  bind_material_inputs ~prefix:"edit-" (fun (field, value) -> dispatch (Change_recipe (field, value)));
  bind_dynamo
    ~change:(fun (field, value) -> dispatch (Change (field, value)))
    ~apply:(fun () -> dispatch Apply_dynamo)
    (fun () -> let state = model () in render_form state (state.mode = Setup));
  bind_dynamo ~prefix:"edit-"
    ~change:(fun (field, value) -> dispatch (Change_recipe (field, value)))
    ~apply:(fun () -> dispatch Apply_edit_dynamo)
    (fun () -> render_recipe_editor (model ()));
  let core_share = input "edit-core-share" in
  on core_share Dom_html.Event.input (fun _ -> dispatch (Change_recipe (Core_share, Js.to_string core_share##.value)));
  let radius = input "edit-radius" in
  on radius Dom_html.Event.input (fun _ -> dispatch (Change_recipe (Radius, Js.to_string radius##.value)));
  let mass = input "edit-mass" in
  on mass Dom_html.Event.input (fun _ -> dispatch (Change_recipe (Mass, Js.to_string mass##.value)));
  let spin = input "edit-spin-hours" in
  on spin Dom_html.Event.input (fun _ -> dispatch (Change_recipe (Spin_hours, Js.to_string spin##.value)));
  on (select "edit-spin-direction") Dom_html.Event.change (fun _ ->
    dispatch (Change_recipe (Spin_direction, get_select "edit-spin-direction")));
  let orientation = input "edit-orientation" in
  on orientation Dom_html.Event.input (fun _ -> dispatch (Change_orientation (Js.to_string orientation##.value)));
  on (select "edit-field-mode") Dom_html.Event.change (fun _ ->
    dispatch (Change_recipe (Field_mode, get_select "edit-field-mode")));
  let strength = input "edit-field-strength" in
  on strength Dom_html.Event.input (fun _ -> dispatch (Change_recipe (Field_strength, Js.to_string strength##.value)));
  List.iter (fun (id, field) ->
    let checkbox = input id in
    on checkbox Dom_html.Event.change (fun _ ->
      dispatch (Change_recipe (field, string_of_bool (Js.to_bool checkbox##.checked)))))
    [ "edit-core-liquid", Conducting_liquid; "edit-core-convection", Convection ];
  on (select "edit-sizing") Dom_html.Event.change (fun _ ->
    match get_select "edit-sizing" with
    | "manual" -> dispatch (Set_recipe_sizing Manual)
    | "layered" -> dispatch (Set_recipe_sizing Layered)
    | "recipe" -> dispatch (Set_recipe_sizing Recipe)
    | _ -> ());
  click "edit-recipe" (fun () -> dispatch Open_recipe_editor);
  click "recipe-editor-cancel" (fun () -> dispatch Close_recipe_editor);
  on (get "recipe-editor") (Dom_html.Event.make "cancel")
    (fun event -> Dom.preventDefault event; dispatch Close_recipe_editor);
  on (get "recipe-editor-form") Dom_html.Event.submit
    (fun event -> Dom.preventDefault event; dispatch Save_recipe);
  let search = input "body-search" in
  on search Dom_html.Event.input (fun _ -> render_body_filters ());
  on (select "body-type-filter") Dom_html.Event.change (fun _ -> render_body_filters ());
  on (get "tracer-details") (Dom_html.Event.make "toggle") (fun _ -> render_body_filters ~reveal_matches:false ());
  on (get "draft-elemental-composition") (Dom_html.Event.make "toggle") (fun _ ->
    let state = model () in
    if details_open "draft-elemental-composition" then render_form state (state.mode = Setup));
  on (get "elemental-composition") (Dom_html.Event.make "toggle") (fun _ ->
    let state = model () in
    render_inspector state (current state) ~experiment:(Session.experiment state) (state.mode = Setup));
  click "clear-body-search" (fun () ->
    search##.value := string "";
    set_select "body-type-filter" "all";
    render_body_filters ();
    search##focus);
  click "bodies-export" (fun () -> export_bodies (model ()));
  click "play" (fun () -> dispatch (if (model ()).mode = Setup then Start else Toggle_play));
  click "restart" (fun () -> dispatch Restart);
  click "step" (fun () -> dispatch Step);
  click "trails" (fun () -> dispatch Toggle_trails);
  click "follow" (fun () -> dispatch Toggle_follow);
  click "rotate-frame" (fun () -> dispatch Toggle_rotation);
  List.iter (fun id -> on (select id) Dom_html.Event.change (fun _ ->
    match int_of_string_opt (get_select "rotation-primary"), int_of_string_opt (get_select "rotation-secondary") with
    | Some primary, Some secondary -> dispatch (Set_rotation (primary, secondary))
    | _ -> ())) [ "rotation-primary"; "rotation-secondary" ];
  click "rotation-swap" (fun () ->
    Option.iter (fun (pair : Camera.pair) -> dispatch (Set_rotation (pair.secondary, pair.primary))) (model ()).rotation);
  click "lagrange-end" (fun () -> dispatch (Seek (model ()).timeline.intervals));
  click "zoom-out" (fun () -> dispatch (Zoom 0.8));
  click "zoom-in" (fun () -> dispatch (Zoom 1.25));
  click "fit" (fun () -> dispatch Fit);
  click "solar-overview" (fun () -> dispatch (Fit_solar `All));
  click "solar-inner" (fun () -> dispatch (Fit_solar `Inner));
  click "edit-system" (fun () ->
    dispatch Edit;
    (get "system-heading")##focus);
  let toggle_add_body () =
    dispatch Toggle_form;
    if (model ()).form_open then (select "body-kind")##focus
    else (get "add-planet")##focus in
  click "add-planet" toggle_add_body;
  click "cancel-place-body" toggle_add_body;
  click "orbit-pick-position" (fun () ->
    if (model ()).form_open then (
      set_orbit_picker (not !picking_orbit);
      if !picking_orbit then (get "orbit-heading")##focus));
  click "orbit-pick-cancel" (fun () ->
    set_orbit_picker false;
    (get "orbit-pick-position")##focus);
  click "reuse-recipe" (fun () ->
    if Option.is_some (Session.reusable_recipe (model ())) then (
      dispatch Use_recipe;
      (select "planet-sizing")##focus));
  click "remove-body" (fun () -> dispatch (Remove (model ()).selected));
  on (get Plot.element) Dom_html.Event.click (fun event ->
    let state = model () in
    if !picking_orbit then
      match Plot.orbit_position state ~parent:state.draft.parent event with
      | None -> set "orbit-pick-hint" "Choose a point away from the reference body."
      | Some (distance, angle) ->
        set_orbit_picker false;
        dispatch (Pick_orbit_position (distance, angle));
        (input "orbit-distance")##focus
    else Option.iter (fun id -> dispatch (Select id)) (Plot.pick state event));
  Plot.observe_size ~model;
  on Dom_html.window Dom_html.Event.resize (fun _ -> Plot.draw (model ()));
  on (select "scenario") Dom_html.Event.change
    (fun _ ->
      let key = get_select "scenario" in
      Option.iter (fun preset -> dispatch (Load preset)) (Scenario.of_key key));
  on (select "collision-rule") Dom_html.Event.change (fun _ ->
    let rule = match get_select "collision-rule" with
      | "fragmentation" -> Fragmentation | "elastic" -> Elastic | _ -> Merge in
    dispatch (Set_collision rule));
  on (select "speed") Dom_html.Event.change
    (fun _ -> Option.iter (fun speed -> dispatch (Speed speed)) (int_of_string_opt (get_select "speed")));
  on (select "planet-sizing") Dom_html.Event.change
    (fun _ ->
      let sizing = match get_select "planet-sizing" with "recipe" -> Recipe | "layered" -> Layered | _ -> Manual in
      dispatch (Set_sizing sizing));
  on (select "field-mode") Dom_html.Event.change
    (fun _ -> dispatch (Change (Field_mode, get_select "field-mode")));
  on (select "body-kind") Dom_html.Event.change
    (fun _ -> Option.iter (fun kind -> dispatch (Set_kind kind)) (List.assoc_opt (get_select "body-kind") body_kinds));
  on (select "spin-direction") Dom_html.Event.change
    (fun _ -> dispatch (Change (Spin_direction, get_select "spin-direction")));
  on (select "orbit-direction") Dom_html.Event.change
    (fun _ -> dispatch (Change (Orbit_direction, get_select "orbit-direction")));
  on (input "playhead") Dom_html.Event.input
    (fun _ -> Option.iter (fun index -> dispatch (Seek index)) (int_of_string_opt (Js.to_string (input "playhead")##.value)));
  let seek_time = input "simulation-seek-time" in
  on seek_time Dom_html.Event.input (fun _ ->
    flag_node seek_time "aria-invalid" false;
    set "simulation-seek-note" "Enter elapsed time to jump to the nearest saved frame.");
  on (get "simulation-seek") Dom_html.Event.submit (fun event ->
    Dom.preventDefault event;
    let state = model () in
    match state.mode with
    | Setup -> ()
    | Replay run ->
      let scale, _ = time_unit state in
      let years = Js.float_of_number seek_time##.valueAsNumber /. scale in
      let last = Session.last run in
      let limit = Replay.time_at run.track last in
      if Float.is_finite years && years >= 0. && years <= limit then (
        let index = min last (int_of_float (Float.round (years /. state.timeline.duration *. float_of_int state.timeline.intervals))) in
        dispatch (Seek index);
        flag_node seek_time "aria-invalid" false;
        set "simulation-seek-note" ("At " ^ time state (Replay.time_at run.track index)))
      else (
        attribute seek_time "aria-invalid" "true";
        set "simulation-seek-note" ("Choose a time from zero to " ^ time state limit ^ ".");
        seek_time##focus));
  List.iter
    (fun (id, field) -> on (input id) Dom_html.Event.input (fun _ -> dispatch (Change (field, Js.to_string (input id)##.value))))
    [ "planet-name", Name; "planet-mass", Mass; "planet-radius", Radius; "orbit-distance", Distance
    ; "orbit-angle", Angle; "orbit-eccentricity", Eccentricity; "spin-hours", Spin_hours
    ; "core-share", Core_share; "field-strength", Field_strength
    ];
  List.iter
    (fun (id, field) ->
      let checkbox = input id in
      on checkbox Dom_html.Event.change
        (fun _ -> dispatch (Change (field, string_of_bool (Js.to_bool checkbox##.checked)))))
    [ "core-liquid", Conducting_liquid; "core-convection", Convection ];
  on (select "orbit-parent") Dom_html.Event.change (fun _ -> dispatch (Change (Parent, get_select "orbit-parent")));
  on (get "planet-form") Dom_html.Event.submit (fun event ->
    Dom.preventDefault event;
    dispatch Add;
    if not (model ()).form_open then (get "selected-name")##focus
    else
      Js.Opt.iter (document##querySelector (string "#planet-form [aria-invalid='true']:enabled"))
        (fun field ->
          if Js.to_string field##.id = "field-strength" then flag "magnetic-fields" "open" true;
          field##focus))
