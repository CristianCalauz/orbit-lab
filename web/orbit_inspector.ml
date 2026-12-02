open Js_of_ocaml
open Orbit
open Browser

let path_label = function
  | Orbit_estimate.Elliptic _ -> "Bound ellipse"
  | Parabolic -> "Escape threshold"
  | Hyperbolic _ -> "Unbound hyperbola"
  | Radial -> "Radial motion"

let direction_label = function
  | Orbit_shape.Clockwise -> "Clockwise"
  | Counterclockwise -> "Counterclockwise"

let show id format = function None -> set id "—" | Some value -> set id (format value)

let drawable (orbit : Orbit_estimate.t) = orbit.path <> Radial

let render_tides pair =
  let pair =
    match pair with Some (_, body) when not (Physics.is_tracer body) -> pair | _ -> None in
  hide "tidal-forces" (Option.is_none pair);
  if details_open "tidal-forces" then (
    let estimate = Option.bind pair (fun (reference, body) -> Tides.estimate ~reference body) in
    hide "tidal-unavailable" (Option.is_some estimate);
    hide "tidal-reading" (Option.is_none estimate);
    Option.iter (fun (reading : Tides.t) ->
      let acceleration value = numeric value ^ " m/s²" in
      let relative value =
        acceleration value ^ " · " ^ numeric (100. *. value /. reading.surface_gravity) ^ "% of surface gravity" in
      set "tidal-near" (relative reading.near_outward);
      set "tidal-far" (relative reading.far_outward);
      attribute (get "tidal-far-arrow") "style"
        (Printf.sprintf "width: %.2f%%" (100. *. reading.far_outward /. reading.near_outward));
      set "tidal-surface" (acceleration reading.surface_gravity);
      set "tidal-separation" (length reading.separation);
      hide "tidal-roche" (Option.is_none reading.fluid_roche_distance);
      Option.iter (fun roche ->
        let inside = reading.separation < roche in
        set "tidal-roche-distance" (length roche);
        set "tidal-roche-ratio" (numeric (reading.separation /. roche) ^ "×");
        attribute (get "tidal-roche-status") "data-inside" (string_of_bool inside);
        set "tidal-roche-status" (if inside then "Inside the fluid Roche estimate" else "At or outside the fluid Roche estimate"))
        reading.fluid_roche_distance)
      estimate)

let render_elements reference (orbit : Orbit_estimate.t) ~proposed =
  set "orbit-conic" (path_label orbit.path);
  set "orbit-sense" (Option.fold ~none:"" ~some:direction_label orbit.direction);
  show "estimated-eccentricity" numeric orbit.eccentricity;
  show "estimated-orbit-period" period_label orbit.period;
  show "estimated-periapsis" length orbit.periapsis;
  show "estimated-apoapsis" length orbit.apoapsis;
  set "estimated-orbit-energy" (numeric orbit.specific_energy ^ " AU²/yr²");
  let proposed_path = Option.fold ~none:false ~some:drawable proposed in
  let chart = drawable orbit || proposed_path in
  hide "orbit-estimate-figure" (not chart);
  hide "maneuver-current-key" (Option.is_none proposed || not (drawable orbit));
  hide "maneuver-path-key" (not proposed_path);
  if chart then (
    set "orbit-estimate-primary" reference;
    Orbit_inspector_plot.draw orbit ~proposed)

type draft = { reference : int; direction : Maneuver.direction; delta_km_s : float }

let direction () =
  match get_select "maneuver-direction" with
  | "against" -> Maneuver.Against_velocity
  | "outward" -> Maneuver.Radial_out
  | "inward" -> Maneuver.Radial_in
  | _ -> Maneuver.Along_velocity

let forecast ~reference (body : Physics.body) draft =
  match Maneuver.change ~reference body ~direction:draft.direction ~delta_km_s:draft.delta_km_s with
  | Error message -> Error message
  | Ok velocity ->
    match Orbit_estimate.estimate ~reference { body with velocity } with
    | Some orbit -> Ok (velocity, orbit)
    | None -> Error "The proposed orbit could not be estimated."

let render_forecast ~(reference : Physics.body) (body : Physics.body) velocity (orbit : Orbit_estimate.t) =
  let speed velocity = Maneuver.speed_km_s (Physics.subtract velocity reference.velocity) in
  let sense = Option.fold ~none:"" ~some:(fun sense -> " · " ^ direction_label sense) orbit.direction in
  set "maneuver-conic" (path_label orbit.path ^ sense);
  set "maneuver-speed" (Printf.sprintf "%.4g → %.4g km/s" (speed body.velocity) (speed velocity));
  show "maneuver-periapsis" length orbit.periapsis;
  show "maneuver-apoapsis" length orbit.apoapsis;
  show "maneuver-period" period_label orbit.period

let bind ~model dispatch =
  let preferred = ref None in
  let menu_state = ref None in
  let panel = get "orbit-inspector" in
  let planner = get "maneuver-planner" in
  let amount = input "maneuver-delta" in
  let pending = ref None in
  let context = ref None in
  let status message =
    set "maneuver-status" message;
    hide "maneuver-status" (message = "")
  in
  let render_planner (state : Session.t) ~(reference : Physics.body) (body : Physics.body) =
    let timing =
      match state.mode with
      | Setup -> None
      | Replay replay -> Some (replay.index, time state replay.sample.time)
    in
    let next = state.system, body.id, reference.id, timing in
    (match !context with
     | Some (system, selected, primary, previous)
       when system == state.system && selected = body.id && primary = reference.id && previous = timing -> ()
     | _ -> context := Some next; status "");
    let undoable =
      state.mode = Setup && Option.fold ~none:false ~some:(fun (id, _) -> id = body.id) state.undo_velocity
    in
    hide "maneuver-undo" (not undoable);
    let help, action =
      match timing with
      | None -> "Change this body’s velocity at the start of the run.", "Apply change"
      | Some (frame, label) ->
        Printf.sprintf "Schedule the change at %s, frame %d." label frame, "Schedule maneuver"
    in
    set "maneuver-help" (help ^ " Direction is relative to the body chosen above.");
    set "maneuver-apply" action;
    let value = Js.to_string amount##.value in
    let preview =
      match float_of_string_opt value with
      | Some delta_km_s ->
        let draft = { reference = reference.id; direction = direction (); delta_km_s } in
        Result.map (fun (velocity, orbit) -> Some (draft, velocity, orbit)) (forecast ~reference body draft)
      | None when value = "" && not (Js.to_bool amount##.validity##.badInput) -> Ok None
      | None -> Error "Enter a positive speed change."
    in
    let message = match preview with Error message -> message | _ -> "" in
    set "maneuver-error" message;
    hide "maneuver-error" (message = "");
    attribute amount "aria-invalid" (string_of_bool (message <> ""));
    let preview = Result.to_option preview |> Option.join in
    disable "maneuver-apply" (Option.is_none preview);
    hide "maneuver-forecast" (Option.is_none preview);
    pending := Option.map (fun (draft, _, _) -> draft) preview;
    Option.map (fun (_, velocity, orbit) -> render_forecast ~reference body velocity orbit; orbit) preview
  in
  let render (state : Session.t) =
    pending := None;
    if Js.Opt.test (panel##getAttribute (string "open")) then (
      let bodies = (Session.current state).bodies in
      let candidates =
        Array.fold_right (fun (body : Physics.body) candidates ->
          if body.id = state.selected || Physics.is_tracer body then candidates else body :: candidates)
          bodies []
      in
      let strongest =
        List.fold_left (fun best (body : Physics.body) ->
          match best with Some (previous : Physics.body) when previous.mass >= body.mass -> best | _ -> Some body)
          None candidates
      in
      let reference =
        match Option.bind !preferred (fun id -> List.find_opt (fun (body : Physics.body) -> body.id = id) candidates) with
        | Some body -> Some body
        | None -> strongest
      in
      let choices = List.map (fun (body : Physics.body) -> body.id, body.name) candidates in
      let chosen = Option.map (fun (body : Physics.body) -> body.id) reference in
      let next_menu = Some (choices, chosen) in
      if !menu_state <> next_menu then (
        menu_state := next_menu;
        let menu = select "orbit-reference" in
        text menu "";
        List.iter (fun (id, name) ->
          let option = Dom_html.createOption document in
          option##.value := string (string_of_int id);
          text option name;
          add menu option) choices;
        Option.iter (fun id -> set_select "orbit-reference" (string_of_int id)) chosen);
      hide "orbit-reference-field" (candidates = []);
      let pair =
        Option.bind reference (fun reference ->
          Array.find_opt (fun (body : Physics.body) -> body.id = state.selected) bodies
          |> Option.map (fun body -> reference, body)) in
      render_tides pair;
      let estimate = Option.bind pair (fun (reference, body) ->
        Option.map (fun orbit -> reference, body, orbit) (Orbit_estimate.estimate ~reference body)) in
      hide "orbit-elements" (Option.is_none estimate);
      hide "orbit-inspector-empty" (Option.is_some estimate);
      let can_plan = Option.is_some estimate && (state.mode = Setup || Session.can_schedule_maneuver state) in
      hide "maneuver-planner" (not can_plan);
      match estimate with
      | Some (reference, body, orbit) ->
        let proposed =
          if can_plan && Js.Opt.test (planner##getAttribute (string "open"))
          then render_planner state ~reference body else None
        in
        render_elements reference.name orbit ~proposed
      | None ->
        set "orbit-inspector-empty"
          (if candidates = [] then "An estimate needs another massive body in this frame."
           else "There isn’t enough separation to estimate an orbit in this frame."))
  in
  on panel (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  on (get "tidal-forces") (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  on (select "orbit-reference") Dom_html.Event.change (fun _ ->
    preferred := int_of_string_opt (get_select "orbit-reference");
    render (model ()));
  on planner (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  let edit () = status ""; render (model ()) in
  on amount Dom_html.Event.input (fun _ -> edit ());
  on (select "maneuver-direction") Dom_html.Event.change (fun _ -> edit ());
  on (get "maneuver-form") Dom_html.Event.submit (fun event ->
    Dom.preventDefault event;
    Option.iter (fun draft ->
      let before : Session.t = model () in
      set_input "maneuver-delta" "";
      dispatch (Session.Change_velocity (draft.reference, draft.direction, draft.delta_km_s));
      let after : Session.t = model () in
      if after.system != before.system then status "Starting velocity updated."
      else if after == before then render after)
      !pending);
  click "maneuver-undo" (fun () ->
    let before : Session.t = model () in
    dispatch Session.Undo_velocity;
    if (model () : Session.t).system != before.system then status "Previous velocity restored.");
  render
