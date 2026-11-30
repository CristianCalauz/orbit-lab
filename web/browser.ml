open Js_of_ocaml
open Orbit
open Physics
open Session

let document = Dom_html.document
let get = Dom_html.getElementById
let string = Js.string
let text node value = node##.textContent := Js.some (string value)
let set id value = text (get id) value
let attribute node key value = node##setAttribute (string key) (string value)
let add parent child = Dom.appendChild parent child

let flag id key value =
  let node = get id in
  if value then attribute node key "" else node##removeAttribute (string key)

let hide id = flag id "hidden"
let disable id = flag id "disabled"
let input id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.input |> Option.get
let select id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.select |> Option.get
let on node event f =
  ignore (Dom_html.addEventListener node event (Dom_html.handler (fun e -> f e; Js._true)) Js._false)

let click id f = on (get id) Dom_html.Event.click (fun _ -> f ())
let numeric value = Printf.sprintf "%.4g" value
let time value = Printf.sprintf "%.2f yr" value

let set_input id value =
  let node = input id in
  if Js.to_string node##.value <> value then node##.value := string value

let set_select id value = (select id)##.value := string value
let get_select id = Js.to_string (select id)##.value

let render_form model setup =
  let open_ = setup && model.form_open in
  hide "planet-form" (not open_);
  hide "add-planet" (not setup);
  hide "edit-system" setup;
  disable "add-planet" (Array.length model.initial.bodies >= Scenario.limit);
  set "add-planet" (if open_ then "Cancel" else "+ Add planet");
  attribute (get "add-planet") "aria-expanded" (string_of_bool open_);
  if open_ then (
    let draft = model.draft in
    set_input "planet-name" draft.name;
    set_input "planet-mass" draft.mass;
    set_input "planet-radius" draft.radius;
    set_input "orbit-distance" draft.distance;
    set_input "orbit-angle" draft.angle;
    set_select "orbit-parent" (string_of_int draft.parent);
    hide "form-error" (Option.is_none model.error);
    set "form-error" (Option.value model.error ~default:""))

let render_timeline model (sample : sample) setup =
  let index, last, playing =
    match model.mode with
    | Setup -> 0, years * 120, false
    | Replay replay -> replay.index, Session.last replay, replay.playing
  in
  set "sim-time" (time sample.time);
  set "plot-status" (if setup then "Setup" else if playing then "Playing" else "Paused");
  attribute (get "plot-status") "class" (if playing then "status playing" else "status");
  set "play" (if setup then "Start simulation" else if playing then "Pause" else "Play");
  disable "play" (setup && Array.length sample.bodies < 2);
  disable "restart" (setup || (index = 0 && not playing));
  disable "step" (setup || index = last);
  disable "playhead" setup;
  let playhead = get "playhead" in
  attribute playhead "aria-valuetext" (time sample.time);
  attribute playhead "style" (Printf.sprintf "--progress:%.3f%%" (100. *. float_of_int index /. float_of_int last));
  set_input "playhead" (string_of_int index);
  set_select "speed" (string_of_int model.speed);
  attribute (get "trails") "aria-pressed" (string_of_bool model.trails);
  disable "zoom-out" (model.zoom <= 0.15);
  disable "zoom-in" (model.zoom >= 12.)

let render_inspector model sample setup =
  let energy_change = energy_drift model sample in
  let drift =
    match energy_change with
    | None -> "—"
    | Some 0. -> "0%"
    | Some value -> if abs_float value < 0.00001 then "< 0.00001%" else Printf.sprintf "%+.5g%%" value
  in
  set "inspector-time" (time sample.time);
  set "energy-drift" drift;
  attribute (get "energy-drift") "class"
    (if Option.fold ~none:false ~some:(fun change -> abs_float change >= 0.5) energy_change
     then "large-drift" else "");
  let body = Array.find_opt (fun body -> body.id = model.selected) sample.bodies in
  Option.iter
    (fun body ->
      attribute (get "selected-swatch") "style" ("--swatch:" ^ Plot.color body.id);
      set "selected-name" body.name;
      set "selected-speed" (numeric (norm body.velocity) ^ " AU/yr");
      set "selected-distance" (numeric (norm body.position) ^ " AU");
      set "selected-mass" (numeric body.mass ^ " M☉");
      set "selected-radius" (numeric body.radius ^ " AU");
      set "selected-position" (Printf.sprintf "x % .4f AU    y % .4f AU" body.position.x body.position.y);
      set "remove-body" ("Remove " ^ body.name))
    body;
  hide "remove-body" (not setup || Array.length sample.bodies < 2);
  let overlap_text =
    Option.map (fun ((first : body), (second : body)) -> first.name ^ " and " ^ second.name ^ " overlap in this frame.")
      (overlap sample.bodies)
  in
  hide "overlap" (Option.is_none overlap_text);
  set "overlap" (Option.value overlap_text ~default:"")

let build_body_list dispatch bodies =
  let list = get "body-list" in
  let menu = select "orbit-parent" in
  text list "";
  text menu "";
  Array.to_list
    (Array.map
       (fun body ->
         let item = Dom_html.createLi document in
         let button = Dom_html.createButton document in
         let dot = Dom_html.createSpan document in
         let name = Dom_html.createSpan document in
         let mass = Dom_html.createSpan document in
         let option = Dom_html.createOption document in
         attribute button "class" "body-entry";
         attribute button "type" "button";
         attribute dot "class" "swatch";
         attribute dot "style" ("--swatch:" ^ Plot.color body.id);
         attribute name "class" "body-name";
         attribute mass "class" "body-mass";
         text name body.name;
         text mass (numeric body.mass ^ " M☉");
         option##.value := string (string_of_int body.id);
         text option body.name;
         on button Dom_html.Event.click (fun _ -> dispatch (Select body.id));
         add button dot;
         add button name;
         add button mass;
         add item button;
         add list item;
         add menu option;
         body.id, button)
       bodies)

let handler = ref (fun (_ : Session.action) -> ())
let last_bodies = ref [||]
let body_buttons = ref []

let render model =
  let sample = current model in
  let setup = model.mode = Setup in
  let bodies = model.initial.bodies in
  if bodies != !last_bodies then (
    last_bodies := bodies;
    body_buttons := build_body_list !handler bodies;
    set "body-count" (Printf.sprintf "%d %s" (Array.length bodies) (if Array.length bodies = 1 then "body" else "bodies"));
    set_select "scenario" (Scenario.key model.preset);
    set "scenario-description" (Scenario.description model.preset));
  List.iter (fun (id, button) -> attribute button "aria-pressed" (string_of_bool (id = model.selected))) !body_buttons;
  render_form model setup;
  render_timeline model sample setup;
  render_inspector model sample setup;
  Plot.draw model

let bind ~model dispatch =
  handler := dispatch;
  click "play" (fun () -> dispatch (if (model ()).mode = Setup then Start else Toggle_play));
  click "restart" (fun () -> dispatch Restart);
  click "step" (fun () -> dispatch Step);
  click "trails" (fun () -> dispatch Toggle_trails);
  click "zoom-out" (fun () -> dispatch (Zoom 0.8));
  click "zoom-in" (fun () -> dispatch (Zoom 1.25));
  click "fit" (fun () -> dispatch Fit);
  click "edit-system" (fun () -> dispatch Edit);
  click "add-planet" (fun () -> dispatch Toggle_form);
  click "remove-body" (fun () -> dispatch (Remove (model ()).selected));
  on (get Plot.element) Dom_html.Event.click
    (fun event -> Option.iter (fun id -> dispatch (Select id)) (Plot.pick (model ()) event));
  on Dom_html.window Dom_html.Event.resize (fun _ -> Plot.draw (model ()));
  on (select "scenario") Dom_html.Event.change
    (fun _ ->
      let key = get_select "scenario" in
      Option.iter (fun preset -> dispatch (Load preset)) (List.find_opt (fun preset -> Scenario.key preset = key) Scenario.presets));
  on (select "speed") Dom_html.Event.change
    (fun _ -> Option.iter (fun speed -> dispatch (Speed speed)) (int_of_string_opt (get_select "speed")));
  on (input "playhead") Dom_html.Event.input
    (fun _ -> Option.iter (fun index -> dispatch (Seek index)) (int_of_string_opt (Js.to_string (input "playhead")##.value)));
  List.iter
    (fun (id, field) -> on (input id) Dom_html.Event.input (fun _ -> dispatch (Change (field, Js.to_string (input id)##.value))))
    [ "planet-name", Name; "planet-mass", Mass; "planet-radius", Radius; "orbit-distance", Distance; "orbit-angle", Angle ];
  on (select "orbit-parent") Dom_html.Event.change (fun _ -> dispatch (Change (Parent, get_select "orbit-parent")));
  on (get "planet-form") Dom_html.Event.submit (fun event -> Dom.preventDefault event; dispatch Add)
