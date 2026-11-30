open Js_of_ocaml
open Orbit
open Browser

type run =
  { original : Replay.t
  ; comparison : Maneuver_comparison.t
  ; includes_earlier : bool
  ; mutable cancel : unit -> unit
  }

let eligible (model : Session.t) =
  match model.mode with
  | Replay replay when model.maneuvers <> [] ->
    let applied = List.filter (fun (plan : Physics.maneuver) ->
      match Replay.maneuver_event replay.track ~frame:plan.frame with
      | Some { outcome = Physics.Applied _; _ } -> true
      | _ -> false) model.maneuvers in
    Some (replay, applied)
  | _ -> None

let bind ~model ~refresh dispatch =
  let panel = get "maneuver-comparison" in
  let owner = ref None and active = ref None in
  let failed = ref false and jump = ref None in
  let chosen = ref None and previous_menu = ref [] in
  let cancel () =
    Option.iter (fun run -> run.cancel ()) !active;
    active := None;
    hide "maneuver-comparison-readings" true;
    Maneuver_comparison_plot.reset ()
  in
  let start (model : Session.t) (replay : Session.replay) (plan : Physics.maneuver) =
    let { Scenario.duration; intervals; _ } = model.timeline in
    let maneuvers = List.filter (fun (earlier : Physics.maneuver) -> earlier.frame < plan.frame) model.maneuvers in
    let original = Replay.create ~maneuvers ~duration ~intervals ~recipes:model.system.recipes model.initial in
    let comparison = Maneuver_comparison.create ~original ~modified:replay.track plan in
    let run = { original; comparison; includes_earlier = maneuvers <> []; cancel = (fun () -> ()) } in
    active := Some run;
    run.cancel <- Driver.start ~collision:model.collision ~maneuvers
      ~timeline:model.timeline ~initial:model.initial.bodies ~track:original
      ~receive:(fun start data impacts maneuvers ->
        if Replay.append ~maneuvers original ~start ~impacts data then refresh ())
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
    status (if not (Replay.complete run.original) then
              if run.includes_earlier then "Calculating the replay with earlier maneuvers…" else "Calculating the original replay…"
            else if not (Replay.complete replay.track) then "Waiting for the remaining frames in the modified replay…"
            else "");
    set "maneuver-comparison-reference-label"
      (if run.includes_earlier then "Earlier maneuvers only" else "Original trajectory");
    set "maneuver-comparison-modified-label"
      (if List.length model.Session.maneuvers > 1 then "Full sequence" else "With maneuver");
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
      chosen := None;
      previous_menu := [];
      owner := track;
      panel##removeAttribute (string "open"));
    hide "maneuver-comparison" (match context with Some (_, _ :: _) -> false | _ -> true);
    let multiple = match model.Session.maneuvers with _ :: _ :: _ -> true | _ -> false in
    hide "maneuver-comparison-scope" (not multiple);
    set "maneuver-comparison-title" (if multiple then "Compare maneuvers" else "Compare with original");
    match context with
    | Some (replay, ((first : Physics.maneuver) :: _ as plans)) when Js.Opt.test (panel##getAttribute (string "open")) ->
      let menu = List.map (fun (plan : Physics.maneuver) -> plan.frame) plans in
      let plan =
        match List.find_opt (fun (plan : Physics.maneuver) -> Some plan.frame = !chosen) plans with
        | Some plan -> plan
        | None -> first
      in
      chosen := Some plan.frame;
      if menu <> !previous_menu then (
        previous_menu := menu;
        let select_node = select "maneuver-comparison-choice" in
        text select_node "";
        List.iter (fun (choice : Physics.maneuver) ->
          let option = Dom_html.createOption document in
          option##.value := string (string_of_int choice.frame);
          let label = time model (Replay.time_at replay.track choice.frame) in
          text option (Printf.sprintf "%s · %s · frame %d"
            (maneuver_body_name model (Some replay.track) choice.body_id) label choice.frame);
          add select_node option) plans);
      set_select "maneuver-comparison-choice" (string_of_int plan.frame);
      if !failed then status "The reference replay stopped early. Reopen the comparison to retry."
      else
        let run = match !active with Some run -> run | None -> start model replay plan in
        paint model replay plan run
    | _ ->
      (match !active with Some run when not (Replay.complete run.original) -> cancel () | _ -> ());
      failed := false
  in
  on panel (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  on Dom_html.window Dom_html.Event.resize (fun _ -> render (model ()));
  on (select "maneuver-comparison-choice") Dom_html.Event.change (fun _ ->
    let choice = int_of_string_opt (get_select "maneuver-comparison-choice") in
    if choice <> !chosen then (
      cancel ();
      failed := false;
      chosen := choice;
      render (model ())));
  click "maneuver-comparison-widest" (fun () ->
    Option.iter (fun (frame, body) -> dispatch (Session.Jump (frame, body))) !jump);
  render
