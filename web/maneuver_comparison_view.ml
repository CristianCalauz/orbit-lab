open Js_of_ocaml
open Orbit
open Browser

type run =
  { original : Replay.t
  ; comparison : Maneuver_comparison.t
  ; mutable cancel : unit -> unit
  }

let eligible (model : Session.t) =
  match model.mode, model.maneuver with
  | Replay replay, Some plan ->
    (match Replay.maneuver_event replay.track with
     | Some { outcome = Physics.Applied _; _ } -> Some (replay, plan)
     | _ -> None)
  | _ -> None

let same_track first second =
  match first, second with None, None -> true | Some a, Some b -> a == b | _ -> false

let bind ~model ~refresh dispatch =
  let panel = get "maneuver-comparison" in
  let owner = ref None and active = ref None in
  let failed = ref false and jump = ref None in
  let cancel () =
    Option.iter (fun run -> run.cancel ()) !active;
    active := None;
    hide "maneuver-comparison-readings" true;
    Maneuver_comparison_plot.reset ()
  in
  let start (model : Session.t) (replay : Session.replay) plan =
    let { Scenario.duration; intervals; _ } = model.timeline in
    let original = Replay.create ~duration ~intervals ~recipes:model.system.recipes model.initial in
    let comparison = Maneuver_comparison.create ~original ~modified:replay.track plan in
    let run = { original; comparison; cancel = (fun () -> ()) } in
    active := Some run;
    run.cancel <- Driver.start ~collision:model.collision ~maneuver:None
      ~timeline:model.timeline ~initial:model.initial.bodies ~track:original
      ~receive:(fun start data impacts maneuver ->
        if Replay.append ?maneuver original ~start ~impacts data then refresh ())
      ~failed:(fun () ->
        cancel ();
        failed := true;
        refresh ());
    run
  in
  let status message =
    set "maneuver-comparison-status" message;
    hide "maneuver-comparison-status" (message = "")
  in
  let paint model (replay : Session.replay) (plan : Physics.maneuver) run =
    let comparison = run.comparison in
    Maneuver_comparison.refresh comparison;
    let ready = Maneuver_comparison.available comparison in
    status (if not (Replay.complete run.original) then "Calculating the original replay…"
            else if not (Replay.complete replay.track) then "Waiting for the remaining frames in the modified replay…"
            else "");
    let chart = Option.is_some (Maneuver_comparison.bounds comparison) in
    hide "maneuver-comparison-readings" (not chart);
    if chart then Maneuver_comparison_plot.draw comparison ~frame:replay.index;
    let value = Maneuver_comparison.positions comparison ~frame:replay.index |> Maneuver_comparison.separation in
    set "maneuver-comparison-distance" (Option.fold ~none:"—" ~some:length value);
    let gap =
      if replay.index > ready then "Waiting for this frame in both replays."
      else if Option.is_none value then "The body is absent in at least one replay at this frame."
      else ""
    in
    set "maneuver-comparison-gap" gap;
    hide "maneuver-comparison-gap" (gap = "");
    let widest = Maneuver_comparison.widest comparison in
    disable "maneuver-comparison-widest" (Option.is_none widest);
    (match widest with
     | None ->
       set "maneuver-comparison-peak" "—";
       set "maneuver-comparison-time" ""
     | Some point ->
       let label = time model (Replay.time_at replay.track point.frame) in
       set "maneuver-comparison-peak" (length point.distance);
       set "maneuver-comparison-time" label;
       attribute (get "maneuver-comparison-widest") "title" ("Jump to " ^ label);
       jump := Some (point.frame, plan.body_id))
  in
  let render model =
    jump := None;
    let context = eligible model in
    let track = Option.map (fun ((replay : Session.replay), _) -> replay.track) context in
    if not (same_track track !owner) then (
      cancel ();
      failed := false;
      owner := track;
      panel##removeAttribute (string "open"));
    hide "maneuver-comparison" (Option.is_none context);
    match context with
    | Some (replay, plan) when Js.Opt.test (panel##getAttribute (string "open")) ->
      if !failed then status "The original replay stopped early. Reopen the comparison to retry."
      else
        let run = match !active with Some run -> run | None -> start model replay plan in
        paint model replay plan run
    | _ ->
      (match !active with Some run when not (Replay.complete run.original) -> cancel () | _ -> ());
      failed := false
  in
  on panel (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  on Dom_html.window Dom_html.Event.resize (fun _ -> render (model ()));
  click "maneuver-comparison-widest" (fun () ->
    Option.iter (fun (frame, body) -> dispatch (Session.Jump (frame, body))) !jump);
  render
