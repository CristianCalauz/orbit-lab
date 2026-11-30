open Js_of_ocaml
open Orbit
open Browser

let filter_id = "transit-trial-filter"
let trial_id = "transit-trial-number"
let share_button = "transit-trial-share"
let share_panel = "transit-trial-share-box"
let share_url = "transit-trial-url"
let share_status = "transit-trial-share-status"

let reveal () =
  attribute (get "transit-trial-inspector") "open" "";
  let summary = get "transit-trial-summary" in
  summary##scrollIntoView Js._true;
  summary##focus

let axis_bounds (trial : Photometry.inspected_trial) =
  match trial.target with
  | Photometry.Midpoint ->
    let limit = float_of_int Photometry.timing_limit in
    -.limit, limit
  | Photometry.Depth ->
    let extend (low, high) (fit : Photometry.inspected_fit) =
      List.fold_left (fun (low, high) (left, right) -> min low left, max high right)
        (min low fit.estimate, max high fit.estimate) fit.intervals
    in
    let initial = trial.truth, trial.truth in
    let low, high = List.fold_left extend initial
      (List.filter_map Fun.id [ trial.matching_interval; trial.selected_interval ]) in
    let padding = max 1. (0.06 *. (high -. low)) in
    low -. padding, high +. padding

let render level trial =
  let trial = Photometry.inspect_coverage_trial level trial in
  let low, high = axis_bounds trial in
  let position value = 100. *. (value -. low) /. (high -. low) in
  let name, number, axis_number, unit =
    match trial.target with
    | Photometry.Depth -> "depth", Printf.sprintf "%.1f", Printf.sprintf "%.0f", "ppm"
    | Photometry.Midpoint ->
      let minutes samples = samples *. Transit.hours (Transit.midpoint + 1) *. 60. in
      "midpoint", (fun samples -> Printf.sprintf "%+.1f" (minutes samples)),
      (fun samples -> Printf.sprintf "%+.0f" (minutes samples)), "min"
  in
  let render_fit id (fit : Photometry.inspected_fit option) =
    let track = get (id ^ "-track") in
    text track "";
    attribute track "style" (Printf.sprintf "--truth: %.4f%%" (position trial.truth));
    let mark kind left width =
      let node = Dom_html.createSpan document in
      attribute node "class" kind;
      attribute node "style" (Printf.sprintf "left: %.4f%%; width: %.4f%%" left width);
      add track node
    in
    match fit with
    | None ->
      set (id ^ "-estimate") "No midpoint estimate";
      set (id ^ "-interval") ""
    | Some fit ->
      let outcome = if fit.covers_truth then "Covers truth" else "Misses truth" in
      set (id ^ "-estimate") (Printf.sprintf "Estimate %s %s · %s" (number fit.estimate) unit outcome);
      let intervals = List.map (fun (left, right) ->
        mark "transit-trial-band" (position left) (position right -. position left);
        if left = right then number left else number left ^ " to " ^ number right) fit.intervals in
      mark "transit-trial-point" (position fit.estimate) 0.;
      set (id ^ "-interval") (Printf.sprintf "%s%% interval %s %s%s"
        (Photometry.coverage_level_key level) (String.concat ", " intervals) unit
        (if fit.at_limit then " · Reaches search limit" else ""))
  in
  set "transit-trial-truth" (Printf.sprintf "Simulated %s %s %s" name (number trial.truth) unit);
  set "transit-trial-low" (axis_number low ^ " " ^ unit);
  set "transit-trial-high" (axis_number high ^ " " ^ unit);
  render_fit "transit-trial-matching" trial.matching_interval;
  render_fit "transit-trial-selected" trial.selected_interval

let bind ~current_setup () =
  let data = ref None and sharing = ref false in
  let menu = select trial_id in
  let render_selected () =
    let selected =
      Option.bind !data (fun (level, trials) ->
        Option.bind (int_of_string_opt (get_select trial_id)) (fun number ->
          if number >= 1 && number <= Array.length trials then Some (level, number, trials.(number - 1)) else None))
    in
    hide "transit-trial-detail" (Option.is_none selected);
    Option.iter (fun (level, _, trial) -> render level trial) selected;
    if Option.is_none selected then sharing := false;
    let url =
      if !sharing then Option.bind selected (fun (_, number, _) ->
        Option.map Share_link.absolute (Transit.coverage_trial_query (current_setup ()) ~number))
      else None in
    hide share_panel (Option.is_none url);
    attribute (get share_button) "aria-expanded" (string_of_bool (Option.is_some url));
    let value = Option.value url ~default:"" in
    if Js.to_string (input share_url)##.value <> value then set share_status "";
    set_input share_url value
  in
  let refresh ?trial () =
    let previous = match trial with Some number -> string_of_int number | None -> get_select trial_id in
    let filter = get_select filter_id in
    let count = ref 0 and retained = ref false in
    text menu "";
    Option.iter (fun (level, trials) ->
      Array.iteri (fun index trial ->
        if filter = "all" || Photometry.coverage_outcome_key (Photometry.coverage_outcome level trial) = filter then (
          incr count;
          let value = string_of_int (index + 1) in
          let option = Dom_html.createOption document in
          option##.value := string value;
          text option ("Trial " ^ value);
          add menu option;
          if value = previous then retained := true)) trials) !data;
    if !retained then set_select trial_id previous;
    disable trial_id (!count = 0);
    set "transit-trial-filter-status" (if !count = 0 then "No trials with this outcome."
      else Printf.sprintf "%d %s" !count (if !count = 1 then "trial" else "trials"));
    render_selected ()
  in
  on (get filter_id) Dom_html.Event.change (fun _ -> refresh ());
  on menu Dom_html.Event.change (fun _ -> render_selected ());
  click share_button (fun () -> sharing := not !sharing; render_selected ());
  click "transit-trial-copy" (Share_link.copy ~input_id:share_url ~panel_id:share_panel ~status_id:share_status);
  fun ?trial updated ->
    data := updated;
    Option.iter (fun _ -> set_select filter_id "all") trial;
    refresh ?trial ()
