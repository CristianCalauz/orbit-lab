open Js_of_ocaml
open Orbit
open Browser

type measurement = Speed | Separation | Energy

let value_label unit value =
  let separator = if unit = "%" then "" else " " in
  Printf.sprintf "%.6g%s%s" value separator unit

let bind ~model dispatch =
  let measurement = ref Speed in
  let target = ref None in
  let events_cache = ref None in
  let target_menu = ref None in
  let active = ref None in
  let extrema : Telemetry.bounds option ref = ref None in
  let targets (model : Session.t) remnants =
    let initial = model.initial.bodies in
    let menu_key = initial, model.selected, List.length remnants in
    let same =
      match !target_menu with
      | Some (old, selected, impacts) ->
        old == initial && selected = model.selected && impacts = List.length remnants
      | None -> false
    in
    if not same then (
      target_menu := Some menu_key;
      let menu = select "telemetry-target" in
      let candidates =
        Array.to_list initial @ remnants |> List.filter (fun body -> body.Physics.id <> model.selected)
      in
      text menu "";
      List.iter (fun (body : Physics.body) ->
        let option = Dom_html.createOption document in
        option##.value := string (string_of_int body.id);
        text option body.name;
        add menu option) candidates;
      let selected =
        match !target with
        | Some id when List.exists (fun body -> body.Physics.id = id) candidates -> Some id
        | _ -> Option.map (fun body -> body.Physics.id) (List.nth_opt candidates 0)
      in
      target := selected;
      set_select "telemetry-target" (Option.fold ~none:"" ~some:string_of_int selected);
      disable "telemetry-target" (Option.is_none selected))
  in
  let series track metric =
    match !active with
    | Some (previous, current, series) when previous == track && current = metric -> series
    | _ ->
      let series = Telemetry.create track metric in
      active := Some (track, metric, series);
      series
  in
  let at_frame (model : Session.t) frame =
    time model (model.timeline.duration *. float_of_int frame /. float_of_int model.timeline.intervals)
  in
  let render_bound model unit id bound =
    disable id (Option.is_none bound);
    match bound with
    | None ->
      set (id ^ "-value") "—";
      set (id ^ "-time") ""
    | Some (point : Telemetry.point) ->
      set (id ^ "-value") (value_label unit point.value);
      let label = at_frame model point.frame in
      set (id ^ "-time") label;
      attribute (get id) "title" ("Jump to " ^ label)
  in
  let render (model : Session.t) =
    match model.mode with
    | Setup ->
      hide "telemetry-panel" true;
      events_cache := None;
      active := None;
      extrema := None;
      target_menu := None;
      Telemetry_plot.reset ()
    | Replay replay ->
      hide "telemetry-panel" false;
      let count = Replay.event_count replay.track in
      let events, remnants =
        match !events_cache with
        | Some (track, previous, events, remnants) when track == replay.track && previous = count -> events, remnants
        | _ ->
          let events = Replay.events replay.track in
          let remnants = List.filter_map Replay.remnant events in
          events_cache := Some (replay.track, count, events, remnants);
          events, remnants
      in
      let body_name =
        match Array.find_opt (fun body -> body.Physics.id = model.selected) replay.sample.bodies with
        | Some body -> body.name
        | None -> "Selected body"
      in
      hide "telemetry-target-field" (!measurement <> Separation);
      let metric, scope, unit =
        match !measurement with
        | Speed -> Some (Telemetry.Speed model.selected), body_name ^ " · Orbital speed", "AU/yr"
        | Energy -> Some Telemetry.Energy_drift, "System · Energy drift after accounting for impacts", "%"
        | Separation ->
          targets model remnants;
          let menu = select "telemetry-target" in
          let option = Js.Opt.to_option (menu##.options##item menu##.selectedIndex) in
          let label = Option.fold ~none:"Reference body" ~some:(fun option -> Js.to_string option##.text) option in
          Option.map (fun id -> Telemetry.Separation (model.selected, id)) !target, body_name ^ " ↔ " ^ label, "AU"
      in
      set "telemetry-series" (scope ^ " · " ^ unit);
      let trace = Option.map (series replay.track) metric in
      Option.iter Telemetry.refresh trace;
      let bounds = Option.bind trace Telemetry.bounds in
      extrema := bounds;
      let value = Option.bind trace (fun series -> Telemetry.value series ~frame:replay.index) in
      set "telemetry-current" (Option.fold ~none:"—" ~some:(value_label unit) value);
      render_bound model unit "telemetry-low" (Option.map (fun (bound : Telemetry.bounds) -> bound.lowest) bounds);
      render_bound model unit "telemetry-high" (Option.map (fun (bound : Telemetry.bounds) -> bound.highest) bounds);
      hide "telemetry-graph" (Option.is_none bounds);
      hide "telemetry-help" (Option.is_none bounds);
      hide "telemetry-empty" (Option.is_some bounds);
      set "telemetry-help"
        (if events = [] then "Click the chart or use the timeline slider to seek."
         else "Click the chart to seek. Dashed lines mark the first saved frame after each impact.");
      match trace, bounds with
      | Some series, Some points ->
        attribute (get "telemetry-cursor") "aria-label"
          (scope ^ " over time. Use the timeline slider to seek.");
        Telemetry_plot.draw ~timeline:model.timeline ~time_unit:(time_unit model)
          ~include_zero:(!measurement = Energy) ~impacts:events ~points ~series ~frame:replay.index
      | _ ->
        Telemetry_plot.reset ();
        set "telemetry-empty"
          (match !measurement with
           | Energy -> "Energy drift is unavailable when the initial energy is zero."
           | Separation when not (Replay.complete replay.track) -> "Waiting for a frame with both bodies."
           | Separation -> "These bodies share no saved frames."
           | Speed -> "No speed samples are available for this body.")
  in
  on (select "telemetry-metric") Dom_html.Event.change (fun _ ->
    measurement := (match get_select "telemetry-metric" with "separation" -> Separation | "energy" -> Energy | _ -> Speed);
    render (model ()));
  on (select "telemetry-target") Dom_html.Event.change (fun _ ->
    target := int_of_string_opt (get_select "telemetry-target");
    render (model ()));
  on (get "telemetry-cursor") Dom_html.Event.click (fun event ->
    Option.iter (fun index -> dispatch (Session.Seek index)) (Telemetry_plot.frame_at event));
  let jump choose () =
    Option.iter (fun bounds -> let point : Telemetry.point = choose bounds in dispatch (Session.Seek point.frame)) !extrema
  in
  click "telemetry-low" (jump (fun (bounds : Telemetry.bounds) -> bounds.lowest));
  click "telemetry-high" (jump (fun (bounds : Telemetry.bounds) -> bounds.highest));
  on Dom_html.window Dom_html.Event.resize (fun _ -> render (model ()));
  render
