open Js_of_ocaml
open Orbit

let sandbox ~benchmark preset =
  let model = ref (Session.make preset) in
  let stop_work = ref (fun () -> ()) in
  let window = Dom_html.window in
  let hidden () = Js.to_bool Dom_html.document##.hidden in
  let frame_ms = 33. in
  let clock = ref None in
  let frame_request = ref None in
  let render_pending = ref false in
  let reconcile_share = ref (fun _ -> ()) in
  let render_telemetry = ref (fun _ -> ()) in
  let render_orbit = ref (fun _ -> ()) in
  let render_maneuver_comparison = ref (fun _ -> ()) in
  let render_flyby = ref (fun () -> ()) in
  let render () =
    Browser.render !model;
    !render_telemetry !model;
    !render_orbit !model;
    !reconcile_share !model;
    !render_maneuver_comparison !model;
    !render_flyby ()
  in
  let sync_clock ~reset =
    match (!model).mode with
    | Session.Replay run when run.playing && run.index < Session.last run && not (hidden ()) ->
      if reset || Option.is_none !clock then clock := Some (Solver_wire.now ())
    | _ -> clock := None
  in
  let rec schedule_frame () =
    if Option.is_none !frame_request && not (hidden ()) && (!render_pending || Option.is_some !clock)
    then frame_request := Some (window##requestAnimationFrame (Js.wrap_callback frame))
  and frame stamp =
    frame_request := None;
    if not (hidden ()) then (
      let stamp = Js.float_of_number stamp in
      Option.iter (fun previous ->
        let periods = Float.floor ((stamp -. previous) /. frame_ms) in
        if periods >= 1. then (
          clock := Some (previous +. (frame_ms *. periods));
          let ticks = int_of_float (min periods (float_of_int (!model).timeline.intervals)) in
          dispatch (Session.Tick ticks))) !clock;
      if !render_pending then (
        render_pending := false;
        render ());
      schedule_frame ())
  and dispatch action =
    let previous = !model in
    let next = Session.update !model action in
    if next != previous then (
      model := next;
      let run_changed =
        match previous.mode, next.mode with
        | Session.Replay first, Session.Replay second -> first.track != second.track
        | Session.Setup, Session.Setup -> false
        | _ -> true
      in
      if run_changed then (
        !stop_work ();
        stop_work := (fun () -> ()));
      sync_clock ~reset:(run_changed || next.speed <> previous.speed);
      (match action with
       | Session.Tick _ -> render_pending := true
       | Session.Receive _ -> render_pending := true; schedule_frame ()
       | _ -> render_pending := false; render (); schedule_frame ());
      match next.mode with
      | Session.Replay run when run_changed ->
        stop_work := Driver.start ~collision:next.collision ~maneuvers:next.maneuvers
          ~timeline:next.timeline ~initial:next.initial.bodies ~track:run.track
          ~receive:(fun start data impacts maneuvers -> dispatch (Session.Receive (start, data, impacts, maneuvers)))
          ~failed:(fun () -> dispatch Session.Calculation_failed)
      | Session.Replay run when Replay.complete run.track ->
        stop_work := (fun () -> ())
      | _ -> ())
  in
  let schedule_render () =
    render_pending := true;
    schedule_frame ()
  in
  Browser.on Dom_html.document (Dom_html.Event.make "visibilitychange") (fun _ ->
    sync_clock ~reset:true;
    if hidden () then (
      Option.iter (fun request -> window##cancelAnimationFrame request) !frame_request;
      frame_request := None)
    else schedule_frame ());
  Browser.bind ~model:(fun () -> !model) ~probe_changed:(fun () -> !reconcile_share !model) dispatch;
  let view_changed () = !reconcile_share !model in
  let orbit, tidal_locking, restore_tidal_locking =
    Orbit_inspector.bind ~model:(fun () -> !model) ~view_changed dispatch in
  render_orbit := orbit;
  let telemetry, tidal_telemetry, restore_tidal_telemetry =
    Telemetry_view.bind ~model:(fun () -> !model) ~view_changed dispatch in
  render_telemetry := telemetry;
  render_maneuver_comparison := Maneuver_comparison_view.bind ~model:(fun () -> !model) ~refresh:schedule_render dispatch;
  render_flyby := Flyby_view.bind ~model:(fun () -> !model) dispatch;
  render ();
  reconcile_share := Share_setup.bind ~model:(fun () -> !model)
    ~tidal_telemetry ~restore_tidal_telemetry ~tidal_locking ~restore_tidal_locking dispatch;
  if benchmark then Benchmark_view.bind ~model:(fun () -> !model) dispatch

let () =
  let query = Js.to_string Dom_html.window##.location##.search in
  match Transit.from_query query, Transfer.from_query query, Comparison.from_query query, Accuracy.from_query query with
  | Some setup, _, _, _ ->
    Browser.simulation_skip "transit-transport";
    Transit_view.start ?coverage_trial:(Transit.coverage_trial_from_query setup query) setup
  | None, Some setup, _, _ ->
    Browser.simulation_skip "transfer-transport";
    Transfer_view.start setup
  | None, None, Some setup, _ ->
    Browser.simulation_skip "compare-transport";
    Compare_view.start setup
  | None, None, None, Some setup ->
    Browser.simulation_skip "accuracy-transport";
    Accuracy_view.start setup
  | None, None, None, None ->
    Browser.simulation_skip "simulation-controls";
    let fields = Query.parse query in
    let benchmark = List.assoc_opt "benchmark" fields = Some "1" in
    let preset = if benchmark then Scenario.Large_belt else
      Option.value (Option.bind (List.assoc_opt "preset" fields) Scenario.of_key) ~default:Scenario.Solar in
    sandbox ~benchmark preset
