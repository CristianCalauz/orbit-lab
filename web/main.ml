open Js_of_ocaml
open Orbit

let sandbox ~benchmark preset =
  let model = ref (Session.make preset) in
  let stop_work = ref (fun () -> ()) in
  let render_pending = ref false in
  let reconcile_share = ref (fun _ -> ()) in
  let render_telemetry = ref (fun _ -> ()) in
  let render_orbit = ref (fun _ -> ()) in
  let render_maneuver_comparison = ref (fun _ -> ()) in
  let render_flyby = ref (fun () -> ()) in
  let render () =
    Browser.render !model;
    !reconcile_share !model;
    !render_telemetry !model;
    !render_orbit !model;
    !render_maneuver_comparison !model;
    !render_flyby ()
  in
  let schedule_render () =
    if not !render_pending then (
      render_pending := true;
      ignore (Dom_html.window##requestAnimationFrame (Js.wrap_callback (fun _ ->
        render_pending := false;
        render ()))))
  in
  let rec dispatch action =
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
      (match action with Session.Receive _ -> schedule_render () | _ -> render ());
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
  Browser.bind ~model:(fun () -> !model) dispatch;
  render_orbit := Orbit_inspector.bind ~model:(fun () -> !model) dispatch;
  render_telemetry := Telemetry_view.bind ~model:(fun () -> !model) dispatch;
  render_maneuver_comparison := Maneuver_comparison_view.bind ~model:(fun () -> !model) ~refresh:schedule_render dispatch;
  render_flyby := Flyby_view.bind ~model:(fun () -> !model) dispatch;
  render ();
  reconcile_share := Share_setup.bind ~model:(fun () -> !model) dispatch;
  if benchmark then Benchmark_view.bind ~model:(fun () -> !model) dispatch;
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () -> dispatch Session.Tick)) (Js.number_of_float 33.))

let () =
  let query = Js.to_string Dom_html.window##.location##.search in
  match Transit.from_query query, Transfer.from_query query, Comparison.from_query query, Accuracy.from_query query with
  | Some setup, _, _, _ ->
    Transit_view.start ?coverage_trial:(Transit.coverage_trial_from_query setup query) setup
  | None, Some setup, _, _ -> Transfer_view.start setup
  | None, None, Some setup, _ -> Compare_view.start setup
  | None, None, None, Some setup -> Accuracy_view.start setup
  | None, None, None, None ->
    let fields = Query.parse query in
    let benchmark = List.assoc_opt "benchmark" fields = Some "1" in
    let preset = if benchmark then Scenario.Large_belt else
      Option.value (Option.bind (List.assoc_opt "preset" fields) Scenario.of_key) ~default:Scenario.Solar in
    sandbox ~benchmark preset
