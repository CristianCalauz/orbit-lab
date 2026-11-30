open Js_of_ocaml
open Orbit

let sandbox () =
  let model = ref (Session.make Scenario.Solar) in
  let stop_work = ref (fun () -> ()) in
  let render_pending = ref false in
  let schedule_render () =
    if not !render_pending then (
      render_pending := true;
      ignore (Dom_html.window##requestAnimationFrame (Js.wrap_callback (fun _ ->
        render_pending := false;
        Browser.render !model))))
  in
  let rec dispatch action =
    let previous = !model in
    let next = Session.update !model action in
    if next != previous then (
      model := next;
      (match previous.mode, next.mode with
       | Session.Replay _, Session.Setup ->
         !stop_work ();
         stop_work := (fun () -> ())
       | _ -> ());
      (match action with Session.Receive _ -> schedule_render () | _ -> Browser.render next);
      match previous.mode, next.mode with
      | Session.Setup, Session.Replay run ->
        stop_work := Driver.start ~timeline:next.timeline ~initial:next.initial.bodies ~track:run.track
          ~receive:(fun start data impacts -> dispatch (Session.Receive (start, data, impacts)))
          ~failed:(fun () -> dispatch Session.Calculation_failed)
      | Session.Replay _, Session.Replay run when Replay.complete run.track ->
        stop_work := (fun () -> ())
      | _ -> ())
  in
  Browser.bind ~model:(fun () -> !model) dispatch;
  Browser.render !model;
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () -> dispatch Session.Tick)) (Js.number_of_float 33.))

let () =
  match Comparison.from_query (Js.to_string Dom_html.window##.location##.search) with
  | Some setup -> Compare_view.start setup
  | None -> sandbox ()
