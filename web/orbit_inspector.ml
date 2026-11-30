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

let render_elements reference (orbit : Orbit_estimate.t) =
  let show id format = function None -> set id "—" | Some value -> set id (format value) in
  set "orbit-conic" (path_label orbit.path);
  set "orbit-sense" (Option.fold ~none:"" ~some:direction_label orbit.direction);
  show "estimated-eccentricity" numeric orbit.eccentricity;
  show "estimated-orbit-period" period_label orbit.period;
  show "estimated-periapsis" length orbit.periapsis;
  show "estimated-apoapsis" length orbit.apoapsis;
  set "estimated-orbit-energy" (numeric orbit.specific_energy ^ " AU²/yr²");
  let chart = orbit.path <> Radial in
  hide "orbit-estimate-figure" (not chart);
  if chart then (
    set "orbit-estimate-primary" reference;
    Orbit_inspector_plot.draw orbit)

let bind ~model =
  let preferred = ref None in
  let menu_state = ref None in
  let panel = get "orbit-inspector" in
  let render (state : Session.t) =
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
      let estimate =
        Option.bind reference (fun reference ->
          let body = Array.find_opt (fun (body : Physics.body) -> body.id = state.selected) bodies in
          Option.bind body (fun body ->
            Option.map (fun orbit -> reference.name, orbit) (Orbit_estimate.estimate ~reference body)))
      in
      hide "orbit-elements" (Option.is_none estimate);
      hide "orbit-inspector-empty" (Option.is_some estimate);
      match estimate with
      | Some (reference, orbit) -> render_elements reference orbit
      | None ->
        set "orbit-inspector-empty"
          (if candidates = [] then "An estimate needs another massive body in this frame."
           else "There isn’t enough separation to estimate an orbit in this frame."))
  in
  on panel (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  on (select "orbit-reference") Dom_html.Event.change (fun _ ->
    preferred := int_of_string_opt (get_select "orbit-reference");
    render (model ()));
  render
