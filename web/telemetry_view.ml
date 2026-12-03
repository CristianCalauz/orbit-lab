open Js_of_ocaml
open Orbit
open Browser

type measurement = Speed | Separation | Tide | Energy

let value_label unit value =
  let separator = if unit = "%" then "" else " " in
  Printf.sprintf "%.6g%s%s" value separator unit

let change_label unit value =
  let unit = if unit = "%" then "percentage points" else unit in
  if value = 0. then "0 " ^ unit else Printf.sprintf "%+.6g %s" value unit

let bind ~model ~view_changed dispatch =
  let measurement = ref Speed in
  let target = ref None in
  let tide_target = ref None in
  let reference_choice () = if !measurement = Tide then tide_target else target in
  let events_cache = ref None in
  let target_menu = ref None in
  let active = ref None in
  let roche_series = ref None in
  let pinned = ref None in
  let staged_tide : Shared_setup.tidal_telemetry option ref = ref None in
  let extrema : Telemetry.bounds option ref = ref None in
  let observe_visibility = IntersectionObserver.is_supported () in
  let chart_visible = ref (not observe_visibility) in
  let seek frame = dispatch (Session.Seek frame) in
  let encounter_overlay = Encounter_view.create ~seek ~kind:Encounter_view.Distance in
  let roche_overlay = Encounter_view.create ~seek ~kind:Encounter_view.Roche in
  let targets (model : Session.t) track products =
    let initial = model.initial.bodies in
    let massive_only = !measurement = Tide in
    let count = List.length products in
    let menu_key = track, model.selected, count, massive_only in
    let same =
      match !target_menu with
      | Some (old, selected, previous_count, previous_massive_only) ->
        old == track && selected = model.selected && previous_count = count && previous_massive_only = massive_only
      | None -> false
    in
    if not same then (
      target_menu := Some menu_key;
      let menu = select "telemetry-target" in
      let candidates =
        Array.to_list initial @ products
        |> List.filter (fun body ->
          body.Physics.id <> model.selected && (not massive_only || not (Physics.is_tracer body)))
      in
      text menu "";
      List.iter (fun (body : Physics.body) ->
        let option = Dom_html.createOption document in
        option##.value := string (string_of_int body.id);
        text option body.name;
        add menu option) candidates;
      let preference = reference_choice () in
      let selected =
        match !preference with
        | Some id when List.exists (fun body -> body.Physics.id = id) candidates -> Some id
        | _ -> Option.map (fun body -> body.Physics.id) (List.nth_opt candidates 0)
      in
      preference := selected;
      set_select "telemetry-target" (Option.fold ~none:"" ~some:string_of_int selected);
      disable "telemetry-target" (Option.is_none selected))
  in
  let series cache track metric =
    match !cache with
    | Some (previous, current, series) when previous == track && current = metric -> series
    | _ ->
      let series = Telemetry.create track metric in
      cache := Some (track, metric, series);
      series
  in
  let pin_at track =
    match !pinned with
    | Some (owner, frame) when owner == track -> Some frame
    | _ -> pinned := None; None
  in
  let render_bound model track unit id bound =
    disable id (Option.is_none bound);
    match bound with
    | None ->
      set (id ^ "-value") "—";
      set (id ^ "-time") ""
    | Some (point : Telemetry.point) ->
      set (id ^ "-value") (value_label unit point.value);
      let label = time model (Replay.time_at track point.frame) in
      set (id ^ "-time") label;
      attribute (get id) "title" ("Jump to " ^ label)
  in
  let render_pin model track unit trace value =
    let frame = pin_at track in
    hide "telemetry-pin-panel" (Option.is_none frame);
    Option.iter (fun frame ->
      let reference = Option.bind trace (fun series -> Telemetry.value series ~frame) in
      let change = Option.bind value (fun current -> Option.map (fun pinned -> current -. pinned) reference) in
      set "telemetry-pin-time" (Printf.sprintf "%s · frame %d" (time model (Replay.time_at track frame)) frame);
      set "telemetry-pin-value" (Option.fold ~none:"—" ~some:(value_label unit) reference);
      set "telemetry-pin-delta" (Option.fold ~none:"—" ~some:(change_label unit) change);
      hide "telemetry-pin-gap" (Option.is_some change)) frame;
    frame
  in
  let render ~plot (model : Session.t) =
    match model.mode with
    | Setup ->
      hide "telemetry-panel" true;
      hide "inspect-telemetry" true;
      events_cache := None;
      active := None;
      roche_series := None;
      pinned := None;
      staged_tide := None;
      extrema := None;
      target_menu := None;
      ignore (encounter_overlay model None);
      ignore (roche_overlay model None);
      Telemetry_plot.reset ()
    | Replay replay ->
      hide "telemetry-panel" false;
      hide "inspect-telemetry" false;
      (match !staged_tide with
       | Some view when Replay.complete replay.track ->
         staged_tide := None;
         measurement := Tide;
         tide_target := Some view.reference_id;
         target_menu := None;
         pinned := Option.map (fun frame -> replay.track, frame) view.pinned_frame;
         set_select "telemetry-metric" "tide";
         flag "telemetry-roche-passes" "open" view.roche_open
       | _ -> ());
      let count = Replay.event_count replay.track in
      let events, products =
        match !events_cache with
        | Some (track, previous, events, products) when track == replay.track && previous = count -> events, products
        | _ ->
          let events = Replay.events replay.track in
          let products = List.concat_map Replay.products events in
          events_cache := Some (replay.track, count, events, products);
          events, products
      in
      let selected = Array.find_opt (fun body -> body.Physics.id = model.selected) replay.sample.bodies in
      let body_name = Option.fold ~none:"Selected body" ~some:(fun body -> body.Physics.name) selected in
      let massive = Option.fold ~none:false ~some:(fun body -> not (Physics.is_tracer body)) selected in
      hide "telemetry-target-field" (!measurement <> Separation && !measurement <> Tide);
      let metric, scope, unit =
        match !measurement with
        | Speed -> Some (Telemetry.Speed model.selected), body_name ^ " · Orbital speed", "AU/yr"
        | Energy -> Some Telemetry.Energy_drift, "System · Energy drift after accounting for impacts and maneuvers", "%"
        | (Separation | Tide) as paired ->
          targets model replay.track products;
          let menu = select "telemetry-target" in
          let option = Js.Opt.to_option (menu##.options##item menu##.selectedIndex) in
          let label = Option.fold ~none:"Reference body" ~some:(fun option -> Js.to_string option##.text) option in
          if paired = Separation then
            Option.map (fun id -> Telemetry.Separation (model.selected, id)) !target, body_name ^ " ↔ " ^ label, "AU"
          else
            let metric = if massive then Option.map (fun id -> Telemetry.Near_tide (model.selected, id)) !tide_target else None in
            metric, body_name ^ " · Near-side tide from " ^ label, "m/s²"
      in
      set "telemetry-series" (scope ^ " · " ^ unit);
      let trace = Option.map (series active replay.track) metric in
      if Option.is_none trace then active := None;
      Option.iter Telemetry.refresh trace;
      let encounter_source =
        match metric, trace with
        | Some (Telemetry.Separation _), Some series -> Some (replay.track, fun () -> series)
        | _ -> None
      in
      let encounters = encounter_overlay model encounter_source in
      let roche_source =
        match metric with
        | Some (Telemetry.Near_tide (body, reference)) ->
          Some (replay.track, fun () -> series roche_series replay.track (Telemetry.Roche_ratio (body, reference)))
        | _ -> roche_series := None; None
      in
      let roche_passes = roche_overlay model roche_source in
      let encounters = if !measurement = Tide then roche_passes else encounters in
      let bounds = Option.bind trace Telemetry.bounds in
      extrema := bounds;
      let value = Option.bind trace (fun series -> Telemetry.value series ~frame:replay.index) in
      set "telemetry-current" (Option.fold ~none:"—" ~some:(value_label unit) value);
      render_bound model replay.track unit "telemetry-low" (Option.map (fun (bound : Telemetry.bounds) -> bound.lowest) bounds);
      render_bound model replay.track unit "telemetry-high" (Option.map (fun (bound : Telemetry.bounds) -> bound.highest) bounds);
      disable "telemetry-pin" (Option.is_none value);
      disable "telemetry-export" (Option.is_none trace);
      let pinned = render_pin model replay.track unit trace value in
      hide "telemetry-graph" (Option.is_none bounds);
      hide "telemetry-help" (Option.is_none bounds);
      hide "telemetry-empty" (Option.is_some bounds);
      let maneuvers =
        List.filter_map (fun (plan : Physics.maneuver) ->
          match Replay.maneuver_event replay.track ~frame:plan.frame with
          | Some { frame; outcome = Physics.Applied _ } -> Some frame
          | _ -> None) model.maneuvers
      in
      set "telemetry-help"
        ("Click the chart or use the timeline slider to seek."
         ^ (if events = [] then "" else " Amber lines mark the first saved frame after each impact.")
         ^ (match maneuvers with [] -> "" | [ _ ] -> " The pink line marks the velocity change."
            | _ -> " Pink lines mark the velocity changes."));
      match trace, bounds with
      | Some series, Some points ->
        attribute (get "telemetry-cursor") "aria-label"
          (scope ^ " over time. Use the timeline slider to seek.");
        if plot then
          Telemetry_plot.draw ~timeline:model.timeline ~time_unit:(time_unit model)
            ~include_zero:(!measurement = Energy) ~impacts:events ~points ~series ~frame:replay.index ~pinned ~encounters ~maneuvers
      | _ ->
        Telemetry_plot.reset ();
        set "telemetry-empty"
          (match !measurement with
           | Energy -> "Energy drift is unavailable when the initial energy is zero."
           | Tide when not massive -> "Select a massive body to plot its surface tide."
           | Tide -> "Surface tides need two separate massive bodies in the same saved frame."
           | Separation when not (Replay.complete replay.track) -> "Waiting for a frame with both bodies."
           | Separation -> "These bodies share no saved frames."
           | Speed -> "No speed samples are available for this body.")
  in
  let update state = render ~plot:!chart_visible state in
  let redraw_chart () = if !chart_visible then update (model ()) in
  let changed () =
    update (model ());
    view_changed ()
  in
  on (select "telemetry-metric") Dom_html.Event.change (fun _ ->
    measurement := (match get_select "telemetry-metric" with
      | "separation" -> Separation | "tide" -> Tide | "energy" -> Energy | _ -> Speed);
    staged_tide := None;
    changed ());
  on (select "telemetry-target") Dom_html.Event.change (fun _ ->
    (reference_choice ()) := int_of_string_opt (get_select "telemetry-target");
    changed ());
  on (get "telemetry-encounters") (Dom_html.Event.make "toggle") (fun _ -> update (model ()));
  on (get "telemetry-roche-passes") (Dom_html.Event.make "toggle") (fun _ -> changed ());
  on (input "telemetry-encounter-distance") Dom_html.Event.input (fun _ -> update (model ()));
  on (get "telemetry-cursor") Dom_html.Event.click (fun event ->
    if not !chart_visible then render ~plot:true (model ());
    Option.iter (fun index -> dispatch (Session.Seek index)) (Telemetry_plot.frame_at event));
  let jump choose () =
    Option.iter (fun bounds -> let point : Telemetry.point = choose bounds in dispatch (Session.Seek point.frame)) !extrema
  in
  click "telemetry-low" (jump (fun (bounds : Telemetry.bounds) -> bounds.lowest));
  click "telemetry-high" (jump (fun (bounds : Telemetry.bounds) -> bounds.highest));
  click "telemetry-pin" (fun () ->
    let state : Session.t = model () in
    match state.mode with
    | Setup -> ()
    | Replay replay ->
      pinned := Some (replay.track, replay.index);
      staged_tide := None;
      changed ());
  click "telemetry-jump-pin" (fun () ->
    match (model () : Session.t).mode with
    | Setup -> ()
    | Replay replay -> Option.iter (fun frame -> dispatch (Session.Seek frame)) (pin_at replay.track));
  click "telemetry-clear-pin" (fun () -> pinned := None; staged_tide := None; changed ());
  click "telemetry-export" (fun () ->
    Option.iter (fun (_, _, series) ->
      let csv = Telemetry.csv series in
      download_csv ~link_id:"telemetry-download" ~filename:csv.filename csv.contents) !active);
  Telemetry_plot.observe_size redraw_chart;
  on Dom_html.window Dom_html.Event.resize (fun _ -> redraw_chart ());
  if observe_visibility then (
    let callback = Js.wrap_callback (fun entries _ ->
      Js.Optdef.iter (Js.array_get entries (entries##.length - 1)) (fun entry ->
        let visible = Js.to_bool entry##.isIntersecting in
        if visible <> !chart_visible then (
          chart_visible := visible;
          redraw_chart ()))) in
    let observer = new%js IntersectionObserver.intersectionObserver callback
      (IntersectionObserver.empty_intersection_observer_options ()) in
    observer##observe (get "telemetry-graph"));
  let snapshot (state : Session.t) : Shared_setup.tidal_telemetry option =
    match state.mode, !active with
    | Replay replay, Some (track, Telemetry.Near_tide (id, reference_id), _)
      when track == replay.track && id = state.selected ->
      Some { reference_id; pinned_frame = pin_at track; roche_open = details_open "telemetry-roche-passes" }
    | _ -> None
  in
  let restore view =
    staged_tide := view;
    pinned := None;
    tide_target := None;
    flag "telemetry-roche-passes" "open" false;
    if !measurement = Tide then (
      measurement := Speed;
      set_select "telemetry-metric" "speed")
  in
  update, snapshot, restore
