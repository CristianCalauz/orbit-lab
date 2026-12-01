open Js_of_ocaml
open Orbit
open Browser

let distance_in_km_label km =
  if km >= 1e6 then Printf.sprintf "%.3fM km" (km /. 1e6)
  else if km >= 1000. then Printf.sprintf "%.1fk km" (km /. 1000.)
  else if km >= 1. then Printf.sprintf "%.1f km" km
  else Printf.sprintf "%.0f m" (1000. *. km)

let distance_label au = distance_in_km_label (Materials.kilometers au)

let tolerance_label km =
  if km < 1. then Printf.sprintf "%.3g km" km else distance_in_km_label km

let signed_label value magnitude =
  if value = 0. || magnitude = "0 m" || magnitude = "0" then magnitude
  else (if value < 0. then "−" else "+") ^ magnitude

let kepler_peak_label component km =
  let magnitude = distance_in_km_label (abs_float km) in
  if component = Accuracy.Total then magnitude else signed_label km magnitude

let retrace_distance_label au =
  let meters = 1000. *. Materials.kilometers au in
  if meters = 0. then "0 m"
  else if meters < 0.001 then Printf.sprintf "%.3g µm" (1e6 *. meters)
  else if meters < 1. then Printf.sprintf "%.3g mm" (1000. *. meters)
  else if meters < 1000. then Printf.sprintf "%.3g m" meters
  else if meters < 1e7 then Printf.sprintf "%.4g km" (meters /. 1000.)
  else if meters < 1e9 then Printf.sprintf "%.4gk km" (meters /. 1e6)
  else Printf.sprintf "%.4gM km" (meters /. 1e9)

let growth_label = function
  | None -> "—"
  | Some rate ->
    let sign = if rate > 0. then "+" else if rate < 0. then "−" else "" in
    let magnitude = abs_float rate in
    sign ^ (if magnitude >= 1e4 && magnitude < 1e6 then Printf.sprintf "%.0f" magnitude else Printf.sprintf "%.4g" magnitude)

let percent_label value = Printf.sprintf "%.3g%%" value

let objective_label = function
  | Accuracy.Position_error -> "Peak position error"
  | Accuracy.Energy_drift -> "Peak energy drift"

let objective_value = function
  | Accuracy.Position_error -> distance_label
  | Accuracy.Energy_drift -> percent_label

let magnitude_label metric value =
  match metric with
  | Accuracy.Eccentricity when value < 1e-12 -> "0"
  | Accuracy.Eccentricity -> Printf.sprintf "%.4g" value
  | Accuracy.Energy_change | Accuracy.Angular_momentum_change -> percent_label value
  | _ -> distance_label value

let error_label metric = function
  | None -> "—"
  | Some value ->
    let magnitude = magnitude_label metric (abs_float value) in
    if metric = Accuracy.Distance || metric = Accuracy.Kepler_phase then magnitude
    else signed_label value magnitude

let replay_metric (setup : Accuracy.setup) =
  if setup.metric = Accuracy.Kepler_phase then Accuracy.component_metric setup.kepler_component else setup.metric

let conservation_name = function
  | Accuracy.Energy_change -> Some "Energy"
  | Accuracy.Angular_momentum_change -> Some "Angular momentum"
  | _ -> None

type phase_data =
  | Single_phase of Accuracy.phase_cycle array * float
  | Matched_phase of (Accuracy.phase_work_run * Accuracy.phase_work_run)

let append_work_result row ~component ~context ~solver ~run ~meets ~label ~open_replay =
  let (run : Accuracy.component_work_sample) = run in
  let resolution = Accuracy.resolution_to_show run.steps in
  let peak = Accuracy.component_peak component run.peaks in
  let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
  let replay = if Accuracy.steps resolution = run.steps then "" else " in the half-step column" in
  let cell = Dom_html.createTd document in
  let content = Dom_html.createDiv document in
  let button = Dom_html.createButton document in
  attribute cell "data-meets" (string_of_bool meets);
  attribute content "class" "accuracy-component-plan-run";
  if label <> "" then (
    let status = Dom_html.createSpan document in
    attribute status "class" "field-note";
    attribute status (if meets then "data-within" else "data-closest") "";
    text status label;
    add content status);
  attribute button "class" "button small";
  attribute button "type" "button";
  attribute button "aria-label"
    (Printf.sprintf "Open %s at %s and %d steps per orbit%s" name context run.steps replay);
  text button (Printf.sprintf "%d steps" run.steps);
  on button Dom_html.Event.click (fun _ -> open_replay resolution peak.frame);
  add content button;
  let detail value =
    let item = Dom_html.createSpan document in
    text item value;
    add content item in
  detail (Printf.sprintf "%d evals" run.evaluations);
  detail (kepler_peak_label component peak.value);
  add cell content;
  add row cell;
  cell

let append_share_cap_margin parent margin =
  let note = Dom_html.createSpan document in
  let status, label =
    if margin = 0L then "exact", "At cap"
    else
      let enough = margin > 0L in
      let count = if enough then margin else Int64.neg margin in
      let status, relation = if enough then "spare", "to spare" else "short", "short" in
      status, Printf.sprintf "%Ld eval%s %s" count (if count = 1L then "" else "s") relation in
  attribute note "class" "accuracy-share-cost-cap-margin";
  attribute note "data-cap-balance" status;
  text note label;
  add parent note

let append_share_result row ~horizon ~component ~solver ~context ~status ~notes ?(action = "Open") ?length_label ?cap_margin
    (point : Accuracy.exposure_breakpoint) ~open_replay =
  let run = point.work_run and exposure = point.work_exposure in
  let replay = Accuracy.exposure_replay ~component run exposure in
  let resolution = Accuracy.resolution_to_show run.steps in
  let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
  let target = if exposure.excursions = [] then "its peak error" else "its first crossing" in
  let column = if Accuracy.steps resolution = run.steps then "" else " in the half-step column" in
  let cell = Dom_html.createTd document and content = Dom_html.createDiv document in
  let button = Dom_html.createButton document in
  let detail label =
    let span = Dom_html.createSpan document in
    text span label;
    add content span;
    span in
  attribute cell "data-result" status;
  attribute content "class" "accuracy-component-plan-run";
  attribute button "type" "button";
  attribute button "class" "button small";
  attribute button "aria-label" (Printf.sprintf "%s %s at %s and %s%s" action name context target column);
  let button_text, work = match length_label with
    | None -> Printf.sprintf "%d evals" run.evaluations, Printf.sprintf "%d steps per orbit" run.steps
    | Some label -> label, Printf.sprintf "%d steps · %d evals" run.steps run.evaluations in
  text button button_text;
  on button Dom_html.Event.click (fun _ -> open_replay resolution replay.frame);
  add content button;
  let share = detail (Printf.sprintf "%.3f%% above" (Accuracy.exposure_percent ~horizon exposure)) in
  attribute share "title" (Printf.sprintf "%d of %d saved intervals" exposure.above_intervals (Accuracy.intervals horizon));
  ignore (detail work);
  List.iter (fun note -> attribute (detail note) "data-share-status" "") notes;
  Option.iter (append_share_cap_margin content) cap_margin;
  add cell content;
  add row cell

let render_work_curve_rows ?(by_target = false) table (setup : Accuracy.setup) ~format_share ~action ~open_replay (leapfrog, rk4) =
  text table "";
  let horizon = setup.horizon and component = setup.kepler_component in
  let add_series solver points =
    let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
    let active = if by_target then
        Option.bind setup.max_above_percent (fun maximum ->
          Accuracy.required_work_at_target points ~horizon ~maximum
          |> Option.map (fun (point : Accuracy.exposure_breakpoint) -> point.work_run.evaluations))
      else Option.bind setup.force_budget (fun cap ->
        Array.fold_left (fun active (point : Accuracy.exposure_breakpoint) ->
          let work = point.work_run.evaluations in
          if cap >= Int64.of_int work then Some work else active) None points) in
    Array.iter (fun (point : Accuracy.exposure_breakpoint) ->
      let run = point.work_run and exposure = point.work_exposure in
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      let threshold = Dom_html.createTd document and result = Dom_html.createTd document in
      let details = Dom_html.createDiv document and measure = Dom_html.createSpan document in
      let steps = Dom_html.createSpan document and button = Dom_html.createButton document in
      let cap = Int64.of_int run.evaluations and percent = Accuracy.exposure_percent ~horizon exposure in
      let replay = Accuracy.exposure_replay ~component run exposure in
      let resolution = Accuracy.resolution_to_show run.steps in
      let target = if exposure.excursions = [] then "its peak error" else "its first crossing" in
      let column = if Accuracy.steps resolution = run.steps then "" else " in the half-step column" in
      if active = Some run.evaluations then attribute row "data-current" "";
      attribute heading "scope" "row";
      text heading name;
      attribute button "type" "button";
      attribute button "class" "button small";
      attribute button "aria-label" (Printf.sprintf "%s and open %s at %s%s" (action cap percent) name target column);
      let work = Int64.to_string cap and share = format_share percent in
      let interval_count = Printf.sprintf "%d of %d saved intervals" exposure.above_intervals (Accuracy.intervals horizon) in
      if by_target then (
        text button share;
        attribute button "title" (Accuracy.budget_key percent ^ "% · " ^ interval_count);
        text measure (work ^ " evals"))
      else (
        text button work;
        attribute measure "title" interval_count;
        text measure share);
      on button Dom_html.Event.click (fun _ -> open_replay solver resolution replay.frame cap percent);
      attribute details "class" "accuracy-component-plan-run";
      text steps (Printf.sprintf "%d steps/orbit" run.steps);
      add threshold button;
      add details measure;
      add details steps;
      add result details;
      add row heading;
      add row threshold;
      add row result;
      add table row) points in
  add_series Accuracy.Leapfrog leapfrog;
  add_series Accuracy.Rk4 rk4

let start (setup : Accuracy.setup) =
  let selection = ref setup in
  let studies = ref (Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape) in
  let study_pair () =
    let leapfrog, rk4 = !studies in
    match (!selection).solver with Accuracy.Leapfrog -> leapfrog, rk4 | Accuracy.Rk4 -> rk4, leapfrog in
  let result = ref (Accuracy.comparison (fst (study_pair ())) setup.resolution) in
  let retrace_cache = ref None in
  let phase_cache = ref None in
  let eccentricity_cache = ref None in
  let eccentricity_rows = ref None in
  let work_cache = Accuracy.create_kepler_work_cache () in
  let tolerance_results = ref [||] in
  let tolerance_curve_cache = ref None in
  let horizon_results = ref [||] in
  let exposure_results = ref [||] in
  let exposure_sweep_results = ref [||] in
  let force_exposure_cache = ref None in
  let share_work_cache = ref None in
  let share_target_results = ref [||] in
  let share_horizon_cache = ref None in
  let share_horizon_curve_cache = ref None in
  let share_cap_curve_cache = ref None in
  let share_cost_results = ref [||] in
  let share_requirements_results = ref [||] in
  let share_horizon_results = ref [||] in
  let share_horizon_sweep_results = ref [||] in
  let horizon_sweep_results = ref [||] in
  let turnaround_cache = ref None in
  let forward_last () = Accuracy.intervals (!selection).horizon in
  let turnaround_frame () = Accuracy.turnaround_frame !selection in
  let last_frame () = if (!selection).round_trip then turnaround_frame () else forward_last () in
  let return_pass () =
    match !retrace_cache with
    | Some cached -> cached
    | None ->
      let returned = Accuracy.retrace ~turnaround:(turnaround_frame ()) (fst (study_pair ())) (!selection).resolution in
      retrace_cache := Some returned;
      returned in
  let default_frame = if setup.round_trip then 0 else Accuracy.error_peak_frame (replay_metric setup) (!result).coarse in
  let frame = ref (Option.value setup.frame ~default:default_frame) in
  let playing = ref false and sharing = ref false in
  let budget_id = "accuracy-budget" and replay_id = "accuracy-budget-replay" in
  let force_id = "accuracy-force-budget" and force_replay_id = "accuracy-force-replay" in
  let replay_choice = ref None in
  let force_choice = ref None in
  let turnaround_id = "accuracy-turnaround" in
  let phase_step_id = "accuracy-phase-step" in
  let component_id = "accuracy-kepler-component" in
  let eccentricity_component_id = "accuracy-eccentricity-component" in
  let tolerance_id = "accuracy-component-tolerance" in
  let tolerance_shape_id = "accuracy-tolerance-shape" in
  let share_curve_shape_id = "accuracy-share-curve-shape" in
  let linked_shape_ids = [ tolerance_shape_id; share_curve_shape_id; "accuracy-share-cost-shape" ] in
  let share_cap_horizon_id = "accuracy-share-cap-horizon" in
  let requirements_horizon_id = "accuracy-eccentricity-requirements-horizon" in
  let linked_horizon_ids = [ share_cap_horizon_id; requirements_horizon_id; "accuracy-share-cost-horizon" ] in
  let horizon_tolerance_id = "accuracy-horizon-tolerance" in
  let horizon_force_id = "accuracy-horizon-force" in
  let share_cost_force_id = "accuracy-share-cost-force" in
  let force_input_ids = [ force_id; horizon_force_id; share_cost_force_id ] in
  let max_above_id = "accuracy-max-above" in
  let share_cost_baseline_id = "accuracy-share-cost-baseline" in
  let share_cost_stricter_id = "accuracy-share-cost-stricter" in
  let share_cost_summary_fragment = "#accuracy-share-cost-summary" in
  let share_cost_cap_summary_fragment = "#accuracy-share-cost-cap-summary" in
  let share_cost_cap_cases_fragment = "#accuracy-share-cost-cap-cases" in
  let share_cost_cap_curve_fragment = Accuracy_csv.share_cost_cap_curve_fragment in
  let share_cost_cap_changes_fragment = Accuracy_csv.share_cost_cap_changes_fragment in
  let cap_compare_tolerance_id = "accuracy-share-cost-cap-compare-tolerance" in
  let cap_compare_tolerance = ref (
    Query.parse (Js.to_string Dom_html.window##.location##.search)
    |> List.assoc_opt Accuracy_csv.share_cost_compare_tolerance_key
    |> fun value -> Option.bind value Accuracy.budget_of_key) in
  let share_cost_relative_fragment = "#accuracy-share-cost-relative" in
  let share_cost_rank_id = "accuracy-share-cost-ranking" in
  let share_cost_sweep_measure_id = "accuracy-share-cost-sweep-measure" in
  let work_curve_view_id = "accuracy-work-curve-view" in
  let work_by_share_fragment = "#accuracy-work-by-share" in
  let location_fragment () = Js.to_string Dom_html.window##.location##.hash in
  let replay_crossings_fragment = Accuracy_csv.replay_crossings_fragment in
  let share_replay_crossings = ref (List.mem (location_fragment ())
    [ replay_crossings_fragment; Accuracy_csv.replay_solver_comparison_fragment ]) in
  let replay_half_step_id = "accuracy-replay-crossings-compare" in
  let show_replay_half_step = ref (
    List.assoc_opt Accuracy_csv.replay_half_step_key (Query.parse (Js.to_string Dom_html.window##.location##.search))
    = Some "1") in
  let replay_crossings_cache = ref None in
  let disagreement_sweep_cache = ref None in
  let disagreement_cap_cache = ref None in
  let work_by_share = ref (location_fragment () = work_by_share_fragment) in
  let relative_cost_query = "shareCostMetric" in
  let relative_cost_link =
    List.assoc_opt relative_cost_query (Query.parse (Js.to_string Dom_html.window##.location##.search)) = Some "percent" in
  let share_cost_ranking = ref
    (if location_fragment () = share_cost_relative_fragment || relative_cost_link
     then Accuracy.Percentage_increase else Accuracy.Added_evaluations) in
  let cost_sweep_view_id = "accuracy-share-cost-view" in
  let cost_by_length = ref (location_fragment () = Accuracy_csv.share_cost_length_fragment) in
  let share_cost_filter_id = "accuracy-share-cost-filter" in
  let filter_of_key = function
    | "within" -> Accuracy.Stricter_within_cap
    | "over" -> Accuracy.Stricter_over_cap
    | "missing" -> Accuracy.Stricter_missing
    | _ -> Accuracy.All_results in
  let filter_key = function
    | Accuracy.Stricter_within_cap -> "within"
    | Accuracy.Stricter_over_cap -> "over"
    | Accuracy.Stricter_missing -> "missing"
    | Accuracy.All_results -> "all" in
  let filter_query = "shareCostFilter" in
  let share_cost_filter =
    Query.parse (Js.to_string Dom_html.window##.location##.search) |> List.assoc_opt filter_query
    |> Option.fold ~none:Accuracy.All_results ~some:filter_of_key |> ref in
  let cap_cases_query = "shareCostCases" and cap_solver_query = "shareCostCaseSolver" in
  let cap_cases = ref (
    let fields = Query.parse (Js.to_string Dom_html.window##.location##.search) in
    match List.assoc_opt cap_cases_query fields |> Option.map filter_of_key with
    | Some (Accuracy.Stricter_within_cap | Accuracy.Stricter_over_cap | Accuracy.Stricter_missing as filter) ->
      let solver = match List.assoc_opt cap_solver_query fields with
        | Some "leapfrog" -> Some Accuracy.Leapfrog
        | Some "rk4" -> Some Accuracy.Rk4
        | _ -> None in
      Some (filter, solver)
    | _ -> None) in
  let cap_solver_name = function Some Accuracy.Leapfrog -> "Leapfrog" | Some Accuracy.Rk4 -> "RK4" | None -> "All solvers" in
  let cap_case_label = function
    | Accuracy.Stricter_within_cap -> "Within cap"
    | Accuracy.Stricter_over_cap -> "Over cap"
    | Accuracy.Stricter_missing -> "No tested fit"
    | Accuracy.All_results -> "All results" in
  let cap_count_button_id filter solver =
    let solver_key = Option.fold ~none:"total" ~some:Accuracy.solver_key solver in
    "accuracy-share-cost-cap-summary-" ^ solver_key ^ "-" ^ filter_key filter ^ "-button" in
  let cap_cases_suffix filter solver =
    "&" ^ cap_cases_query ^ "=" ^ filter_key filter
    ^ Option.fold ~none:"" ~some:(fun solver -> "&" ^ cap_solver_query ^ "=" ^ Accuracy.solver_key solver) solver
    ^ share_cost_cap_cases_fragment in
  let visible_share_cost_suffix () =
    let metric = if !share_cost_ranking = Accuracy.Percentage_increase then "&" ^ relative_cost_query ^ "=percent" else "" in
    let anchor = if !cost_by_length then Accuracy_csv.share_cost_length_fragment else Accuracy_csv.share_cost_sweep_fragment in
    metric ^ "&" ^ filter_query ^ "=" ^ filter_key !share_cost_filter ^ anchor in
  let snapshot () = { !selection with frame = Some !frame } in
  let growth_view () = (!selection).round_trip && (!selection).return_view = Accuracy.Error_growth in
  let kepler_phase () = not (!selection).round_trip && (!selection).metric = Accuracy.Kepler_phase in
  let component_error_label = function
    | Accuracy.Total -> "Total position error"
    | Accuracy.Radial_component -> "Radial error"
    | Accuracy.Transverse_component -> "Transverse error" in
  let signed_kepler () = kepler_phase () && (!selection).kepler_component <> Accuracy.Total in
  let phase_visible () = growth_view () || kepler_phase () in
  let phase_key () =
    let setup = !selection in
    let forward = kepler_phase () in
    let view = if forward then Accuracy.Matched_work else setup.phase_view in
    let integration = if view = Accuracy.Matched_work then None else Some (setup.solver, setup.resolution) in
    let component = if forward then Some setup.kepler_component else None in
    setup.shape, setup.horizon, last_frame (), component, view, integration
  in
  let update_error_labels () =
    let metric = replay_metric !selection in
    let returning = (!selection).round_trip in
    let conservation = conservation_name metric in
    let title, description, current, peak =
      if growth_view () then "Retrace error growth", "Signed change in mismatch (km/day)", "Current growth (km/day)", "Fastest growth (km/day)"
      else if returning then "Retrace error", "Meters from matching forward frame", "Current position mismatch", "Peak position mismatch"
      else match metric with
      | Accuracy.Distance | Accuracy.Kepler_phase ->
        "Position error", "Distance from reference in km", "Current position error", "Peak position error"
      | Accuracy.Radial ->
        "Radial error", "Signed km · Positive outward", "Current radial error", "Peak radial magnitude"
      | Accuracy.Transverse ->
        "Transverse error", "Signed km · Positive toward increasing angle", "Current transverse error", "Peak transverse magnitude"
      | Accuracy.Semimajor_axis ->
        let description = Printf.sprintf "Signed km · Reference %.3g AU" Accuracy.reference_semimajor_axis in
        "Semimajor axis drift", description, "Current axis drift", "Peak axis drift magnitude"
      | Accuracy.Eccentricity ->
        let description = Printf.sprintf "Unitless · Reference e = %.1f" (Accuracy.eccentricity (!selection).shape) in
        "Eccentricity drift", description, "Current eccentricity drift", "Peak eccentricity drift magnitude"
      | Accuracy.Energy_change ->
        "Energy drift", "Signed % of initial energy magnitude", "Current energy drift", "Peak energy drift magnitude"
      | Accuracy.Angular_momentum_change ->
        "Angular momentum drift", "Signed % of initial magnitude", "Current angular momentum drift", "Peak angular momentum drift magnitude"
    in
    let orbits = Accuracy.orbits (!selection).horizon in
    set "accuracy-error-heading"
      (if returning && last_frame () < forward_last () then
        Printf.sprintf "%s over %.1f days" title (Accuracy.elapsed_days (last_frame ()))
      else if orbits = 1 then title ^ " over one orbit" else Printf.sprintf "%s over %d reference orbits" title orbits);
    set "accuracy-error-description" description;
    set "accuracy-current-heading" current;
    set "accuracy-peak-heading" peak;
    set "accuracy-energy-heading" (if returning then "Final position error" else Option.fold ~none:"Peak energy drift"
      ~some:(fun name -> "Run-end " ^ String.lowercase_ascii name ^ " drift") conservation);
    set "accuracy-results-heading" (if returning then "Round-trip measurements" else Option.fold ~none:"Measured error"
      ~some:(fun name -> name ^ " measurements") conservation);
    set "accuracy-peak" (if growth_view () then "Fastest growth" else if signed_kepler () then "Peak magnitude"
      else if Option.is_some conservation then "Peak drift" else "Peak error");
    set "accuracy-orbit-heading" (if returning then "Return paths" else "Orbital paths");
    attribute (get "accuracy-orbit") "aria-label" (if returning then
      "Returning paths and the Kepler orbit. The markers follow elapsed return time."
      else "Orbital paths with a marker at the current position for each run.");
    set "accuracy-time-heading" (if returning then "Return time" else "Elapsed time");
    attribute (get "accuracy-playhead") "aria-label" (if returning then "Elapsed return time" else "Elapsed time");
    set "accuracy-start" (if returning then "Turnaround" else "Start");
    set "accuracy-end" (if returning then "Return end" else "Run end");
    set "accuracy-work-heading" (if returning then "Force evaluations per pass" else "Force evaluations");
    set "accuracy-export" (if returning then "Download return CSV" else "Download replay CSV");
    hide "accuracy-return-velocity-row" (not returning);
    hide "accuracy-growth-angle-row" (not (growth_view ()));
    hide "accuracy-phase" (not (phase_visible ()));
    hide "accuracy-eccentricity-sweep" (not (kepler_phase ()));
    hide "accuracy-component-planner" (not (kepler_phase ()));
    hide "accuracy-horizon-planner" (not (kepler_phase ()));
    hide "accuracy-crossings" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km
      || Option.is_none (!selection).force_budget);
    hide "accuracy-horizon-sweep" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km
      || Option.is_none (!selection).force_budget);
    hide "accuracy-exposure-sweep" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km
      || Option.is_none (!selection).force_budget);
    hide "accuracy-force-exposure" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km);
    hide "accuracy-share-target" (not (kepler_phase ()));
    let hide_share_horizons = not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km
      || Option.is_none (!selection).max_above_percent || Option.is_none (!selection).force_budget in
    hide "accuracy-share-horizons" hide_share_horizons;
    hide "accuracy-share-horizon-sweep" hide_share_horizons;
    hide "accuracy-share-horizon-curve" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km
      || Option.is_none (!selection).force_budget);
    hide "accuracy-share-cap-curve" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km);
    hide "accuracy-share-cost" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km);
    let hide_requirements = not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km
      || Option.is_none (!selection).max_above_percent in
    hide "accuracy-share-requirements" hide_requirements;
    hide "accuracy-eccentricity-requirements" hide_requirements;
    hide "accuracy-tolerance-curve" (not (kepler_phase ()) || Option.is_none (!selection).component_tolerance_km);
    attribute (get "accuracy-error") "aria-label" (title ^ " over the selected run. " ^ description)
  in
  let show_turnaround frame =
    let label = Printf.sprintf "%.1f days" (Accuracy.elapsed_days frame) in
    set "accuracy-turnaround-time" label;
    attribute (get turnaround_id) "aria-valuetext" label;
    attribute (get turnaround_id) "style"
      (Printf.sprintf "--progress: %.4f%%" (100. *. float_of_int (frame - 1) /. float_of_int (forward_last () - 1)))
  in
  let update_timeline () =
    hide "accuracy-turnaround-control" (not (!selection).round_trip);
    attribute (get turnaround_id) "max" (string_of_int (forward_last ()));
    set_input turnaround_id (string_of_int (turnaround_frame ()));
    show_turnaround (turnaround_frame ());
    attribute (get "accuracy-playhead") "max" (string_of_int (last_frame ()));
    set "accuracy-export-count" (Printf.sprintf "%d data rows" (2 * (last_frame () + 1)));
    update_error_labels ()
  in
  let budget_text id = Js.to_string (input id)##.value |> String.trim in
  let render_force_plan objective =
    let plan = Option.map (fun limit -> Accuracy.force_plan ~objective ~limit !studies) (!selection).force_budget in
    let best = Option.bind plan (fun (value : Accuracy.force_plan) -> value.best) in
    let invalid = Option.is_none plan && budget_text force_id <> "" in
    force_choice := best;
    attribute (get force_id) "aria-invalid" (string_of_bool invalid);
    hide force_replay_id (Option.is_none best);
    hide "accuracy-force-table" (Option.is_none best);
    set "accuracy-force-peak" (objective_label objective);
    set "accuracy-force-result" (match plan, best with
      | _, Some sample ->
        let solver = match sample.solver with Accuracy.Leapfrog -> "Leapfrog" | Accuracy.Rk4 -> "RK4" in
        let metric = match objective with Accuracy.Position_error -> "error" | Accuracy.Energy_drift -> "energy drift" in
        Printf.sprintf "%s has the lowest measured %s within this budget." solver metric
      | Some _, None -> "No tested run fits this budget."
      | None, None -> if invalid then "Enter a positive whole number of force evaluations." else "");
    let update_row solver (sample : Accuracy.work_sample option) =
      let id = "accuracy-force-" ^ Accuracy.solver_key solver in
      flag id "data-best" (Option.is_some sample && sample = best);
      let cell suffix format = set (id ^ "-" ^ suffix) (Option.fold ~none:"—" ~some:format sample) in
      cell "steps" (fun run -> string_of_int run.steps);
      cell "count" (fun run -> string_of_int run.evaluations);
      cell "error" (fun run -> objective_value objective run.objective_peak)
    in
    update_row Accuracy.Leapfrog (Option.bind plan (fun value -> value.leapfrog));
    update_row Accuracy.Rk4 (Option.bind plan (fun value -> value.rk4))
  in
  let render_sweep () =
    let study, other = study_pair () in
    let { Accuracy.solver; horizon; axis; objective; _ } = !selection in
    let samples = Accuracy.convergence ~objective study in
    let position = objective = Accuracy.Position_error in
    let heading_suffix, horizontal_label, column = match axis with
      | Accuracy.Steps_per_orbit -> " by resolution", "Steps per orbit", "Order from previous"
      | Accuracy.Force_evaluations -> " by work", "Force evaluations over the full run", "Force evaluations" in
    let unit_label = if position then "peak error in km" else "peak energy drift in %" in
    set "accuracy-convergence-heading" (objective_label objective ^ heading_suffix);
    set "accuracy-sweep-axis-label" (horizontal_label ^ " and " ^ unit_label ^ ", both on log scales");
    set "accuracy-sweep-detail" column;
    set "accuracy-sweep-peak" (if position then "Peak error" else objective_label objective);
    set "accuracy-sweep-note" (if position then
      "The sweep table and error budget follow the selected solver. The convergence guide passes through its finest measured error."
      else "The sweep table shows peak energy drift. The kilometer budget uses peak position error.");
    attribute (get "accuracy-convergence") "aria-label"
      ("Logarithmic chart of leapfrog and RK4 " ^ unit_label ^ " by " ^ String.lowercase_ascii horizontal_label ^ ".");
    hide "accuracy-guide-key" (not position);
    set "accuracy-order-guide" (match solver with Accuracy.Leapfrog -> "Second-order guide" | Accuracy.Rk4 -> "Fourth-order guide");
    let budget_km = (!selection).budget_km in
    let plotted_budget = if position then budget_km else None in
    let recommendation =
      Option.bind budget_km (fun limit -> Accuracy.resolution_within_budget ~budget_km:limit samples) in
    let invalid = Option.is_none budget_km && budget_text budget_id <> "" in
    attribute (get budget_id) "aria-invalid" (string_of_bool invalid);
    set "accuracy-budget-result" (match budget_km, recommendation with
      | _, Some sample -> Printf.sprintf "%d is the fewest tested steps per orbit within budget. Peak error is %s."
          sample.steps (distance_label sample.peak_error)
      | Some _, None ->
        let best = Array.fold_left (fun lowest (sample : Accuracy.convergence_sample) ->
          min lowest sample.peak_error) infinity samples in
        "Budget is below every measured peak. Lowest measured error is " ^ distance_label best ^ "."
      | None, None -> if invalid then "Enter a positive number in kilometers." else "");
    replay_choice := Option.map (fun (sample : Accuracy.convergence_sample) -> Accuracy.resolution_to_show sample.steps) recommendation;
    hide replay_id (Option.is_none !replay_choice);
    Option.iter (fun resolution ->
      let count = Accuracy.steps resolution in
      set replay_id (Printf.sprintf "Show %d and %d steps" count (count * 2))) !replay_choice;
    hide "accuracy-budget-column" (Option.is_none plotted_budget);
    hide "accuracy-budget-key" (Option.is_none plotted_budget);
    let force_budget = (!selection).force_budget in
    hide "accuracy-force-key" (axis <> Accuracy.Force_evaluations || Option.is_none force_budget);
    let selected_steps = Accuracy.steps (!selection).resolution in
    let rows = get "accuracy-sweep-rows" in
    text rows "";
    Array.iter (fun (sample : Accuracy.convergence_sample) ->
      let row = Dom_html.createTr document in
      let heading = Dom_html.createTh document in
      let pair =
        if sample.steps = selected_steps then "selected step"
        else if sample.steps = 2 * selected_steps then "half step"
        else "" in
      attribute heading "scope" "row";
      if pair <> "" then (
        attribute row "data-pair" pair;
        attribute heading "aria-label" (Printf.sprintf "%d steps, %s" sample.steps pair));
      text heading (string_of_int sample.steps);
      add row heading;
      let cell value =
        let node = Dom_html.createTd document in
        text node value;
        add row node
      in
      cell (objective_value objective sample.objective_peak);
      cell (match axis with
        | Accuracy.Steps_per_orbit -> Option.fold ~none:"—" ~some:(Printf.sprintf "%.2f") sample.observed_order
        | Accuracy.Force_evaluations -> string_of_int (Accuracy.force_evaluations solver horizon sample.steps));
      Option.iter (fun limit ->
        let meets = Accuracy.meets_budget ~budget_km:limit sample in
        attribute row "data-budget" (if meets then "within" else "over");
        cell (if meets then "Within" else "Over")) plotted_budget;
      add rows row) samples;
    render_force_plan objective;
    Accuracy_plot.convergence samples ~other_samples:(Accuracy.convergence ~objective other) ~solver ~horizon ~axis ~objective
      ~selected_steps ~budget_km:plotted_budget ~force_budget
  in
  let render_share () =
    hide "accuracy-share-box" (not !sharing);
    attribute (get "accuracy-share") "aria-expanded" (string_of_bool !sharing);
    if !sharing then (
      let compare_tolerance =
        if kepler_phase () && Option.is_some (!selection).component_tolerance_km
        then !cap_compare_tolerance else None in
      let fragment =
        if kepler_phase () && Option.is_some (!selection).component_tolerance_km then (
          if !share_replay_crossings && Option.is_some compare_tolerance then replay_crossings_fragment
          else match !cap_cases with
          | Some (filter, solver) when Option.is_some (!selection).share_targets ->
            cap_cases_suffix filter solver
          | _ when location_fragment () = share_cost_cap_changes_fragment && Option.is_some compare_tolerance
                   && Option.is_some (!selection).share_targets ->
            share_cost_cap_changes_fragment
          | _ when (location_fragment () = share_cost_cap_curve_fragment || Option.is_some compare_tolerance)
                   && Option.is_some (!selection).share_targets ->
            share_cost_cap_curve_fragment
          | _ when (location_fragment () = share_cost_cap_summary_fragment || location_fragment () = share_cost_cap_cases_fragment)
                   && Option.is_some (!selection).share_targets ->
            share_cost_cap_summary_fragment
          | _ ->
          if !share_cost_filter <> Accuracy.All_results && Option.is_some (!selection).share_targets then visible_share_cost_suffix ()
          else if !share_cost_ranking = Accuracy.Percentage_increase && Option.is_some (!selection).share_targets then
            if !cost_by_length then "&" ^ relative_cost_query ^ "=percent" ^ Accuracy_csv.share_cost_length_fragment
            else if location_fragment () = Accuracy_csv.share_cost_sweep_fragment
                 || location_fragment () = Accuracy_csv.share_cost_length_fragment then
              "&" ^ relative_cost_query ^ "=percent" ^ Accuracy_csv.share_cost_sweep_fragment
            else share_cost_relative_fragment
          else if (location_fragment () = share_cost_summary_fragment || location_fragment () = share_cost_relative_fragment)
               && Option.is_some (!selection).share_targets
          then share_cost_summary_fragment
          else if !cost_by_length && Option.is_some (!selection).share_targets then Accuracy_csv.share_cost_length_fragment
          else if location_fragment () = Accuracy_csv.share_cost_sweep_fragment
               || location_fragment () = Accuracy_csv.share_cost_length_fragment then Accuracy_csv.share_cost_sweep_fragment
          else if location_fragment () = Accuracy_csv.share_cost_fragment then Accuracy_csv.share_cost_fragment
          else if !work_by_share then work_by_share_fragment else "")
        else "" in
      let url = Share_link.absolute (Accuracy.query (snapshot ())
        ^ Accuracy_csv.share_cost_compare_tolerance_suffix compare_tolerance
        ^ Accuracy_csv.replay_half_step_suffix (!show_replay_half_step && Option.is_some compare_tolerance) ^ fragment) in
      if Js.to_string (input "accuracy-url")##.value <> url then set "accuracy-share-status" "";
      set_input "accuracy-url" url)
  in
  let draw_phase_chart () =
    match !phase_cache with
    | Some (key, data, rows) when phase_visible () && key = phase_key () ->
      let forward = kepler_phase () in
      let stride = Accuracy.intervals_per_orbit in
      let matched_frame = if forward then !frame else turnaround_frame () - !frame in
      let orbit = matched_frame / stride and sample = matched_frame mod stride in
      let active_points =
        if forward then
          let points = if orbit < Array.length rows then [ orbit, sample ] else [] in
          if sample = 0 && orbit > 0 then (orbit - 1, stride) :: points else points
        else if !frame > 0 then [ orbit, sample ] else [] in
      let draw id (cycles : Accuracy.phase_cycle array) magnitude =
        let current = List.map (fun (index, sample) -> index, cycles.(index).points.(sample)) active_points in
        Accuracy_plot.phase_chart id cycles ~signed:(not forward || signed_kepler ()) ~magnitude ~current in
      Array.iteri (fun index row ->
        let active = List.exists (fun (orbit, _) -> index = orbit) active_points in
        if active <> Js.to_bool (row##hasAttribute (string "data-current")) then
          if active then attribute row "data-current" "" else row##removeAttribute (string "data-current")) rows;
      (match data with
      | Single_phase (cycles, magnitude) -> draw "accuracy-phase-chart" cycles magnitude
      | Matched_phase (leapfrog, rk4) ->
        let shared = max leapfrog.magnitude rk4.magnitude in
        draw "accuracy-phase-chart" leapfrog.cycles (if forward then shared else leapfrog.magnitude);
        draw "accuracy-phase-rk4-chart" rk4.cycles (if forward then shared else rk4.magnitude))
    | _ -> ()
  in
  let replay_tolerance_key (setup : Accuracy.setup) primary comparison =
    setup.shape, setup.horizon, setup.kepler_component, primary, comparison in
  let replay_crossings_key (setup : Accuracy.setup) primary comparison =
    replay_tolerance_key setup primary comparison, setup.solver, setup.resolution, !show_replay_half_step in
  let disagreement_resolution_id resolution =
    Printf.sprintf "accuracy-replay-resolution-%d" (Accuracy.steps resolution) in
  let disagreement_solver_id solver resolution =
    Printf.sprintf "accuracy-replay-solver-%s-%d" (Accuracy.solver_key solver) (Accuracy.steps resolution) in
  let comparison_solvers = [ Accuracy.Leapfrog; Accuracy.Rk4 ] in
  let render_disagreement_cap (setup : Accuracy.setup) =
    let key = setup.solver, setup.horizon, setup.force_budget in
    if !disagreement_cap_cache <> Some key then (
      let cap = setup.force_budget in
      let label = match cap with
        | None -> "No force cap set"
        | Some cap -> Printf.sprintf "Force cap · %Ld %s" cap (if cap = 1L then "evaluation" else "evaluations") in
      set "accuracy-replay-resolution-cap" label;
      set "accuracy-replay-solver-cap" label;
      let set_fit id (work : Accuracy.replay_pair_work) =
        let id = id ^ "-fit" in
        hide id (Option.is_none work.cap_fit);
        Option.iter (fun status ->
          let key, label = match status with
            | Accuracy.Both_within_cap -> "both", "Both within cap"
            | Accuracy.Selected_step_only -> "selected", "Selected step only"
            | Accuracy.Both_over_cap -> "neither", "Both over cap" in
          attribute (get id) "data-cap-fit" key;
          set id label) work.cap_fit in
      List.iter (fun resolution ->
        set_fit (disagreement_resolution_id resolution) (Accuracy.replay_pair_work setup resolution);
        List.iter (fun solver ->
          set_fit (disagreement_solver_id solver resolution)
            (Accuracy.replay_pair_work { setup with solver } resolution)) comparison_solvers) Accuracy.resolutions;
      disagreement_cap_cache := Some key)
  in
  let render_disagreement_sweep (setup : Accuracy.setup) ~primary ~comparison ~last =
    let key = replay_tolerance_key setup primary comparison in
    let render_counts id ~solver_table solver samples =
      let work_label = if solver_table then " evals" else "" in
      let share count = 100. *. float_of_int count /. float_of_int last in
      let set_tolerance id differing both_above both_within =
        if solver_table then (
          set id (Printf.sprintf "%d disagree" differing);
          set (id ^ "-both-above") (Printf.sprintf "%d both above" both_above);
          set (id ^ "-both-within") (Printf.sprintf "%d both within" both_within);
          attribute (get id) "style" (Printf.sprintf "--within-end:%.6f%%;--disagree-end:%.6f%%"
            (share both_within) (share (both_within + differing))))
        else (
          set id (Printf.sprintf "%d / %d" differing last);
          attribute (get id) "style" (Printf.sprintf "--interval-share:%.6f%%" (share differing))) in
      List.iter (fun (row : Accuracy.replay_disagreement_sample) ->
        let id = id row.resolution in
        let work = Accuracy.replay_pair_work { setup with solver } row.resolution in
        set_tolerance (id ^ "-primary") row.primary_intervals row.primary_both_above_intervals row.primary_both_within_intervals;
        set_tolerance (id ^ "-comparison") row.comparison_intervals row.comparison_both_above_intervals row.comparison_both_within_intervals;
        set (id ^ "-work") (Printf.sprintf "%d / %d%s" work.selected_evaluations work.half_step_evaluations work_label)) samples in
    let by_solver = match !disagreement_sweep_cache with
      | Some (cached, by_solver) when cached = key -> by_solver
      | _ ->
        let leapfrog, rk4 = !studies in
        let measure = Accuracy.replay_disagreement_sweep ~component:setup.kepler_component ~primary ~comparison in
        let by_solver = [ Accuracy.Leapfrog, measure leapfrog; Accuracy.Rk4, measure rk4 ] in
        set "accuracy-replay-solver-limits" (Printf.sprintf "Primary %s · Comparison %s"
          (tolerance_label primary) (tolerance_label comparison));
        set "accuracy-replay-solver-context" (Printf.sprintf "Eccentricity %s · %d %s · %s · %d saved intervals"
          (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon)
          (if setup.horizon = Accuracy.One_orbit then "orbit" else "orbits")
          (component_error_label setup.kepler_component) last);
        List.iter (fun (solver, samples) ->
          render_counts (disagreement_solver_id solver) ~solver_table:true solver samples) by_solver;
        disagreement_sweep_cache := Some (key, by_solver);
        by_solver in
    render_counts disagreement_resolution_id ~solver_table:false setup.solver (List.assoc setup.solver by_solver);
    let mark_current id current =
      flag id "data-current" current;
      attribute (get (id ^ "-open")) "aria-current" (string_of_bool current) in
    List.iter (fun resolution ->
      let current = resolution = setup.resolution in
      mark_current (disagreement_resolution_id resolution) current;
      List.iter (fun solver ->
        mark_current (disagreement_solver_id solver resolution) (current && solver = setup.solver)) comparison_solvers)
      Accuracy.resolutions
  in
  let rec render () =
    let metric = replay_metric !selection in
    let retrace = if (!selection).round_trip then Some (return_pass ()) else None in
    let render_run suffix (run : Accuracy.run) =
      set ("accuracy-current-" ^ suffix) (error_label metric (Accuracy.error_value metric run.readings.(!frame)));
      let peak = Accuracy.peak_magnitude metric run in
      set ("accuracy-peak-" ^ suffix) (Option.fold ~none:"—" ~some:(magnitude_label metric) peak);
      let summary = match metric with
        | Accuracy.Energy_change | Accuracy.Angular_momentum_change ->
          error_label metric (Accuracy.error_value metric run.readings.(last_frame ()))
        | _ -> percent_label run.peak_energy_drift in
      set ("accuracy-energy-" ^ suffix) summary;
      peak
    in
    let count = Accuracy.steps (!selection).resolution in
    let render_return suffix steps (run : Accuracy.return_run) =
      let final = run.samples.(last_frame ()) in
      set ("accuracy-energy-" ^ suffix) (retrace_distance_label final.position_error);
      set ("accuracy-return-velocity-" ^ suffix) (Printf.sprintf "%.3g m/s" (Accuracy.meters_per_second final.velocity_error));
      if growth_view () then (
        let peak = Accuracy.return_growth run run.growth_peak_frame in
        let angle = Accuracy.reference_angle !result (turnaround_frame () - run.growth_peak_frame) in
        let angle_id = "accuracy-growth-angle-" ^ suffix in
        set angle_id (Printf.sprintf "%.1f°" angle);
        attribute (get angle_id) "aria-label"
          (Printf.sprintf "Jump to fastest growth at %.1f degrees for %d steps per orbit" angle steps);
        set ("accuracy-current-" ^ suffix) (growth_label (Accuracy.return_growth run !frame));
        set ("accuracy-peak-" ^ suffix) (growth_label peak);
        peak)
      else (
        let peak = run.samples.(run.return_peak_frame).position_error in
        set ("accuracy-current-" ^ suffix) (retrace_distance_label run.samples.(!frame).position_error);
        set ("accuracy-peak-" ^ suffix) (retrace_distance_label peak);
        Some peak) in
    let peaks = match retrace with
      | Some returned -> render_return "coarse" count returned.coarse_return, render_return "fine" (2 * count) returned.fine_return
      | None -> render_run "coarse" (!result).coarse, render_run "fine" (!result).fine in
    let peak_ratio = match peaks with
      | Some coarse, Some fine when fine > 0. -> Printf.sprintf "%.2f×" (coarse /. fine)
      | _ -> "—" in
    set "accuracy-reduction" peak_ratio;
    set "accuracy-coarse-label" (Printf.sprintf "%d steps" count);
    set "accuracy-fine-label" (Printf.sprintf "%d steps" (2 * count));
    let evaluations steps =
      let count = if (!selection).round_trip then
          Accuracy.force_evaluations_through_frame (!selection).solver (last_frame ()) steps
        else Accuracy.force_evaluations (!selection).solver (!selection).horizon steps in
      string_of_int count in
    set "accuracy-work-coarse" (evaluations count);
    set "accuracy-work-fine" (evaluations (2 * count));
    let label = Printf.sprintf "%.1f days" (Accuracy.elapsed_days !frame) in
    set "accuracy-time" label;
    attribute (get "accuracy-playhead") "aria-valuetext" label;
    attribute (get "accuracy-playhead") "style"
      (Printf.sprintf "--progress: %.4f%%" (100. *. float_of_int !frame /. float_of_int (last_frame ())));
    set_input "accuracy-playhead" (string_of_int !frame);
    set "accuracy-play" (if !playing then "Pause" else if !frame = last_frame () then
      (if Option.is_some retrace then "Play return" else "Play from start") else "Play");
    render_share ();
    Accuracy_plot.orbit !result ~retrace ~frame:!frame;
    Accuracy_plot.error_chart !result ~metric ~return_view:(!selection).return_view ~retrace ~frame:!frame;
    draw_phase_chart ();
    render_replay_crossings ()
  and seek index =
    playing := false;
    frame := max 0 (min index (last_frame ()));
    render ()
  and render_replay_crossings () =
    let setup = !selection in
    match setup.component_tolerance_km, !cap_compare_tolerance with
    | Some primary, Some comparison when kepler_phase () ->
      hide "accuracy-replay-crossings" false;
      let key = replay_crossings_key setup primary comparison in
      let last = last_frame () in
      let exposures, half_step, disagreements = match !replay_crossings_cache with
        | Some (cached, exposures, half_step, disagreements) when cached = key -> exposures, half_step, disagreements
        | _ ->
          let exposures = Accuracy.replay_tolerance_exposures !result ~component:setup.kepler_component ~primary ~comparison in
          let half_step = if !show_replay_half_step then
              Some (Accuracy.replay_tolerance_exposures ~half_step:true !result ~component:setup.kepler_component ~primary ~comparison)
            else None in
          let disagreements = Option.map (fun (half_primary, half_comparison) ->
            let selected_primary, selected_comparison = exposures in
            let compare = Accuracy.tolerance_disagreements ~total_intervals:last in
            compare selected_primary half_primary, compare selected_comparison half_comparison) half_step in
          replay_crossings_cache := Some (key, exposures, half_step, disagreements);
          let orbits = Accuracy.orbits setup.horizon in
          let steps = Accuracy.steps setup.resolution in
          let step_label = if Option.is_some half_step then "" else Printf.sprintf " · %d steps per orbit" steps in
          set "accuracy-replay-crossings-context" (Printf.sprintf "%s · Eccentricity %s · %d %s%s · %s"
            (cap_solver_name (Some setup.solver)) (Accuracy.shape_key setup.shape) orbits
            (if orbits = 1 then "orbit" else "orbits") step_label (component_error_label setup.kepler_component));
          set "accuracy-replay-crossings-selected-title" (Printf.sprintf "Selected step · %d steps per orbit" steps);
          set "accuracy-replay-crossings-half-title" (Printf.sprintf "Half step · %d steps per orbit" (2 * steps));
          hide "accuracy-replay-crossings-selected-title" (Option.is_none half_step);
          hide "accuracy-replay-crossings-half" (Option.is_none half_step);
          set "accuracy-replay-crossings-events-summary" (if Option.is_some half_step
            then "Jump to selected-step crossings and returns" else "Jump to crossings and returns");
          let add_jump cell label frame =
            let button = Dom_html.createButton document in
            attribute button "type" "button";
            attribute button "class" "button small";
            attribute button "aria-label" (Printf.sprintf "Jump to %s at frame %d" label frame);
            text button (Printf.sprintf "%.1f d" (Accuracy.elapsed_days frame));
            on button Dom_html.Event.click (fun _ ->
              share_replay_crossings := true;
              seek frame);
            add cell button in
          let disagreement_rows = get "accuracy-replay-disagreement-rows" in
          text disagreement_rows "";
          hide "accuracy-replay-disagreements" (Option.is_none disagreements);
          let no_disagreements = match disagreements with Some ([], []) | None -> true | _ -> false in
          hide "accuracy-replay-disagreement-windows" no_disagreements;
          disable "accuracy-replay-disagreement-export" no_disagreements;
          Option.iter (fun (primary_windows, comparison_windows) ->
            render_disagreement_sweep setup ~primary ~comparison ~last;
            let add_windows name id windows =
              let count = Accuracy.disagreement_interval_count windows in
              set id (Printf.sprintf "%s · %d of %d intervals differ" name count last);
              List.iter (fun (window : Accuracy.tolerance_disagreement) ->
                let row = Dom_html.createTr document and heading = Dom_html.createTh document in
                attribute heading "scope" "row";
                text heading name;
                add row heading;
                let above = Dom_html.createTd document in
                text above (match window.above with
                  | Accuracy.Selected_step_above -> "Selected step"
                  | Accuracy.Half_step_above -> "Half step");
                add row above;
                let add_boundary label frame =
                  let cell = Dom_html.createTd document in
                  add_jump cell (String.lowercase_ascii name ^ " disagreement " ^ label) frame;
                  add row cell in
                add_boundary "start" window.start_frame;
                add_boundary "end boundary" window.end_frame;
                add disagreement_rows row) windows in
            add_windows "Primary" "accuracy-replay-disagreement-primary" primary_windows;
            add_windows "Comparison" "accuracy-replay-disagreement-comparison" comparison_windows) disagreements;
          let add_exposure rows name id limit (exposure : Accuracy.tolerance_exposure) =
            set id (Printf.sprintf "%s %s · %d of %d intervals above"
              name (tolerance_label limit) exposure.above_intervals last);
            List.iter (fun (excursion : Accuracy.tolerance_excursion) ->
              let row = Dom_html.createTr document and heading = Dom_html.createTh document in
              attribute heading "scope" "row";
              text heading name;
              add row heading;
              let add_event event sample =
                let cell = Dom_html.createTd document in
                (match sample with
                 | None -> text cell "Still above at end"
                 | Some (point : Accuracy.phase_sample) ->
                   add_jump cell (String.lowercase_ascii name ^ " " ^ event) point.frame);
                add row cell in
              add_event "crossing" (Some excursion.crossing);
              add_event "return" excursion.recovery;
              add rows row) exposure.excursions in
          let add_run prefix (base, comparison_run) =
            let rows = get (prefix ^ "-rows") in
            text rows "";
            add_exposure rows "Primary" (prefix ^ "-primary") primary base;
            add_exposure rows "Comparison" (prefix ^ "-comparison") comparison comparison_run;
            let empty = base.Accuracy.excursions = [] && comparison_run.Accuracy.excursions = [] in
            hide (prefix ^ "-events") empty;
            empty in
          let selected_empty = add_run "accuracy-replay-crossings" exposures in
          let half_empty = match half_step with
            | Some run -> add_run "accuracy-replay-crossings-half" run
            | None ->
              hide "accuracy-replay-crossings-half-events" true;
              text (get "accuracy-replay-crossings-half-rows") "";
              true in
          disable "accuracy-replay-crossings-export" (selected_empty && half_empty);
          exposures, half_step, disagreements in
      if Option.is_some disagreements then render_disagreement_cap setup;
      let draw id exposures = Accuracy_plot.replay_crossing_chart id exposures ~disagreements ~last ~frame:!frame in
      draw "accuracy-replay-crossings-chart" exposures;
      Option.iter (draw "accuracy-replay-crossings-half-chart") half_step
    | _ -> hide "accuracy-replay-crossings" true
  in
  let update_phase_step_labels () =
    let count = Accuracy.steps (!selection).resolution in
    set "accuracy-phase-selected" (Printf.sprintf "%d steps per orbit" count);
    set "accuracy-phase-half" (Printf.sprintf "%d steps per orbit" (2 * count))
  in
  let select_study shape resolution horizon solver =
    if shape <> (!selection).shape || horizon <> (!selection).horizon then
      studies := Accuracy.solver_sweeps ~horizon shape;
    let turnaround = match (!selection).turnaround with
      | Some frame when frame < Accuracy.intervals horizon -> Some frame
      | _ -> None in
    selection := { !selection with shape; resolution; horizon; solver; turnaround };
    List.iter (fun id -> set_select id (Accuracy.shape_key shape)) linked_shape_ids;
    List.iter (fun id -> set_select id (string_of_int (Accuracy.orbits horizon))) linked_horizon_ids;
    result := Accuracy.comparison (fst (study_pair ())) resolution;
    retrace_cache := None;
    turnaround_cache := None;
    update_timeline ();
    update_phase_step_labels ();
    render_sweep ()
  in
  let rec render_phase_panel () =
    if phase_visible () then (
      let key = phase_key () in
      if not (Option.fold ~none:false ~some:(fun (cached, _, _) -> cached = key) !phase_cache) then (
        let forward = kepler_phase () in
        let component = (!selection).kepler_component in
        let signed = signed_kepler () in
        let data = if forward then Matched_phase (Accuracy.matched_kepler_phase ~component !studies)
          else match (!selection).phase_view with
          | Accuracy.Matched_work -> Matched_phase (Accuracy.matched_phase_work ~turnaround:(turnaround_frame ()) !studies)
          | view ->
            let returned = return_pass () in
            let run = if view = Accuracy.Half_step then returned.fine_return else returned.coarse_return in
            Single_phase (Accuracy.phase_cycles !result run, run.growth_peak_magnitude) in
        let matched = forward || (!selection).phase_view = Accuracy.Matched_work in
        flag "accuracy-phase" "data-matched" matched;
        hide "accuracy-phase-controls" forward;
        hide "accuracy-kepler-component-controls" (not forward);
        hide "accuracy-phase-leapfrog-heading" (not matched);
        hide "accuracy-phase-rk4-plot" (not matched);
        hide "accuracy-phase-export-controls" (not matched);
        let quantity, axis = match component with
          | Accuracy.Total -> "error", "Position error in km"
          | Accuracy.Radial_component -> "radial error", "Signed radial km · Positive outward"
          | Accuracy.Transverse_component -> "transverse error", "Signed transverse km · Positive toward increasing angle" in
        set "accuracy-phase-chart-heading" (if forward then "Kepler " ^ quantity ^ " by reference angle" else "Error growth by reference angle");
        set "accuracy-phase-peak-first" (if forward then "Leapfrog peak error" else if matched then "Leapfrog peak (km/day)" else "Peak rate (km/day)");
        set "accuracy-phase-peak-second" (if forward then "RK4 peak error" else if matched then "RK4 peak (km/day)" else "Reference angle");
        set "accuracy-phase-hint" (if signed then "Choose an angle to open the largest error by magnitude in that orbit."
          else if forward then "Choose an angle to open that solver’s forward replay."
          else "Choose an angle to jump to its peak. The return visits higher-numbered orbits first.");
        let axis_note = "Angle from periapsis · Signed growth in km/day" in
        set "accuracy-phase-axis-note" (if forward then "Angle from periapsis · " ^ axis ^ " · Shared vertical scale"
          else if matched then axis_note ^ " · Each chart has its own vertical scale" else axis_note);
        attribute (get "accuracy-phase-chart") "aria-label"
          (if forward then "Leapfrog " ^ quantity ^ " in kilometers from the Kepler reference, one curve per orbit."
          else if matched then "Leapfrog signed growth rate by matched forward reference angle, one curve per orbit."
          else "Signed growth rate by matched forward reference angle, one curve per orbit. The dashed marker follows the replay.");
        attribute (get "accuracy-phase-rk4-chart") "aria-label"
          (if forward then "RK4 " ^ quantity ^ " in kilometers from the Kepler reference, one curve per orbit."
          else "RK4 signed growth rate by matched forward reference angle, one curve per orbit.");
        let cycles = match data with
          | Single_phase (cycles, _) -> cycles
          | Matched_phase (leapfrog, rk4) ->
            let work (run : Accuracy.phase_work_run) = Printf.sprintf "%d steps per orbit · %d force evaluations%s"
              (Accuracy.steps run.resolution) run.evaluations (if forward then "" else " per pass") in
            set "accuracy-phase-leapfrog-work" (work leapfrog);
            set "accuracy-phase-rk4-work" (work rk4);
            leapfrog.cycles in
        let table = get "accuracy-phase-rows" in
        text table "";
        let rows = Array.mapi (fun orbit (cycle : Accuracy.phase_cycle) ->
          let row = Dom_html.createTr document in
          let title = Dom_html.createTh document in
          let swatch = Dom_html.createSpan document in
          let number = Dom_html.createSpan document in
          let partial = Array.length cycle.points < Accuracy.intervals_per_orbit in
          attribute title "scope" "row";
          attribute swatch "aria-hidden" "true";
          attribute swatch "class" "phase-dot";
          attribute swatch "style" ("background-color: " ^ Accuracy_plot.phase_color orbit);
          text number (Printf.sprintf "%d%s" (orbit + 1) (if partial then " (partial)" else ""));
          add title swatch;
          add title number;
          add row title;
          let jump (peak : Accuracy.phase_sample) target =
            let button = Dom_html.createButton document in
            let method_name = Option.fold ~none:"" ~some:(fun (run : Accuracy.phase_work_run) ->
              if run.solver = Accuracy.Leapfrog then " Leapfrog" else " RK4") target in
            attribute button "class" "button small";
            attribute button "type" "button";
            attribute button "aria-label" (Printf.sprintf "Jump to orbit %d%s peak at %.1f degrees" (orbit + 1) method_name peak.angle);
            text button (Printf.sprintf "%.1f°" peak.angle);
            on button Dom_html.Event.click (fun _ ->
              Option.iter (fun (run : Accuracy.phase_work_run) ->
                if run.solver <> (!selection).solver || run.resolution <> (!selection).resolution then (
                  set_select "accuracy-solver" (Accuracy.solver_key run.solver);
                  set_select "accuracy-steps" (string_of_int (Accuracy.steps run.resolution));
                  select_study (!selection).shape run.resolution (!selection).horizon run.solver;
                  render_turnaround_sweep ())) target;
              seek peak.frame;
              (get "accuracy-playhead")##focus);
            button in
          let peak (cycle : Accuracy.phase_cycle) = cycle.points.(cycle.peak_index) in
          (match data with
          | Single_phase _ ->
            let sample = peak cycle in
            let value = Dom_html.createTd document in
            let angle = Dom_html.createTd document in
            text value (growth_label (Some sample.value));
            add angle (jump sample None);
            add row value;
            add row angle
          | Matched_phase (leapfrog, rk4) ->
            List.iter (fun (run : Accuracy.phase_work_run) ->
              let sample = peak run.cycles.(orbit) in
              let cell = Dom_html.createTd document in
              let content = Dom_html.createDiv document in
              let value = Dom_html.createSpan document in
              attribute content "class" "accuracy-phase-peak";
              let label = if forward then kepler_peak_label component sample.value
                else growth_label (Some sample.value) in
              text value label;
              add content value;
              add content (jump sample (Some run));
              add cell content;
              add row cell) [ leapfrog; rk4 ]);
          add table row;
          row) cycles in
        phase_cache := Some (key, data, rows));
      draw_phase_chart ())
  and render_turnaround_selection () =
    if (!selection).round_trip then
      Option.iter (fun (samples, buttons) ->
        let turnaround = turnaround_frame () in
        Array.iteri (fun index button ->
          attribute button "aria-current" (string_of_bool (samples.(index).Accuracy.turn_frame = turnaround))) buttons;
        Accuracy_plot.turnaround_chart samples ~turnaround) !turnaround_cache
  and choose_turnaround index return_frame =
    if index <> turnaround_frame () then (
      let turnaround = if index = forward_last () then None else Some index in
      selection := { !selection with turnaround };
      retrace_cache := None;
      update_timeline ());
    seek return_frame;
    render_phase_panel ();
    render_turnaround_selection ()
  and render_turnaround_sweep () =
    hide "accuracy-turnaround-sweep" (not (!selection).round_trip);
    if (!selection).round_trip then (
      if Option.is_none !turnaround_cache then (
        let resolution = (!selection).resolution in
        let count = Accuracy.steps resolution in
        let samples = Accuracy.turnaround_sweep (fst (study_pair ())) resolution in
        let rows = get "accuracy-turnaround-rows" in
        text rows "";
        set "accuracy-turnaround-coarse" (Printf.sprintf "%d steps" count);
        set "accuracy-turnaround-fine" (Printf.sprintf "%d steps" (2 * count));
        let buttons = Array.map (fun (sample : Accuracy.turnaround_sample) ->
          let row = Dom_html.createTr document in
          let heading = Dom_html.createTh document in
          let button = Dom_html.createButton document in
          button##.className := string "button small";
          attribute button "type" "button";
          text button (Printf.sprintf "%.1f days" (Accuracy.elapsed_days sample.turn_frame));
          on button Dom_html.Event.click (fun _ ->
            choose_turnaround sample.turn_frame sample.turn_frame;
            (get "accuracy-playhead")##focus);
          attribute heading "scope" "row";
          add heading button;
          add row heading;
          List.iter (fun (reading : Accuracy.return_sample) ->
            let cell = Dom_html.createTd document in
            text cell (retrace_distance_label reading.position_error);
            add row cell) [ sample.coarse_end; sample.fine_end ];
          add rows row;
          button) samples in
        turnaround_cache := Some (samples, buttons));
      render_turnaround_selection ())
  in
  let eccentricity_samples horizon =
    match !eccentricity_cache with
    | Some (cached, samples) when cached = horizon -> samples
    | _ ->
      let samples = Accuracy.kepler_eccentricity_sweep ~horizon in
      eccentricity_cache := Some (horizon, samples);
      samples
  in
  let open_kepler_peak ?horizon shape solver resolution frame =
    let horizon = Option.value horizon ~default:(!selection).horizon in
    set_select "accuracy-shape" (Accuracy.shape_key shape);
    set_select "accuracy-steps" (string_of_int (Accuracy.steps resolution));
    set_select "accuracy-solver" (Accuracy.solver_key solver);
    set_select "accuracy-horizon" (string_of_int (Accuracy.orbits horizon));
    select_study shape resolution horizon solver;
    seek frame;
    render_phase_panel ()
  in
  let set_tolerance_inputs value =
    set_input tolerance_id value;
    set_input horizon_tolerance_id value
  in
  let set_force_inputs value = List.iter (fun id -> set_input id value) force_input_ids in
  let tolerance_curve_key (setup : Accuracy.setup) = setup.shape, setup.horizon, setup.kepler_component in
  let draw_tolerance_curve () =
    let setup = !selection in
    match !tolerance_curve_cache, setup.component_tolerance_km with
    | Some (key, curves), Some limit when kepler_phase () && key = tolerance_curve_key setup ->
      set "accuracy-tolerance-current" ("Current tolerance " ^ tolerance_label limit);
      Accuracy_plot.tolerance_chart curves ~horizon:setup.horizon ~limit
    | _ -> ()
  in
  let draw_horizon_sweep () =
    if kepler_phase () && Array.length !horizon_sweep_results > 0 then
      Accuracy_plot.horizon_sweep_chart !horizon_sweep_results ~active:(!selection).shape
  in
  let draw_crossings () =
    if kepler_phase () && Array.length !exposure_results > 0 then
      Accuracy_plot.crossing_chart !exposure_results ~active:(!selection).horizon
  in
  let draw_exposure_sweep () =
    if kepler_phase () && Array.length !exposure_sweep_results > 0 then
      Accuracy_plot.exposure_sweep_chart !exposure_sweep_results ~active:(!selection).shape ~horizon:(!selection).horizon
  in
  let force_exposure_key (setup : Accuracy.setup) =
    setup.shape, setup.horizon, setup.kepler_component, setup.component_tolerance_km in
  let draw_force_exposure () =
    let setup = !selection in
    match !force_exposure_cache with
    | Some (key, curves) when kepler_phase () && key = force_exposure_key setup ->
      Accuracy_plot.force_exposure_chart curves ~horizon:setup.horizon ~force_budget:setup.force_budget
    | _ -> ()
  in
  let draw_share_target () =
    if kepler_phase () && Array.length !share_target_results > 0 then
      Accuracy_plot.share_target_chart !share_target_results ~active:(!selection).shape ~horizon:(!selection).horizon
  in
  let draw_share_horizons () =
    match (!selection).max_above_percent with
    | Some maximum when kepler_phase () && Array.length !share_horizon_results > 0 ->
      Accuracy_plot.share_horizon_chart !share_horizon_results ~active:(!selection).horizon ~maximum
    | _ -> ()
  in
  let draw_share_horizon_sweep () =
    if kepler_phase () && Array.length !share_horizon_sweep_results > 0 then
      Accuracy_plot.share_horizon_sweep_chart !share_horizon_sweep_results ~active:(!selection).shape
  in
  let share_horizon_curve_key (setup : Accuracy.setup) =
    setup.shape, setup.kepler_component, setup.component_tolerance_km, setup.force_budget in
  let draw_share_horizon_curve () =
    let setup = !selection in
    match !share_horizon_curve_cache with
    | Some (key, curves) when kepler_phase () && key = share_horizon_curve_key setup ->
      Accuracy_plot.share_horizon_curve_chart curves ~target:setup.max_above_percent
    | _ -> ()
  in
  let draw_share_cap_curve () =
    let setup = !selection in
    match !share_cap_curve_cache with
    | Some (key, curves) when kepler_phase () && key = force_exposure_key setup ->
      Accuracy_plot.share_cap_curve_chart curves ~horizon:setup.horizon ~force_budget:setup.force_budget
        ~target:setup.max_above_percent ~by_target:!work_by_share
    | _ -> ()
  in
  let share_cost_for_length horizon =
    Array.find_opt (fun (candidate, _) -> candidate = horizon) !share_cost_results |> Option.fold ~none:[||] ~some:snd in
  let share_cost_for_shape shape samples =
    Array.find_opt (fun (sample : Accuracy.eccentricity_share_cost) -> sample.shape = shape) samples in
  let share_cost_lengths shape =
    Array.to_list !share_cost_results |> List.filter_map (fun (horizon, samples) ->
      Option.map (fun sample -> horizon, sample) (share_cost_for_shape shape samples)) |> Array.of_list in
  let share_cost_sweep_rows (setup : Accuracy.setup) =
    if !cost_by_length then share_cost_lengths setup.shape
    else Array.map (fun sample -> setup.horizon, sample) (share_cost_for_length setup.horizon) in
  let filtered_share_cost_rows ?solver ~filter (setup : Accuracy.setup) rows =
    let include_fit candidate result =
      if (Option.is_none solver || solver = Some candidate)
         && Accuracy.share_cost_matches ~filter ~force_cap:setup.force_budget result
      then Some result else None in
    Array.to_list rows |> List.filter_map (fun (horizon, (sample : Accuracy.eccentricity_share_cost)) ->
      let leapfrog = include_fit Accuracy.Leapfrog sample.leapfrog_cost
      and rk4 = include_fit Accuracy.Rk4 sample.rk4_cost in
      if Option.is_none leapfrog && Option.is_none rk4 then None else Some (horizon, sample.shape, leapfrog, rk4))
    |> Array.of_list in
  let share_cost_solver_count rows =
    Array.fold_left (fun count (_, _, leapfrog, rk4) ->
      count + (if Option.is_some leapfrog then 1 else 0) + (if Option.is_some rk4 then 1 else 0)) 0 rows in
  let share_cost_cap_case_rows setup filter solver =
    Array.to_list !share_cost_results
    |> List.map (fun (horizon, samples) -> Array.map (fun sample -> horizon, sample) samples)
    |> Array.concat
    |> filtered_share_cost_rows ?solver ~filter setup in
  let share_cost_case_total () =
    Array.fold_left (fun count (_, samples) -> count + 2 * Array.length samples) 0 !share_cost_results in
  let cap_comparison =
    let cache = ref None in
    fun primary ->
      let setup = !selection in
      match !cap_compare_tolerance, setup.component_tolerance_km, setup.share_targets with
      | Some comparison_limit, Some limit, Some targets when kepler_phase () ->
        if comparison_limit = limit then Some (!share_cost_results, primary) else
          let key = setup.kepler_component, comparison_limit, targets in
          (match !cache with
           | Some (cached, result) when key = cached -> Some result
           | _ ->
             let comparisons = Accuracy.share_horizon_studies work_cache ~component:setup.kepler_component ~limit:comparison_limit
               |> fun studies -> Accuracy.compare_share_work_by_length studies targets in
             let result = comparisons, Accuracy.share_cost_cap_steps comparisons in
             cache := Some (key, result);
             Some result)
      | _ -> None in
  let has_cap_steps steps = Array.length steps > 0 in
  let share_cost_cap_changes force_budget comparison =
    match force_budget, comparison with
    | Some force_cap, Some comparison ->
      Accuracy.compare_share_cost_cap_changes ~force_cap ~primary:!share_cost_results ~comparison
    | _ -> [] in
  let draw_share_cost_cap_steps steps comparison =
    if kepler_phase () && (has_cap_steps steps || Option.fold ~none:false ~some:has_cap_steps comparison) then
      Accuracy_plot.share_cost_cap_curve steps ~comparison ~cases:(share_cost_case_total ())
        ~force_budget:(!selection).force_budget in
  let share_cost_label horizon shape =
    if !cost_by_length then string_of_int (Accuracy.orbits horizon) else Accuracy.shape_key shape in
  let draw_share_cost_sweep () =
    if kepler_phase () && Option.is_some (!selection).component_tolerance_km && Array.length !share_cost_results > 0 then (
      let setup = !selection in
      let active = share_cost_label setup.horizon setup.shape in
      let rows = filtered_share_cost_rows ~filter:!share_cost_filter setup (share_cost_sweep_rows setup)
        |> Array.map (fun (horizon, shape, leapfrog, rk4) -> share_cost_label horizon shape, leapfrog, rk4) in
      if Array.length rows > 0 then Accuracy_plot.share_cost_sweep_chart rows ~active ~rank_by:!share_cost_ranking) in
  let requirements_for_shape shape =
    Array.find_opt (fun (candidate, _) -> candidate = shape) !share_requirements_results
    |> Option.fold ~none:[||] ~some:snd in
  let requirements_for_length horizon =
    Array.map (fun (shape, samples) ->
      shape, (Array.find_opt (fun (sample : Accuracy.share_horizon_requirement) ->
        sample.required_length = horizon) samples |> Option.get)) !share_requirements_results in
  let draw_share_requirements () =
    if kepler_phase () && Array.length !share_requirements_results > 0 then (
      let setup = !selection in
      Accuracy_plot.share_horizon_requirements_chart (requirements_for_shape setup.shape)
        ~active:setup.horizon ~force_budget:setup.force_budget;
      Accuracy_plot.share_eccentricity_requirements_chart (requirements_for_length setup.horizon)
        ~active:setup.shape ~horizon:setup.horizon ~force_budget:setup.force_budget)
  in
  let share_horizon_studies ~component ~limit =
    let key = component, limit in
    match !share_horizon_cache with
    | Some (cached, studies) when cached = key -> studies
    | _ ->
      let studies = Accuracy.share_horizon_studies work_cache ~component ~limit in
      share_horizon_cache := Some (key, studies);
      studies in
  let share_horizon_study ~shape ~component ~limit =
    share_horizon_studies ~component ~limit
    |> Array.find_opt (fun (candidate, _) -> candidate = shape) |> Option.get |> snd in
  let rec render_eccentricity_panel () =
    if kepler_phase () then (
      let setup = !selection in
      let component = setup.kepler_component and horizon = setup.horizon in
      let samples = eccentricity_samples horizon in
      let key = horizon, component in
      let rows = match !eccentricity_rows with
        | Some (cached, rows) when key = cached -> rows
        | _ ->
          let title = match component with Accuracy.Total -> "Peak position error"
            | Accuracy.Radial_component -> "Peak radial error" | Accuracy.Transverse_component -> "Peak transverse error" in
          set "accuracy-eccentricity-heading" (title ^ " by eccentricity");
          let work solver = Accuracy.force_evaluations solver horizon (Accuracy.steps (Accuracy.matched_resolution solver)) in
          set "accuracy-eccentricity-work" (Printf.sprintf "%d reference %s · %d Leapfrog and %d RK4 force evaluations"
            (Accuracy.orbits horizon) (if horizon = Accuracy.One_orbit then "orbit" else "orbits")
            (work Accuracy.Leapfrog) (work Accuracy.Rk4));
          let table = get "accuracy-eccentricity-rows" in
          text table "";
          let rows = Array.map (fun (sample : Accuracy.kepler_eccentricity_sample) ->
            let row = Dom_html.createTr document in
            let heading = Dom_html.createTh document in
            let eccentricity = Accuracy.shape_key sample.shape in
            attribute heading "scope" "row";
            text heading eccentricity;
            add row heading;
            List.iter (fun (solver, peaks) ->
              let peak = Accuracy.component_peak component peaks in
              let resolution = Accuracy.matched_resolution solver in
              let button = Dom_html.createButton document and cell = Dom_html.createTd document in
              attribute button "class" "button small";
              attribute button "type" "button";
              let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
              let label = kepler_peak_label component peak.value in
              attribute button "aria-label" (Printf.sprintf "Open %s at eccentricity %s and peak %s" name eccentricity label);
              text button label;
              on button Dom_html.Event.click (fun _ ->
                open_kepler_peak sample.shape solver resolution peak.frame;
                render_eccentricity_panel ();
                render_component_planner ();
                (get "accuracy-playhead")##focus);
              add cell button;
              add row cell) [ Accuracy.Leapfrog, sample.leapfrog_peaks; Accuracy.Rk4, sample.rk4_peaks ];
            add table row;
            row) samples in
          eccentricity_rows := Some (key, rows);
          rows in
      Array.iteri (fun index row ->
        if samples.(index).shape = setup.shape then attribute row "data-current" ""
        else row##removeAttribute (string "data-current")) rows;
      Accuracy_plot.eccentricity_chart samples ~component ~active:setup.shape)
  and render_component_planner () =
    if kepler_phase () then (
      let setup = !selection in
      let component = setup.kepler_component in
      let title = match component with Accuracy.Total -> "Position error"
        | Accuracy.Radial_component -> "Radial error" | Accuracy.Transverse_component -> "Transverse error" in
      set "accuracy-component-plan-title" (title ^ " tolerance by eccentricity");
      let missing = Option.is_none setup.component_tolerance_km in
      let invalid = missing && budget_text tolerance_id <> "" in
      attribute (get tolerance_id) "aria-invalid" (string_of_bool invalid);
      set "accuracy-component-plan-status" (if invalid then "Enter a positive tolerance in kilometers." else "");
      hide "accuracy-component-plan-results" missing;
      hide "accuracy-tolerance-curve" missing;
      let table = get "accuracy-component-plan-rows" in
      text table "";
      tolerance_results := [||];
      Option.iter (fun limit ->
        let study = Accuracy.kepler_work_study work_cache ~horizon:setup.horizon in
        let results = Accuracy.component_tolerance_plan study ~component ~limit in
        tolerance_results := results;
        Array.iter (fun (sample : Accuracy.eccentricity_tolerance_sample) ->
          let row = Dom_html.createTr document in
          let shape = Dom_html.createTh document in
          let eccentricity = Accuracy.shape_key sample.shape in
          attribute shape "scope" "row";
          text shape eccentricity;
          add row shape;
          List.iter (fun (solver, (fit : Accuracy.tolerance_result)) ->
            let open_replay resolution frame =
              open_kepler_peak sample.shape solver resolution frame;
              render_eccentricity_panel ();
              render_tolerance_curve study;
              render_horizon_planner ();
              (get "accuracy-playhead")##focus in
            let label = if fit.meets then "" else "Closest tested" in
            let context = "eccentricity " ^ eccentricity in
            ignore (append_work_result row ~component ~context ~solver ~run:fit.run
              ~meets:fit.meets ~label ~open_replay)) [ Accuracy.Leapfrog, sample.leapfrog_fit; Accuracy.Rk4, sample.rk4_fit ];
          add table row) results;
        render_tolerance_curve study) setup.component_tolerance_km;
      render_horizon_planner ())
  and render_tolerance_curve study =
    let setup = !selection in
    let key = tolerance_curve_key setup in
    if not (Option.fold ~none:false ~some:(fun (cached, _) -> cached = key) !tolerance_curve_cache) then (
      let curves = Accuracy.component_tolerance_curve study ~shape:setup.shape ~component:setup.kepler_component in
      tolerance_curve_cache := Some (key, curves);
      let title = match setup.kepler_component with Accuracy.Total -> "Work by position error tolerance"
        | Accuracy.Radial_component -> "Work by radial tolerance" | Accuracy.Transverse_component -> "Work by transverse tolerance" in
      set "accuracy-tolerance-heading" title;
      let table = get "accuracy-tolerance-curve-rows" in
      text table "";
      let add_series solver points =
        let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
        Array.iter (fun (point : Accuracy.tolerance_breakpoint) ->
          let row = Dom_html.createTr document in
          let method_ = Dom_html.createTh document in
          let threshold = Dom_html.createTd document in
          let work = Dom_html.createTd document in
          let details = Dom_html.createDiv document in
          let step_count = Dom_html.createSpan document and evaluations = Dom_html.createSpan document in
          let button = Dom_html.createButton document in
          let label = tolerance_label point.tolerance_km in
          let step = Accuracy.resolution_to_show point.run.steps in
          let peak = Accuracy.component_peak setup.kepler_component point.run.peaks in
          attribute method_ "scope" "row";
          text method_ name;
          attribute button "type" "button";
          attribute button "class" "button small";
          attribute button "aria-label" (Printf.sprintf "Apply %s and open the %s %d-step peak" label name point.run.steps);
          attribute button "title" (Accuracy.budget_key point.tolerance_km ^ " km");
          text button label;
          on button Dom_html.Event.click (fun _ ->
            selection := { !selection with component_tolerance_km = Some point.tolerance_km };
            set_tolerance_inputs (Accuracy.budget_key point.tolerance_km);
            open_kepler_peak (!selection).shape solver step peak.frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus);
          add threshold button;
          attribute details "class" "accuracy-tolerance-work";
          text step_count (Printf.sprintf "%d steps" point.run.steps);
          text evaluations (Printf.sprintf "%d evals" point.run.evaluations);
          add details step_count;
          add details evaluations;
          add work details;
          add row method_;
          add row threshold;
          add row work;
          add table row) points in
      add_series Accuracy.Leapfrog (fst curves);
      add_series Accuracy.Rk4 (snd curves));
    draw_tolerance_curve ()
  and render_horizon_planner () =
    if kepler_phase () then (
      let setup = !selection in
      let component = setup.kepler_component in
      let eccentricity = Accuracy.shape_key setup.shape in
      let error = component_error_label component in
      set "accuracy-horizon-plan-context" (Printf.sprintf "Eccentricity %s · %s" eccentricity error);
      let missing_tolerance = Option.is_none setup.component_tolerance_km in
      let missing_force = Option.is_none setup.force_budget in
      let invalid_tolerance = missing_tolerance && budget_text horizon_tolerance_id <> "" in
      let invalid_force = missing_force && budget_text horizon_force_id <> "" in
      attribute (get horizon_tolerance_id) "aria-invalid" (string_of_bool invalid_tolerance);
      attribute (get horizon_force_id) "aria-invalid" (string_of_bool invalid_force);
      set "accuracy-horizon-plan-status"
        (if invalid_tolerance then "Enter a positive tolerance in kilometers."
        else if invalid_force then "Enter a positive whole number of force evaluations." else "");
      hide "accuracy-horizon-plan-results" (missing_tolerance || missing_force);
      hide "accuracy-crossings" (missing_tolerance || missing_force);
      hide "accuracy-horizon-sweep" (missing_tolerance || missing_force);
      hide "accuracy-exposure-sweep" (missing_tolerance || missing_force);
      hide "accuracy-force-exposure" missing_tolerance;
      Option.iter (fun limit -> render_force_exposure ~limit ~error) setup.component_tolerance_km;
      render_share_target ();
      render_share_horizons ();
      render_share_horizon_curve ();
      render_share_cap_curve ();
      render_share_cost ();
      render_share_requirements ();
      let table = get "accuracy-horizon-plan-rows" in
      text table "";
      horizon_results := [||];
      exposure_results := [||];
      exposure_sweep_results := [||];
      horizon_sweep_results := [||];
      match setup.component_tolerance_km, setup.force_budget with
      | Some limit, Some force_limit ->
        let study = Accuracy.kepler_horizon_study work_cache ~shape:setup.shape in
        let results = Accuracy.horizon_tolerance_plan study ~component ~limit ~force_limit in
        horizon_results := results;
        let longest solver = match Accuracy.longest_fitting_horizon results solver with
          | None -> "no tested fit"
          | Some fit -> match Accuracy.orbits fit.fit_horizon with
            | 1 -> "1 orbit"
            | count -> Printf.sprintf "%d orbits" count in
        set "accuracy-horizon-summary" (Printf.sprintf "Longest within both limits · Leapfrog %s · RK4 %s"
          (longest Accuracy.Leapfrog) (longest Accuracy.Rk4));
        Array.iter (fun (sample : Accuracy.horizon_tolerance_sample) ->
          let row = Dom_html.createTr document in
          let heading = Dom_html.createTh document in
          attribute heading "scope" "row";
          text heading (string_of_int (Accuracy.orbits sample.horizon));
          add row heading;
          List.iter (fun (solver, (fit : Accuracy.horizon_fit)) ->
            let label, status = match fit.outcome with
              | Accuracy.Within_limits -> "Within both limits", "within_limits"
              | Accuracy.Outside_tolerance -> "Closest under cap", "outside_tolerance"
              | Accuracy.Above_work_cap -> "Above work cap", "above_work_cap" in
            let open_replay resolution frame =
              open_kepler_peak ~horizon:sample.horizon setup.shape solver resolution frame;
              render_eccentricity_panel ();
              render_component_planner ();
              (get "accuracy-playhead")##focus in
            let context = Printf.sprintf "eccentricity %s over %d reference %s" eccentricity
              (Accuracy.orbits sample.horizon) (if sample.horizon = Accuracy.One_orbit then "orbit" else "orbits") in
            let cell = append_work_result row ~component ~context ~solver ~run:fit.run
              ~meets:(fit.outcome = Accuracy.Within_limits) ~label ~open_replay in
            attribute cell "data-outcome" status) [ Accuracy.Leapfrog, sample.leapfrog_horizon; Accuracy.Rk4, sample.rk4_horizon ];
          add table row) results;
        render_crossings ~limit ~force_limit ~error;
        render_horizon_sweep ~limit ~force_limit ~error;
        render_exposure_sweep ~limit ~force_limit ~error
      | _ -> ())
  and render_crossings ~limit ~force_limit ~error =
    let setup = !selection in
    let component = setup.kepler_component and shape = Accuracy.shape_key setup.shape in
    set "accuracy-crossing-context" (Printf.sprintf "Eccentricity %s · %s · %s tolerance · %Ld eval cap"
      shape error (tolerance_label limit) force_limit);
    let rows = get "accuracy-crossing-rows" in
    text rows "";
    exposure_results := Array.map (fun (sample : Accuracy.horizon_tolerance_sample) ->
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      let orbits = Accuracy.orbits sample.horizon in
      attribute heading "scope" "row";
      text heading (string_of_int orbits);
      add row heading;
      let add_result solver (fit : Accuracy.horizon_fit) =
        let run = fit.run in
        let exposure = Accuracy.horizon_exposure ~component ~limit fit in
        let cell = Dom_html.createTd document and content = Dom_html.createDiv document in
        attribute content "class" "accuracy-component-plan-run";
        let detail label =
          let span = Dom_html.createSpan document in
          text span label;
          add content span in
        (match exposure with
        | None ->
          attribute cell "data-crossing" "above_work_cap";
          detail "Above work cap";
          detail (Printf.sprintf "%d evals" run.evaluations)
        | Some { excursions = []; _ } ->
          attribute cell "data-crossing" "within_tolerance";
          detail "Within tolerance";
          detail (Printf.sprintf "%d steps/orbit" run.steps)
        | Some { excursions = first :: later; above_intervals } ->
          let crossing = first.crossing in
          let resolution = Accuracy.resolution_to_show run.steps in
          let work = Accuracy.force_evaluations_through_frame solver crossing.frame run.steps in
          let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
          let replay_button ~label ~event frame =
            let day = Accuracy.elapsed_days frame in
            let button = Dom_html.createButton document in
            attribute button "class" "button small";
            attribute button "type" "button";
            attribute button "aria-label" (Printf.sprintf "Open %s’s %d-orbit run at %s, day %.1f" name orbits event day);
            text button (Printf.sprintf "%s %.1f" label day);
            on button Dom_html.Event.click (fun _ ->
              open_kepler_peak ~horizon:sample.horizon setup.shape solver resolution frame;
              render_eccentricity_panel ();
              render_component_planner ();
              (get "accuracy-playhead")##focus);
            add content button in
          attribute cell "data-crossing" "crossed";
          replay_button ~label:"Day" ~event:"the first tolerance crossing" crossing.frame;
          detail (Printf.sprintf "%s · %.1f°" (kepler_peak_label component crossing.value) crossing.angle);
          detail (Printf.sprintf "%d steps/orbit · %d evals" run.steps work);
          let count = 1 + List.length later in
          detail (Printf.sprintf "%.1f days above · %d %s" (Accuracy.elapsed_days above_intervals)
            count (if count = 1 then "excursion" else "excursions"));
          let final = List.fold_left (fun _ excursion -> excursion) first later in
          detail (if Option.is_some final.recovery then "Ends within tolerance" else "Ends above tolerance");
          Option.iter (fun (sample : Accuracy.phase_sample) ->
            replay_button ~label:"Recovery day" ~event:"the first return within tolerance" sample.frame) first.recovery);
        add cell content;
        add row cell;
        exposure in
      let leapfrog = add_result Accuracy.Leapfrog sample.leapfrog_horizon in
      let rk4 = add_result Accuracy.Rk4 sample.rk4_horizon in
      add rows row;
      sample.horizon, leapfrog, rk4) !horizon_results;
    draw_crossings ()
  and render_horizon_sweep ~limit ~force_limit ~error =
    let setup = !selection in
    let component = setup.kepler_component in
    let results = Accuracy.horizon_plan_by_eccentricity work_cache ~component ~limit ~force_limit in
    horizon_sweep_results := results;
    set "accuracy-horizon-sweep-context"
      (Printf.sprintf "%s · %s tolerance · %Ld force evaluations" error (tolerance_label limit) force_limit);
    let table = get "accuracy-horizon-sweep-rows" in
    text table "";
    Array.iter (fun (sample : Accuracy.eccentricity_horizon_sample) ->
      let row = Dom_html.createTr document in
      let heading = Dom_html.createTh document in
      let eccentricity = Accuracy.shape_key sample.shape in
      attribute heading "scope" "row";
      text heading eccentricity;
      if sample.shape = setup.shape then attribute row "data-current" "";
      add row heading;
      let add_fit solver fit =
        let cell = Dom_html.createTd document in
        (match fit with
        | None ->
          attribute cell "data-no-fit" "";
          text cell "No tested fit"
        | Some (fit : Accuracy.longest_horizon_fit) ->
          let run = fit.fit_run in
          let resolution = Accuracy.resolution_to_show run.steps in
          let peak = Accuracy.component_peak component run.peaks in
          let content = Dom_html.createDiv document in
          let button = Dom_html.createButton document in
          let orbits = Accuracy.orbits fit.fit_horizon in
          let label = Printf.sprintf "%d %s" orbits (if orbits = 1 then "orbit" else "orbits") in
          let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
          let column = if Accuracy.steps resolution = run.steps then "" else " in the half-step column" in
          attribute content "class" "accuracy-component-plan-run";
          attribute button "type" "button";
          attribute button "class" "button small";
          attribute button "aria-label" (Printf.sprintf "Open %s at eccentricity %s over %s at %d steps per orbit%s"
            name eccentricity label run.steps column);
          text button label;
          on button Dom_html.Event.click (fun _ ->
            open_kepler_peak ~horizon:fit.fit_horizon sample.shape solver resolution peak.frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus);
          add content button;
          let detail = Dom_html.createSpan document in
          text detail (Printf.sprintf "%d steps · %d evals" run.steps run.evaluations);
          add content detail;
          add cell content);
        add row cell in
      add_fit Accuracy.Leapfrog sample.leapfrog_longest;
      add_fit Accuracy.Rk4 sample.rk4_longest;
      add table row) results;
    draw_horizon_sweep ()
  and render_exposure_sweep ~limit ~force_limit ~error =
    let setup = !selection in
    let horizon = setup.horizon and component = setup.kepler_component in
    let results = Accuracy.exposure_by_eccentricity work_cache ~horizon ~component ~limit ~force_limit in
    exposure_sweep_results := results;
    let orbits = Accuracy.orbits horizon in
    set "accuracy-exposure-context" (Printf.sprintf "%d %s · %s · %s tolerance · %Ld eval cap"
      orbits (if orbits = 1 then "orbit" else "orbits") error (tolerance_label limit) force_limit);
    let table = get "accuracy-exposure-rows" in
    text table "";
    Array.iter (fun (sample : Accuracy.eccentricity_exposure_sample) ->
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      let eccentricity = Accuracy.shape_key sample.shape in
      attribute heading "scope" "row";
      text heading eccentricity;
      if sample.shape = setup.shape then attribute row "data-current" "";
      add row heading;
      let add_result solver (result : Accuracy.exposure_fit) =
        let run = result.exposure_run in
        let cell = Dom_html.createTd document and content = Dom_html.createDiv document in
        attribute content "class" "accuracy-component-plan-run";
        let detail label =
          let span = Dom_html.createSpan document in
          text span label;
          add content span in
        (match result.exposure with
        | None ->
          attribute cell "data-above-cap" "";
          detail "Above work cap"
        | Some exposure ->
          let replay = Accuracy.exposure_replay ~component run exposure in
          let resolution = Accuracy.resolution_to_show run.steps in
          let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
          let target = if exposure.excursions = [] then "its peak error" else "its first crossing" in
          let column = if Accuracy.steps resolution = run.steps then "" else " in the half-step column" in
          let button = Dom_html.createButton document in
          attribute button "type" "button";
          attribute button "class" "button small";
          attribute button "aria-label" (Printf.sprintf "Open %s at eccentricity %s at %s%s" name eccentricity target column);
          text button (Printf.sprintf "%.1f%%" (Accuracy.exposure_percent ~horizon exposure));
          on button Dom_html.Event.click (fun _ ->
            open_kepler_peak ~horizon sample.shape solver resolution replay.frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus);
          add content button;
          detail (Printf.sprintf "%d / %d intervals" exposure.above_intervals (Accuracy.intervals horizon));
          if exposure.above_intervals = 0 && exposure.excursions <> [] then detail "Ends above tolerance");
        detail (Printf.sprintf "%d steps · %d evals" run.steps run.evaluations);
        add cell content;
        add row cell in
      add_result Accuracy.Leapfrog sample.leapfrog_exposure;
      add_result Accuracy.Rk4 sample.rk4_exposure;
      add table row) results;
    draw_exposure_sweep ()
  and render_force_exposure ~limit ~error =
    let setup = !selection in
    let horizon = setup.horizon and component = setup.kepler_component in
    let orbits = Accuracy.orbits horizon in
    let eccentricity = Accuracy.shape_key setup.shape in
    let key = force_exposure_key setup in
    let curves = match !force_exposure_cache with
      | Some (cached, curves) when key = cached -> curves
      | _ ->
        let curves = Accuracy.exposure_by_force_cap work_cache ~shape:setup.shape ~horizon ~component ~limit in
        force_exposure_cache := Some (key, curves);
        curves in
    set "accuracy-force-exposure-context" (Printf.sprintf "Eccentricity %s · %d %s · %s · %s tolerance"
      eccentricity orbits (if orbits = 1 then "orbit" else "orbits") error (tolerance_label limit));
    set "accuracy-force-exposure-current" (match setup.force_budget with
      | None -> "No work cap selected"
      | Some cap -> Printf.sprintf "Current cap %Ld %s" cap (if cap = 1L then "evaluation" else "evaluations"));
    let open_replay solver resolution frame cap _ =
      selection := { !selection with force_budget = Some cap };
      set_force_inputs (Int64.to_string cap);
      open_kepler_peak ~horizon setup.shape solver resolution frame;
      render_eccentricity_panel ();
      render_component_planner ();
      (get "accuracy-playhead")##focus in
    let action cap _ = Printf.sprintf "Apply %Ld force evaluations" cap in
    render_work_curve_rows (get "accuracy-force-exposure-rows") setup ~format_share:(Printf.sprintf "%.1f%%") ~action ~open_replay curves;
    draw_force_exposure ()
  and render_share_target () =
    let setup = !selection in
    let horizon = setup.horizon and component = setup.kepler_component in
    let orbits = Accuracy.orbits horizon in
    let tolerance = Option.fold ~none:"" ~some:(fun limit -> " · " ^ tolerance_label limit ^ " tolerance") setup.component_tolerance_km in
    let cap = Option.fold ~none:"" ~some:(Printf.sprintf " · %Ld eval cap") setup.force_budget in
    set "accuracy-share-target-context" (Printf.sprintf "%d %s · %s%s%s" orbits
      (if orbits = 1 then "orbit" else "orbits") (component_error_label component) tolerance cap);
    let bad_share = Option.is_none setup.max_above_percent && budget_text max_above_id <> "" in
    attribute (get max_above_id) "aria-invalid" (string_of_bool bad_share);
    set "accuracy-share-target-status" (if bad_share then "Enter a percentage from 0 through 100."
      else if Option.is_none setup.component_tolerance_km then "Set an error tolerance to calculate the plan."
      else "");
    hide "accuracy-share-target-results" (Option.is_none setup.component_tolerance_km || Option.is_none setup.max_above_percent);
    share_target_results := [||];
    let table = get "accuracy-share-target-rows" in
    text table "";
    match setup.component_tolerance_km, setup.max_above_percent with
    | Some limit, Some maximum ->
      let key = horizon, component, limit in
      let study = match !share_work_cache with
        | Some (cached, study) when cached = key -> study
        | _ ->
          let study = Accuracy.share_work_study work_cache ~horizon ~component ~limit in
          share_work_cache := Some (key, study);
          study in
      let results = Accuracy.share_target_plan study ~maximum in
      share_target_results := results;
      Array.iter (fun (sample : Accuracy.eccentricity_share_sample) ->
        let row = Dom_html.createTr document and heading = Dom_html.createTh document in
        let eccentricity = Accuracy.shape_key sample.shape in
        attribute heading "scope" "row";
        text heading eccentricity;
        if sample.shape = setup.shape then attribute row "data-current" "";
        add row heading;
        let add_result solver (fit : Accuracy.share_fit) =
          let status, notes = if fit.meets_share then "meets_share", [] else "closest_tested", [ "Closest tested" ] in
          let above_cap = Option.fold ~none:false
            ~some:(fun cap -> Int64.of_int fit.chosen.work_run.evaluations > cap) setup.force_budget in
          let notes = if above_cap then notes @ [ "Above work cap" ] else notes in
          let open_replay resolution frame =
            open_kepler_peak ~horizon sample.shape solver resolution frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus in
          append_share_result row ~horizon ~component ~solver ~context:("eccentricity " ^ eccentricity)
            ~status ~notes fit.chosen ~open_replay in
        add_result Accuracy.Leapfrog sample.leapfrog_share;
        add_result Accuracy.Rk4 sample.rk4_share;
        add table row) results;
      draw_share_target ()
    | _ -> ()
  and render_share_horizons () =
    let setup = !selection in
    let table = get "accuracy-share-horizon-rows" in
    text table "";
    share_horizon_results := [||];
    share_horizon_sweep_results := [||];
    match setup.component_tolerance_km, setup.max_above_percent, setup.force_budget with
    | Some limit, Some maximum, Some force_limit ->
      hide "accuracy-share-horizons" false;
      hide "accuracy-share-horizon-sweep" false;
      let component = setup.kepler_component in
      let shape = setup.shape and eccentricity = Accuracy.shape_key setup.shape in
      let studies = share_horizon_studies ~component ~limit in
      let plans = Array.map (fun (shape, study) -> shape, Accuracy.share_horizon_plan study ~maximum ~force_limit) studies in
      let _, results = Array.find_opt (fun (candidate, _) -> candidate = shape) plans |> Option.get in
      share_horizon_results := results;
      let context = Printf.sprintf "%s · %s tolerance · %s%% target · %Ld eval cap"
        (component_error_label component) (tolerance_label limit) (Accuracy.budget_key maximum) force_limit in
      set "accuracy-share-horizon-context" (Printf.sprintf "Eccentricity %s · %s" eccentricity context);
      let longest solver = match Accuracy.longest_share_horizon results solver with
        | None -> "no tested fit"
        | Some horizon ->
          let count = Accuracy.orbits horizon in
          Printf.sprintf "%d %s" count (if count = 1 then "orbit" else "orbits") in
      set "accuracy-share-horizon-summary" (Printf.sprintf "Longest tested fit · Leapfrog %s · RK4 %s"
        (longest Accuracy.Leapfrog) (longest Accuracy.Rk4));
      Array.iter (fun (sample : Accuracy.share_horizon_sample) ->
        let row = Dom_html.createTr document and heading = Dom_html.createTh document in
        let horizon = sample.share_length in
        let orbits = Accuracy.orbits horizon in
        attribute heading "scope" "row";
        text heading (string_of_int orbits);
        if horizon = setup.horizon then attribute row "data-current" "";
        add row heading;
        let add_result solver (fit : Accuracy.share_horizon_fit) =
          let status = Accuracy.share_horizon_outcome_key fit.share_outcome in
          let note = match fit.share_outcome with
            | Within_share_limits -> "Within both limits"
            | Outside_share_target -> "Closest under cap"
            | Above_share_work_cap -> "Above work cap" in
          let context = Printf.sprintf "eccentricity %s over %d %s" eccentricity orbits (if orbits = 1 then "orbit" else "orbits") in
          let open_replay resolution frame =
            open_kepler_peak ~horizon shape solver resolution frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus in
          append_share_result row ~horizon ~component ~solver ~context ~status ~notes:[note] fit.share_choice ~open_replay in
        add_result Accuracy.Leapfrog sample.leapfrog_share_horizon;
        add_result Accuracy.Rk4 sample.rk4_share_horizon;
        add table row) results;
      draw_share_horizons ();
      render_share_horizon_sweep context (Accuracy.longest_share_by_eccentricity plans)
    | _ ->
      hide "accuracy-share-horizons" true;
      hide "accuracy-share-horizon-sweep" true
  and render_share_horizon_sweep context results =
    let setup = !selection in
    share_horizon_sweep_results := results;
    set "accuracy-share-horizon-sweep-context" context;
    let table = get "accuracy-share-horizon-sweep-rows" in
    text table "";
    Array.iter (fun (sample : Accuracy.eccentricity_share_horizon_sample) ->
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      let eccentricity = Accuracy.shape_key sample.shape in
      attribute heading "scope" "row";
      text heading eccentricity;
      if sample.shape = setup.shape then attribute row "data-current" "";
      add row heading;
      let add_result solver = function
        | None ->
          let cell = Dom_html.createTd document in
          attribute cell "data-no-fit" "";
          text cell "No tested fit";
          add row cell
        | Some (fit : Accuracy.longest_share_fit) ->
          let horizon = fit.fit_length in
          let count = Accuracy.orbits horizon in
          let label = Printf.sprintf "%d %s" count (if count = 1 then "orbit" else "orbits") in
          let context = Printf.sprintf "eccentricity %s over %s" eccentricity label in
          let open_replay resolution frame =
            open_kepler_peak ~horizon sample.shape solver resolution frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus in
          append_share_result row ~horizon ~component:setup.kepler_component ~solver ~context
            ~status:"within_limits" ~notes:[] ~length_label:label fit.fit_choice ~open_replay in
      add_result Accuracy.Leapfrog sample.leapfrog_longest_share;
      add_result Accuracy.Rk4 sample.rk4_longest_share;
      add table row) results;
    draw_share_horizon_sweep ()
  and render_share_horizon_curve () =
    let setup = !selection in
    hide "accuracy-share-horizon-curve" (Option.is_none setup.component_tolerance_km || Option.is_none setup.force_budget);
    match setup.component_tolerance_km, setup.force_budget with
    | Some limit, Some force_limit ->
      let component = setup.kepler_component and shape = setup.shape in
      let key = share_horizon_curve_key setup in
      let curves = match !share_horizon_curve_cache with
        | Some (cached, curves) when cached = key -> curves
        | _ ->
          let study = share_horizon_study ~shape ~component ~limit in
          let curves = Accuracy.share_horizon_curve study ~force_limit in
          share_horizon_curve_cache := Some (key, curves);
          curves in
      set "accuracy-share-horizon-curve-context" (Printf.sprintf "%s · %s tolerance · %Ld eval cap"
        (component_error_label component) (tolerance_label limit) force_limit);
      set "accuracy-share-horizon-curve-current" (Option.fold ~none:"No share target selected"
        ~some:(fun target -> "Current target " ^ Accuracy.budget_key target ^ "%") setup.max_above_percent);
      let leapfrog, rk4 = curves in
      let empty = Array.length leapfrog = 0 && Array.length rk4 = 0 in
      hide "accuracy-share-horizon-curve-table" empty;
      set "accuracy-share-horizon-curve-note" (if empty then "No tested run fits the work cap."
        else "Select a threshold to apply the exact target and open the replay at that transition.");
      let table = get "accuracy-share-horizon-curve-rows" in
      text table "";
      let add_series solver points =
        let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
        let active = Option.bind setup.max_above_percent (fun target ->
          Array.fold_left (fun active (point : Accuracy.share_horizon_breakpoint) ->
            if point.minimum_percent <= target then Some point.minimum_percent else active) None points) in
        Array.iter (fun (point : Accuracy.share_horizon_breakpoint) ->
          let fit = point.qualified in
          let run = fit.fit_choice.work_run and exposure = fit.fit_choice.work_exposure in
          let horizon = fit.fit_length in
          let orbits = Accuracy.orbits horizon in
          let length = Printf.sprintf "%d %s" orbits (if orbits = 1 then "orbit" else "orbits") in
          let exact = Accuracy.budget_key point.minimum_percent in
          let resolution = Accuracy.resolution_to_show run.steps in
          let replay = Accuracy.exposure_replay ~component run exposure in
          let row = Dom_html.createTr document and heading = Dom_html.createTh document in
          let threshold = Dom_html.createTd document and result = Dom_html.createTd document in
          let details = Dom_html.createDiv document and length_label = Dom_html.createSpan document in
          let work = Dom_html.createSpan document and button = Dom_html.createButton document in
          if active = Some point.minimum_percent then attribute row "data-current" "";
          attribute heading "scope" "row";
          text heading name;
          attribute button "type" "button";
          attribute button "class" "button small";
          attribute button "title" (exact ^ "%");
          attribute button "aria-label" (Printf.sprintf "Apply %s percent and replay %s over %s" exact name length);
          text button (Printf.sprintf "%.3f%%" point.minimum_percent);
          on button Dom_html.Event.click (fun _ ->
            selection := { !selection with max_above_percent = Some point.minimum_percent };
            set_input max_above_id exact;
            open_kepler_peak ~horizon shape solver resolution replay.frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus);
          text length_label length;
          text work (Printf.sprintf "%d evals" run.evaluations);
          attribute details "class" "accuracy-component-plan-run";
          add threshold button;
          add details length_label;
          add details work;
          add result details;
          add row heading;
          add row threshold;
          add row result;
          add table row) points in
      add_series Accuracy.Leapfrog leapfrog;
      add_series Accuracy.Rk4 rk4;
      draw_share_horizon_curve ()
    | _ -> ()
  and render_share_cap_curve () =
    let setup = !selection in
    hide "accuracy-share-cap-curve" (Option.is_none setup.component_tolerance_km);
    Option.iter (fun limit ->
      let key = force_exposure_key setup in
      let horizon = setup.horizon and component = setup.kepler_component and shape = setup.shape in
      let curves = match !share_cap_curve_cache with
        | Some (cached, curves) when cached = key -> curves
        | _ ->
          let study = share_horizon_study ~shape ~component ~limit in
          let curves = Accuracy.share_cap_curve study ~horizon in
          share_cap_curve_cache := Some (key, curves);
          curves in
      let by_target = !work_by_share in
      let points = if by_target then Accuracy.share_work_thresholds curves else curves in
      let set_label id by_share by_cap = set id (if by_target then by_share else by_cap) in
      set_label "accuracy-share-cap-curve-title" "Required work by share target" "Minimum share by work cap";
      set_label "accuracy-share-cap-curve-threshold" "Minimum target" "Work cap";
      set_label "accuracy-share-cap-curve-result" "Required cap" "Minimum share";
      set_label "accuracy-share-cap-curve-axis" "Maximum share above tolerance · Force evaluations on a log scale"
        "Force evaluation cap on a log scale · Smallest measured share above tolerance";
      set_label "accuracy-share-cap-curve-note" "Select a threshold to apply the exact sampled percentage and its required cap, then open the replay."
        "Select a work cap to apply it and the exact share, then open the replay.";
      set_label "accuracy-share-cap-curve-export" "Download required work thresholds CSV" "Download work and share CSV";
      attribute (get "accuracy-share-cap-curve-chart") "aria-label"
        (if by_target then "Minimum force evaluations for each share target. Each solver's curve starts at its strictest tested fit."
         else "Smallest measured share above tolerance for each solver as the force cap increases. Each curve starts at the first tested run that fits the cap.");
      set "accuracy-share-cap-curve-context" (Printf.sprintf "Eccentricity %s · %s · %s tolerance"
        (Accuracy.shape_key shape) (component_error_label component) (tolerance_label limit));
      let cap = Option.map (Printf.sprintf "Current cap %Ld evals") setup.force_budget in
      let target = Option.map (fun target -> "Share target " ^ Accuracy.budget_key target ^ "%") setup.max_above_percent in
      set "accuracy-share-cap-curve-current" (match List.filter_map Fun.id [ cap; target ] with
        | [] -> "No cap or share target selected"
        | labels -> String.concat " · " labels);
      let current_fit = match by_target, setup.max_above_percent with
        | true, Some maximum ->
          let explain name points = match Accuracy.required_work_at_target points ~horizon ~maximum with
            | None -> name ^ " no tested fit"
            | Some point -> Printf.sprintf "%s %d evals" name point.work_run.evaluations in
          let leapfrog, rk4 = points in
          explain "Leapfrog" leapfrog ^ " · " ^ explain "RK4" rk4
        | _ -> "" in
      set "accuracy-share-cap-curve-fit" current_fit;
      let action cap percent = Printf.sprintf "Apply %Ld force evaluations and a %s percent target" cap (Accuracy.budget_key percent) in
      render_work_curve_rows ~by_target (get "accuracy-share-cap-curve-rows") setup
        ~format_share:(Printf.sprintf "%.3f%%") ~action ~open_replay:(open_share_work_replay ~horizon shape) points;
      draw_share_cap_curve ()) setup.component_tolerance_km
  and open_share_work_replay ~horizon shape solver resolution frame cap maximum =
    selection := { !selection with force_budget = Some cap; max_above_percent = Some maximum };
    set_force_inputs (Int64.to_string cap);
    set_input max_above_id (Accuracy.budget_key maximum);
    open_kepler_peak ~horizon shape solver resolution frame;
    render_eccentricity_panel ();
    render_component_planner ();
    (get "accuracy-playhead")##focus
  and render_share_cost () =
    let setup = !selection in
    let invalid_cap = Option.is_none setup.force_budget && budget_text share_cost_force_id <> "" in
    attribute (get share_cost_force_id) "aria-invalid" (string_of_bool invalid_cap);
    set "accuracy-share-cost-cap-status" (if invalid_cap then "Enter a positive whole number of force evaluations." else "");
    let table = get "accuracy-share-cost-rows" in
    text table "";
    text (get "accuracy-share-cost-sweep-rows") "";
    share_cost_results := [||];
    hide "accuracy-share-cost" (Option.is_none setup.component_tolerance_km);
    hide "accuracy-share-cost-results" (Option.is_none setup.share_targets);
    Option.iter (fun limit ->
      let horizon = setup.horizon and component = setup.kepler_component in
      let count = Accuracy.orbits horizon in
      set "accuracy-share-cost-context" (Printf.sprintf "Eccentricity %s · %d %s · %s · %s tolerance"
        (Accuracy.shape_key setup.shape) count (if count = 1 then "orbit" else "orbits")
        (component_error_label component) (tolerance_label limit));
      Option.iter (fun (targets : Accuracy.share_target_pair) ->
        let studies = share_horizon_studies ~component ~limit in
        share_cost_results := Accuracy.compare_share_work_by_length studies targets;
        let append_solver solver (result : Accuracy.share_work_comparison) =
          let row = Dom_html.createTr document and heading = Dom_html.createTh document in
          if solver = setup.solver then attribute row "data-current" "";
          attribute heading "scope" "row";
          text heading (if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4");
          add row heading;
          let append_fit name maximum ?cap_margin = function
            | None ->
              let cell = Dom_html.createTd document in
              attribute cell "data-result" "no_tested_fit";
              text cell "No tested fit";
              add row cell
            | Some (point : Accuracy.exposure_breakpoint) ->
              let cap = Int64.of_int point.work_run.evaluations in
              let context = Printf.sprintf "the %s target of %s percent" name (Accuracy.budget_key maximum) in
              let open_replay resolution frame =
                open_share_work_replay ~horizon setup.shape solver resolution frame cap maximum in
              append_share_result row ~horizon ~component ~solver ~context ~status:"meets_share" ~notes:[]
                ~action:(Printf.sprintf "Apply %Ld force evaluations and open" cap) ?cap_margin point ~open_replay in
          append_fit "baseline" targets.baseline_target result.baseline_run;
          let cap_margin = Accuracy.stricter_work_cap_margin ~force_cap:setup.force_budget result in
          append_fit "stricter" targets.stricter_target ?cap_margin result.stricter_run;
          let extra = Dom_html.createTd document in
          text extra (match result.additional_evaluations with
            | Some work when work > 0 -> Printf.sprintf "+%d" work
            | Some _ -> "0"
            | None -> "—");
          add row extra;
          add table row in
        Option.iter (fun (sample : Accuracy.eccentricity_share_cost) ->
          append_solver Leapfrog sample.leapfrog_cost;
          append_solver Rk4 sample.rk4_cost) (share_cost_for_shape setup.shape (share_cost_for_length horizon));
        render_share_cost_cap_summary ~limit targets;
        render_share_cost_summary ~limit targets;
        render_share_cost_sweep ~limit targets) setup.share_targets) setup.component_tolerance_km
  and open_share_cost_detail ?(crossings = false) horizon shape solver =
    if crossings then share_replay_crossings := true;
    open_kepler_peak ~horizon shape solver (!selection).resolution !frame;
    render_eccentricity_panel ();
    render_component_planner ();
    (get (if crossings then "accuracy-replay-crossings-title" else "accuracy-share-cost-title"))##focus
  and append_share_cost_case_button ?crossings cell horizon shape solver =
    let name = cap_solver_name (Some solver) in
    let orbits = Accuracy.orbits horizon in
    let button = Dom_html.createButton document in
    attribute button "type" "button";
    attribute button "class" "button small";
    attribute button "aria-label" (Printf.sprintf "Inspect %s at eccentricity %s over %d %s"
      name (Accuracy.shape_key shape) orbits (if orbits = 1 then "orbit" else "orbits"));
    text button name;
    on button Dom_html.Event.click (fun _ -> open_share_cost_detail ?crossings horizon shape solver);
    add cell button
  and render_share_cost_cap_summary ~limit (targets : Accuracy.share_target_pair) =
    let setup = !selection in
    let force_cap = setup.force_budget in
    let leapfrog, rk4 = Accuracy.summarize_share_cost_caps ~force_cap !share_cost_results in
    let total : Accuracy.share_cost_cap_counts =
      { within_cap = leapfrog.within_cap + rk4.within_cap
      ; over_cap = leapfrog.over_cap + rk4.over_cap
      ; missing_fits = leapfrog.missing_fits + rk4.missing_fits } in
    let count = share_cost_case_total () in
    let context = Printf.sprintf "%s%% to %s%% · %s · %s tolerance · %d solver results"
      (Accuracy.budget_key targets.baseline_target) (Accuracy.budget_key targets.stricter_target)
      (component_error_label setup.kepler_component) (tolerance_label limit) count in
    set "accuracy-share-cost-cap-summary-context" context;
    set "accuracy-share-cost-cap-summary-cap" (Option.fold ~none:"Set a work cap to compare the available fits."
      ~some:(Printf.sprintf "Work cap %Ld evals") force_cap);
    let render_count id solver filter count =
      let cell = get id in
      text cell (Option.fold ~none:"—" ~some:string_of_int count);
      Option.iter (fun count ->
        if count > 0 then (
          let button = Dom_html.createButton document in
          attribute button "id" (cap_count_button_id filter solver);
          attribute button "type" "button";
          attribute button "class" "button small";
          attribute button "aria-label" (Printf.sprintf "Show %d %s · %s · %s" count
            (if count = 1 then "result" else "results") (cap_case_label filter) (cap_solver_name solver));
          attribute button "aria-controls" "accuracy-share-cost-cap-cases";
          attribute button "aria-expanded" (string_of_bool (!cap_cases = Some (filter, solver)));
          text cell "";
          text button (string_of_int count);
          on button Dom_html.Event.click (fun _ ->
            cap_cases := Some (filter, solver);
            render_share_cost_cap_summary ~limit targets;
            render_share ();
            (get "accuracy-share-cost-cap-cases-title")##focus);
          add cell button)) count in
    let render_row solver (counts : Accuracy.share_cost_cap_counts) =
      let name = Option.fold ~none:"total" ~some:Accuracy.solver_key solver in
      let prefix = "accuracy-share-cost-cap-summary-" ^ name in
      let cap_count count = Option.map (fun _ -> count) force_cap in
      render_count (prefix ^ "-within") solver Accuracy.Stricter_within_cap (cap_count counts.within_cap);
      render_count (prefix ^ "-over") solver Accuracy.Stricter_over_cap (cap_count counts.over_cap);
      render_count (prefix ^ "-missing") solver Accuracy.Stricter_missing (Some counts.missing_fits) in
    render_row (Some Accuracy.Leapfrog) leapfrog;
    render_row (Some Accuracy.Rk4) rk4;
    render_row None total;
    hide "accuracy-share-cost-cap-cases" (Option.is_none !cap_cases);
    Option.iter (fun (filter, solver) -> render_share_cost_cap_cases setup filter solver) !cap_cases;
    render_share_cost_cap_steps ~limit targets
  and apply_force_budget value =
    set_force_inputs value;
    selection := { !selection with force_budget = Accuracy.force_budget_of_key (String.trim value) };
    render_disagreement_cap !selection;
    render_sweep ();
    render_horizon_planner ();
    render_share ()
  and render_share_cost_cap_steps ~limit (targets : Accuracy.share_target_pair) =
    let setup = !selection in
    let steps = Accuracy.share_cost_cap_steps !share_cost_results in
    let compared = cap_comparison steps in
    let comparison = Option.map snd compared in
    let comparison_has_steps = Option.fold ~none:false ~some:has_cap_steps comparison in
    let primary_has_steps = has_cap_steps steps in
    let comparing = Option.is_some comparison in
    hide "accuracy-share-cost-cap-curve-results" (not (primary_has_steps || comparison_has_steps));
    hide "accuracy-share-cost-cap-curve-details" (not primary_has_steps);
    hide "accuracy-share-cost-cap-compare-details" (not comparison_has_steps);
    hide "accuracy-share-cost-cap-compare-legend" (not comparing);
    disable "accuracy-share-cost-cap-curve-export" (not primary_has_steps);
    set "accuracy-share-cost-cap-curve-legend" (if comparing then "Primary tolerance" else "Fits within cap");
    set "accuracy-share-cost-cap-curve-exact" (if comparing then "Exact caps at primary tolerance" else "Exact caps");
    set "accuracy-share-cost-cap-curve-export" (if comparing then "Download primary thresholds CSV" else "Download thresholds CSV");
    set "accuracy-share-cost-cap-curve-context" (Printf.sprintf "Stricter target %s%% · %s · %s tolerance"
      (Accuracy.budget_key targets.stricter_target) (component_error_label setup.kepler_component) (tolerance_label limit));
    let cases = share_cost_case_total () in
    let status =
      if not primary_has_steps then "No tested fits for the stricter target."
      else match setup.force_budget with
      | None -> "No work cap selected"
      | Some cap ->
        let within = Accuracy.share_cost_cap_total_at ~force_cap:cap steps in
        Printf.sprintf "%d of %d within the cap at %Ld evals" within cases cap in
    set "accuracy-share-cost-cap-curve-status" status;
    let invalid = Option.is_none !cap_compare_tolerance && budget_text cap_compare_tolerance_id <> "" in
    attribute (get cap_compare_tolerance_id) "aria-invalid" (string_of_bool invalid);
    let compare_status =
      if invalid then "Enter a positive, finite tolerance."
      else match comparison with
      | None -> ""
      | Some _ when not comparison_has_steps -> "Comparison tolerance has no tested fits."
      | Some steps ->
        let available = Accuracy.share_cost_cap_total_at ~force_cap:Int64.max_int steps in
        (match setup.force_budget with
         | None -> Printf.sprintf "Comparison · %d of %d cases have a tested fit" available cases
         | Some cap ->
           let within = Accuracy.share_cost_cap_total_at ~force_cap:cap steps in
           Printf.sprintf "Comparison · %d of %d within cap at %Ld evals" within cases cap) in
    set "accuracy-share-cost-cap-compare-status" compare_status;
    render_share_cost_cap_step_table "accuracy-share-cost-cap-curve" setup.force_budget steps;
    render_share_cost_cap_step_table "accuracy-share-cost-cap-compare" setup.force_budget
      (Option.value comparison ~default:[||]);
    render_share_cost_cap_changes ~limit setup.force_budget (Option.map fst compared);
    draw_share_cost_cap_steps steps comparison
  and render_share_cost_cap_step_table prefix force_budget steps =
    let rows = get (prefix ^ "-rows") in
    text rows "";
    let available = Accuracy.share_cost_cap_total_at ~force_cap:Int64.max_int steps in
    Array.iter (fun (step : Accuracy.share_cost_cap_step) ->
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      let button = Dom_html.createButton document in
      let cap = string_of_int step.cap_evaluations in
      let id = prefix ^ "-apply-" ^ cap in
      let total = step.leapfrog_within + step.rk4_within in
      attribute heading "scope" "row";
      attribute button "type" "button";
      attribute button "class" "button small";
      attribute button "id" id;
      attribute button "aria-label" (Printf.sprintf "Set work cap to %s force evaluations" cap);
      if force_budget = Some (Int64.of_int step.cap_evaluations) then (
        attribute row "data-current" "";
        attribute button "aria-current" "true");
      text button cap;
      on button Dom_html.Event.click (fun _ ->
        apply_force_budget cap;
        (get id)##focus);
      add heading button;
      add row heading;
      List.iter (fun count ->
        let cell = Dom_html.createTd document in
        text cell (string_of_int count);
        add row cell) [ step.leapfrog_within; step.rk4_within; total; available - total ];
      add rows row) steps
  and render_share_cost_cap_changes ~limit force_budget comparison =
    hide "accuracy-share-cost-cap-changes" (Option.is_none comparison);
    set "accuracy-share-cost-cap-changes-primary-limit" (tolerance_label limit);
    set "accuracy-share-cost-cap-changes-comparison-limit" (Option.fold ~none:"" ~some:tolerance_label !cap_compare_tolerance);
    let changes = share_cost_cap_changes force_budget comparison in
    let count = List.length changes in
    let status = match force_budget with
      | None -> "Set a work cap to compare case statuses."
      | Some cap when count = 0 -> Printf.sprintf "No cases change status at %Ld evals." cap
      | Some cap -> Printf.sprintf "%d %s at %Ld evals" count (if count = 1 then "case" else "cases") cap in
    set "accuracy-share-cost-cap-changes-status" status;
    hide "accuracy-share-cost-cap-changes-table" (count = 0);
    disable "accuracy-share-cost-cap-changes-export" (count = 0);
    let rows = get "accuracy-share-cost-cap-changes-rows" in
    text rows "";
    List.iter (fun (change : Accuracy.share_cost_cap_change) ->
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      attribute heading "scope" "row";
      append_share_cost_case_button ~crossings:true heading change.change_horizon change.change_shape change.change_solver;
      let location = Dom_html.createSpan document in
      attribute location "class" "accuracy-cap-change-detail";
      let orbits = Accuracy.orbits change.change_horizon in
      text location (Printf.sprintf "Ecc. %s · %d %s" (Accuracy.shape_key change.change_shape)
        orbits (if orbits = 1 then "orbit" else "orbits"));
      add heading location;
      add row heading;
      let append_status result =
        let cell = Dom_html.createTd document in
        let key, label, work = match result with
          | Accuracy.Within_cap evaluations -> "within", "Within cap", Some evaluations
          | Accuracy.Over_cap evaluations -> "over", "Over cap", Some evaluations
          | Accuracy.No_tested_fit -> "missing", "No tested fit", None in
        attribute cell "data-cap-outcome" key;
        text cell label;
        Option.iter (fun evaluations ->
          let detail = Dom_html.createSpan document in
          attribute detail "class" "accuracy-cap-change-detail";
          text detail (Printf.sprintf "%d evals" evaluations);
          add cell detail) work;
        add row cell in
      append_status change.primary_status;
      append_status change.comparison_status;
      add rows row) changes
  and render_share_cost_cap_cases (setup : Accuracy.setup) filter solver =
    let force_cap = setup.force_budget in
    let cases = share_cost_cap_case_rows setup filter solver in
    let results = get "accuracy-share-cost-cap-cases-rows" in
    text results "";
    let append_case horizon shape candidate (result : Accuracy.share_work_comparison) =
      let row = Dom_html.createTr document in
      let cell value =
        let cell = Dom_html.createTd document in
        text cell value;
        add row cell;
        cell in
      let orbits = Accuracy.orbits horizon in
      let eccentricity = Accuracy.shape_key shape in
      ignore (cell (string_of_int orbits));
      ignore (cell eccentricity);
      append_share_cost_case_button (cell "") horizon shape candidate;
      let fit = cell (Option.fold ~none:"No tested fit"
        ~some:(fun (point : Accuracy.exposure_breakpoint) -> Printf.sprintf "%d evals" point.work_run.evaluations) result.stricter_run) in
      Option.iter (append_share_cap_margin fit) (Accuracy.stricter_work_cap_margin ~force_cap result);
      add results row in
    Array.iter (fun (horizon, shape, leapfrog, rk4) ->
      Option.iter (append_case horizon shape Accuracy.Leapfrog) leapfrog;
      Option.iter (append_case horizon shape Accuracy.Rk4) rk4) cases;
    let count = share_cost_solver_count cases in
    set "accuracy-share-cost-cap-cases-title" (cap_case_label filter ^ " · " ^ cap_solver_name solver);
    let notice =
      if Option.is_none force_cap && filter <> Accuracy.Stricter_missing then "Set a work cap to compare the available fits."
      else if count = 0 then "No solver results match."
      else Printf.sprintf "%d matching %s" count (if count = 1 then "result" else "results") in
    set "accuracy-share-cost-cap-cases-status" notice;
    disable "accuracy-share-cost-cap-cases-export" (count = 0);
    hide "accuracy-share-cost-cap-cases-table" (count = 0)
  and render_share_cost_summary ~limit (targets : Accuracy.share_target_pair) =
    let component = (!selection).kepler_component in
    set "accuracy-share-cost-summary-context" (Printf.sprintf "%s%% to %s%% · %s · %s tolerance"
      (Accuracy.budget_key targets.baseline_target) (Accuracy.budget_key targets.stricter_target)
      (component_error_label component) (tolerance_label limit));
    let append_case list solver (horizon, shape) note =
      let item = Dom_html.createLi document and button = Dom_html.createButton document in
      let count = Accuracy.orbits horizon in
      let label = Printf.sprintf "Eccentricity %s · %d %s" (Accuracy.shape_key shape) count
        (if count = 1 then "orbit" else "orbits") in
      let name = if solver = Accuracy.Leapfrog then "Leapfrog" else "RK4" in
      attribute button "type" "button";
      attribute button "class" "button small";
      attribute button "aria-label" ("Inspect " ^ name ^ " at " ^ label);
      text button label;
      on button Dom_html.Event.click (fun _ -> open_share_cost_detail horizon shape solver);
      add item button;
      Option.iter (fun label ->
        let status = Dom_html.createSpan document in
        attribute status "class" "field-note";
        text status label;
        add item status) note;
      add list item in
    let render_solver solver (summary : Accuracy.share_cost_summary) =
      let prefix = "accuracy-share-cost-summary-" ^ Accuracy.solver_key solver in
      let relative = !share_cost_ranking = Accuracy.Percentage_increase in
      let peak = match summary.largest_increase with
        | None -> "No paired fits"
        | Some work when relative ->
          if work.extra_evaluations = 0 then "0%"
          else Printf.sprintf "+%.2f%%" (Accuracy.share_cost_percent work)
        | Some work ->
          if work.extra_evaluations = 0 then "0 extra evals" else Printf.sprintf "+%d evals" work.extra_evaluations in
      let paired = get (prefix ^ "-largest-cases") and misses = get (prefix ^ "-missing-cases") in
      let count = List.length summary.baseline_only + List.length summary.neither_fits in
      set (prefix ^ "-maximum") peak;
      set (prefix ^ "-misses") (Printf.sprintf "%d missing stricter %s" count (if count = 1 then "fit" else "fits"));
      text paired "";
      text misses "";
      hide (prefix ^ "-largest-cases") (summary.largest_cases = []);
      hide (prefix ^ "-missing-cases") (count = 0);
      List.iter (fun (location, (work : Accuracy.share_cost_increase)) ->
        let note = if relative then Some (Printf.sprintf "%d → %d evals" work.baseline_evaluations
          (work.baseline_evaluations + work.extra_evaluations)) else None in
        append_case paired solver location note) summary.largest_cases;
      List.iter (fun location -> append_case misses solver location (Some "Baseline fit only")) summary.baseline_only;
      List.iter (fun location -> append_case misses solver location (Some "Neither target fits")) summary.neither_fits in
    let leapfrog, rk4 = Accuracy.summarize_share_costs ~rank_by:!share_cost_ranking !share_cost_results in
    render_solver Leapfrog leapfrog;
    render_solver Rk4 rk4
  and render_share_cost_sweep ~limit (targets : Accuracy.share_target_pair) =
    let setup = !selection in
    let table = get "accuracy-share-cost-sweep-rows" in
    text table "";
    let by_length = !cost_by_length in
    let relative = !share_cost_ranking = Accuracy.Percentage_increase in
    let all_rows = share_cost_sweep_rows setup in
    let visible = filtered_share_cost_rows ~filter:!share_cost_filter setup all_rows in
    let empty = Array.length visible = 0 in
    let needs_cap = Option.is_none setup.force_budget
      && (!share_cost_filter = Accuracy.Stricter_within_cap || !share_cost_filter = Accuracy.Stricter_over_cap) in
    let adjective = if by_length then "run length" else "eccentricity" in
    let label = Printf.sprintf "%s%% to %s%% · %s · %s tolerance"
      (Accuracy.budget_key targets.baseline_target) (Accuracy.budget_key targets.stricter_target)
      (component_error_label setup.kepler_component) (tolerance_label limit) in
    let context = if by_length then "Eccentricity " ^ Accuracy.shape_key setup.shape ^ " · " ^ label else label in
    set "accuracy-share-cost-sweep-context" context;
    set "accuracy-share-cost-sweep-cap" (Option.fold ~none:(if needs_cap then "" else "Set a work cap to export evaluation margins.")
      ~some:(Printf.sprintf "Work cap %Ld evals · Compared with the stricter fit") setup.force_budget);
    disable "accuracy-share-cost-cap-export" (Option.is_none setup.force_budget);
    set "accuracy-share-cost-sweep-title" ((if relative then "Percentage increase by " else "Additional work by ") ^ adjective);
    set "accuracy-share-cost-sweep-label" (if by_length then "Orbits" else "Eccentricity");
    set "accuracy-share-cost-sweep-note" (Printf.sprintf "Select %s to inspect both targets and open available replays."
      (if by_length then "a run length" else "an eccentricity"));
    set "accuracy-share-cost-sweep-export" (Printf.sprintf "Download %s comparison CSV" adjective);
    let quantity = if relative then "Percentage increase over baseline work" else "Extra force evaluations" in
    set "accuracy-share-cost-sweep-axis" (quantity ^ " · Dot marks zero · Dash marks a missing fit");
    attribute (get "accuracy-share-cost-sweep-chart") "aria-label"
      (Printf.sprintf "%s for the stricter target by solver and %s. A dot marks zero. A dash marks a missing fit." quantity adjective);
    hide "accuracy-share-cost-horizon-control" by_length;
    hide "accuracy-share-cost-shape-control" (not by_length);
    List.iter (fun id -> hide id empty) [ "accuracy-share-cost-sweep-chart"; "accuracy-share-cost-sweep-axis";
      "accuracy-share-cost-sweep-table"; "accuracy-share-cost-sweep-note" ];
    let notice =
      if needs_cap then "Set a work cap to use this filter."
      else if empty then "No solver results match this filter."
      else if !share_cost_filter = Accuracy.All_results then ""
      else Printf.sprintf "Showing %d of %d solver results" (share_cost_solver_count visible) (2 * Array.length all_rows) in
    set "accuracy-share-cost-filter-status" notice;
    hide "accuracy-share-cost-visible-export" (!share_cost_filter = Accuracy.All_results);
    disable "accuracy-share-cost-visible-export" empty;
    Array.iter (fun (horizon, shape, leapfrog, rk4) ->
      let row = Dom_html.createTr document and heading = Dom_html.createTh document in
      let button = Dom_html.createButton document in
      let label = share_cost_label horizon shape in
      let inspect = if by_length then label ^ (if horizon = Accuracy.One_orbit then " orbit" else " orbits")
        else "eccentricity " ^ label in
      attribute heading "scope" "row";
      attribute button "type" "button";
      attribute button "class" "button small";
      attribute button "aria-label" ("Inspect " ^ inspect);
      text button label;
      if shape = setup.shape && horizon = setup.horizon then (
        attribute row "data-current" "";
        attribute button "aria-current" "true");
      let solver = match leapfrog, rk4 with
        | Some _, None -> Accuracy.Leapfrog
        | None, Some _ -> Accuracy.Rk4
        | _ -> setup.solver in
      on button Dom_html.Event.click (fun _ -> open_share_cost_detail horizon shape solver);
      add heading button;
      add row heading;
      let append_delta result =
        let cell = Dom_html.createTd document in
        (match result with
         | None -> attribute cell "aria-label" "Filtered out"
         | Some (result : Accuracy.share_work_comparison) ->
           (match Accuracy.share_cost_increase result with
            | Some work when relative ->
              text cell (if work.extra_evaluations = 0 then "0%" else Printf.sprintf "+%.2f%%" (Accuracy.share_cost_percent work));
              attribute cell "title" (Printf.sprintf "%d → %d evals" work.baseline_evaluations
                (work.baseline_evaluations + work.extra_evaluations))
            | Some work ->
              text cell (if work.extra_evaluations = 0 then "0 evals" else Printf.sprintf "+%d evals" work.extra_evaluations)
            | None ->
              attribute cell "data-result" "no_tested_fit";
              text cell (if Option.is_some result.baseline_run then "Stricter target has no fit" else "Neither target has a fit"));
           Option.iter (append_share_cap_margin cell) (Accuracy.stricter_work_cap_margin ~force_cap:setup.force_budget result));
        add row cell in
      append_delta leapfrog;
      append_delta rk4;
      add table row) visible;
    draw_share_cost_sweep ()
  and render_share_requirements () =
    let setup = !selection in
    let table = get "accuracy-share-requirements-rows" in
    let sweep_table = get "accuracy-eccentricity-requirements-rows" in
    text table "";
    text sweep_table "";
    share_requirements_results := [||];
    match setup.component_tolerance_km, setup.max_above_percent with
    | Some limit, Some maximum ->
      hide "accuracy-share-requirements" false;
      hide "accuracy-eccentricity-requirements" false;
      let component = setup.kepler_component in
      let studies = share_horizon_studies ~component ~limit in
      share_requirements_results := Accuracy.share_requirements_by_eccentricity studies ~maximum;
      let cap = Option.fold ~none:"" ~some:(Printf.sprintf " · Current cap %Ld evals") setup.force_budget in
      let limits = Printf.sprintf "%s · %s tolerance · %s%% target%s"
        (component_error_label component) (tolerance_label limit) (Accuracy.budget_key maximum) cap in
      let length_label horizon =
        let count = Accuracy.orbits horizon in
        Printf.sprintf "%d %s" count (if count = 1 then "orbit" else "orbits") in
      set "accuracy-share-requirements-context" (Printf.sprintf "Eccentricity %s · %s" (Accuracy.shape_key setup.shape) limits);
      set "accuracy-eccentricity-requirements-context" (Printf.sprintf "%s · %s" (length_label setup.horizon) limits);
      let append_result table shape ~label ~active (sample : Accuracy.share_horizon_requirement) =
        let row = Dom_html.createTr document and heading = Dom_html.createTh document in
        let horizon = sample.required_length in
        let eccentricity = Accuracy.shape_key shape in
        attribute heading "scope" "row";
        text heading label;
        if active then attribute row "data-current" "";
        add row heading;
        let add_result solver (fit : Accuracy.share_fit) =
          let required = Int64.of_int fit.chosen.work_run.evaluations in
          let status, notes = if fit.meets_share then
              let above_cap = Option.fold ~none:false ~some:(fun cap -> required > cap) setup.force_budget in
              "meets_share", (if above_cap then [ "Above current cap" ] else [])
            else "closest_tested", [ "Closest tested" ] in
          let context = Printf.sprintf "eccentricity %s over %s" eccentricity (length_label horizon) in
          let open_replay resolution frame =
            if fit.meets_share then (
              selection := { !selection with force_budget = Some required };
              set_force_inputs (Int64.to_string required));
            open_kepler_peak ~horizon shape solver resolution frame;
            render_eccentricity_panel ();
            render_component_planner ();
            (get "accuracy-playhead")##focus in
          let action = if fit.meets_share then Printf.sprintf "Apply a cap of %Ld evaluations and open" required else "Open" in
          append_share_result row ~horizon ~component ~solver ~context ~status ~notes ~action fit.chosen ~open_replay in
        add_result Accuracy.Leapfrog sample.leapfrog_required;
        add_result Accuracy.Rk4 sample.rk4_required;
        add table row in
      Array.iter (fun (sample : Accuracy.share_horizon_requirement) ->
        append_result table setup.shape ~label:(string_of_int (Accuracy.orbits sample.required_length))
          ~active:(sample.required_length = setup.horizon) sample) (requirements_for_shape setup.shape);
      Array.iter (fun (shape, sample) ->
        append_result sweep_table shape ~label:(Accuracy.shape_key shape) ~active:(shape = setup.shape) sample)
        (requirements_for_length setup.horizon);
      draw_share_requirements ()
    | _ ->
      hide "accuracy-share-requirements" true;
      hide "accuracy-eccentricity-requirements" true
  in
  let recalculate () =
    match Accuracy.shape_of_key (get_select "accuracy-shape"),
          Accuracy.resolution_of_key (get_select "accuracy-steps"),
          Accuracy.horizon_of_key (get_select "accuracy-horizon") with
    | Some shape, Some resolution, Some horizon ->
      let solver = Accuracy.solver_of_key (get_select "accuracy-solver") in
      select_study shape resolution horizon solver;
      seek !frame;
      render_phase_panel ();
      render_eccentricity_panel ();
      render_component_planner ();
      render_turnaround_sweep ()
    | _ -> ()
  in
  hide "sandbox" true;
  hide "accuracy" false;
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "accuracy-nav") "aria-current" "page";
  set_select "accuracy-shape" (Accuracy.shape_key setup.shape);
  List.iter (fun id -> set_select id (Accuracy.shape_key setup.shape)) linked_shape_ids;
  set_select "accuracy-steps" (string_of_int (Accuracy.steps setup.resolution));
  set_select "accuracy-horizon" (string_of_int (Accuracy.orbits setup.horizon));
  List.iter (fun id -> set_select id (string_of_int (Accuracy.orbits setup.horizon))) linked_horizon_ids;
  let set_work_curve_view by_target =
    work_by_share := by_target;
    set_select work_curve_view_id (if by_target then "target" else "cap") in
  set_work_curve_view !work_by_share;
  let set_cost_sweep_view by_length =
    cost_by_length := by_length;
    set_select cost_sweep_view_id (if by_length then "length" else "shape") in
  set_cost_sweep_view !cost_by_length;
  let set_share_cost_ranking ranking =
    share_cost_ranking := ranking;
    let value = if ranking = Accuracy.Percentage_increase then "relative" else "absolute" in
    set_select share_cost_rank_id value;
    set_select share_cost_sweep_measure_id value in
  let refresh_share_cost_ranking ranking =
    set_share_cost_ranking ranking;
    (match (!selection).component_tolerance_km, (!selection).share_targets with
     | Some limit, Some targets when kepler_phase () ->
       render_share_cost_summary ~limit targets;
       render_share_cost_sweep ~limit targets
     | _ -> ());
    render_share () in
  set_share_cost_ranking !share_cost_ranking;
  set_select share_cost_filter_id (filter_key !share_cost_filter);
  click "accuracy-share-cost-cap-cases-close" (fun () ->
    let previous = !cap_cases in
    cap_cases := None;
    (match (!selection).component_tolerance_km, (!selection).share_targets with
     | Some limit, Some targets -> render_share_cost_cap_summary ~limit targets
     | _ -> ());
    render_share ();
    let previous_button = Option.bind previous (fun (filter, solver) ->
      Dom_html.getElementById_opt (cap_count_button_id filter solver)) in
    (Option.value previous_button ~default:(get "accuracy-share-cost-cap-summary-title"))##focus);
  on (get share_cost_filter_id) Dom_html.Event.change (fun _ ->
    share_cost_filter := filter_of_key (get_select share_cost_filter_id);
    (match (!selection).component_tolerance_km, (!selection).share_targets with
     | Some limit, Some targets when kepler_phase () -> render_share_cost_sweep ~limit targets
     | _ -> ());
    render_share ());
  on (get work_curve_view_id) Dom_html.Event.change (fun _ ->
    set_work_curve_view (get_select work_curve_view_id = "target");
    render_share_cap_curve ();
    render_share ());
  on (get cost_sweep_view_id) Dom_html.Event.change (fun _ ->
    set_cost_sweep_view (get_select cost_sweep_view_id = "length");
    if kepler_phase () then render_share_cost ();
    render_share ());
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ ->
    refresh_share_cost_ranking (if get_select id = "relative" then Accuracy.Percentage_increase else Added_evaluations)))
    [ share_cost_rank_id; share_cost_sweep_measure_id ];
  on Dom_html.window Dom_html.Event.hashchange (fun _ ->
    let fragment = location_fragment () in
    if fragment = work_by_share_fragment || fragment = "#accuracy-share-cap-curve" then (
      set_work_curve_view (fragment = work_by_share_fragment);
      if kepler_phase () then render_share_cap_curve ();
      render_share ());
    if fragment = Accuracy_csv.share_cost_length_fragment || fragment = Accuracy_csv.share_cost_sweep_fragment then (
      set_cost_sweep_view (fragment = Accuracy_csv.share_cost_length_fragment);
      if kepler_phase () then render_share_cost ();
      render_share ());
    if fragment = share_cost_relative_fragment || fragment = share_cost_summary_fragment then
      refresh_share_cost_ranking (if fragment = share_cost_relative_fragment then Accuracy.Percentage_increase else Added_evaluations));
  set_select "accuracy-solver" (Accuracy.solver_key setup.solver);
  set_select "accuracy-metric" (if setup.round_trip then Accuracy.return_view_key setup.return_view else Accuracy.metric_key setup.metric);
  set_select "accuracy-axis" (Accuracy.axis_key setup.axis);
  set_select "accuracy-objective" (Accuracy.objective_key setup.objective);
  set_select phase_step_id (Accuracy.phase_view_key setup.phase_view);
  set_select component_id (Accuracy.position_component_key setup.kepler_component);
  set_select eccentricity_component_id (Accuracy.position_component_key setup.kepler_component);
  update_phase_step_labels ();
  update_timeline ();
  set_input budget_id (Option.fold ~none:"" ~some:Accuracy.budget_key setup.budget_km);
  set_force_inputs (Option.fold ~none:"" ~some:Int64.to_string setup.force_budget);
  set_tolerance_inputs (Option.fold ~none:"" ~some:Accuracy.budget_key setup.component_tolerance_km);
  set_input cap_compare_tolerance_id (Option.fold ~none:"" ~some:Accuracy.budget_key !cap_compare_tolerance);
  on (input cap_compare_tolerance_id) Dom_html.Event.input (fun _ ->
    cap_compare_tolerance := Accuracy.budget_of_key (budget_text cap_compare_tolerance_id);
    (match (!selection).component_tolerance_km, (!selection).share_targets with
     | Some limit, Some targets when kepler_phase () -> render_share_cost_cap_steps ~limit targets
     | _ -> ());
    render_replay_crossings ();
    render_share ());
  (input replay_half_step_id)##.checked := Js.bool !show_replay_half_step;
  on (input replay_half_step_id) Dom_html.Event.change (fun _ ->
    show_replay_half_step := Js.to_bool (input replay_half_step_id)##.checked;
    share_replay_crossings := true;
    render_replay_crossings ();
    render_share ());
  let update_share_cost () =
    let baseline_text = budget_text share_cost_baseline_id and stricter_text = budget_text share_cost_stricter_id in
    let baseline = Accuracy.share_percent_of_key baseline_text and stricter = Accuracy.share_percent_of_key stricter_text in
    let invalid_baseline = baseline_text <> "" && Option.is_none baseline in
    let invalid_stricter = stricter_text <> "" && Option.is_none stricter in
    let reversed = match baseline, stricter with Some first, Some second -> second > first | _ -> false in
    attribute (get share_cost_baseline_id) "aria-invalid" (string_of_bool invalid_baseline);
    attribute (get share_cost_stricter_id) "aria-invalid" (string_of_bool (invalid_stricter || reversed));
    set "accuracy-share-cost-status"
      (if invalid_baseline || invalid_stricter then "Enter percentages between 0 and 100."
       else if reversed then "The stricter target must be at or below the baseline."
       else if Option.is_none baseline || Option.is_none stricter then "Enter both targets to compare required work."
       else "");
    let share_targets = match baseline, stricter with
      | Some baseline, Some stricter -> Accuracy.share_target_pair ~baseline ~stricter
      | _ -> None in
    selection := { !selection with share_targets };
    if kepler_phase () then render_share_cost ();
    render_share () in
  Option.iter (fun (targets : Accuracy.share_target_pair) ->
    set_input share_cost_baseline_id (Accuracy.budget_key targets.baseline_target);
    set_input share_cost_stricter_id (Accuracy.budget_key targets.stricter_target)) setup.share_targets;
  update_share_cost ();
  List.iter (fun id -> on (input id) Dom_html.Event.input (fun _ -> update_share_cost ()))
    [ share_cost_baseline_id; share_cost_stricter_id ];
  set_input max_above_id (Option.fold ~none:"" ~some:Accuracy.budget_key setup.max_above_percent);
  on (input max_above_id) Dom_html.Event.input (fun _ ->
    selection := { !selection with max_above_percent = Accuracy.share_percent_of_key (budget_text max_above_id) };
    if kepler_phase () then (
      render_share_target (); render_share_horizons (); render_share_horizon_curve ();
      render_share_cap_curve (); render_share_requirements ());
    render_share ());
  let change_tolerance id =
    let other = if id = tolerance_id then horizon_tolerance_id else tolerance_id in
    set_input other (Js.to_string (input id)##.value);
    selection := { !selection with component_tolerance_km = Accuracy.budget_of_key (budget_text id) };
    render_component_planner ();
    render_replay_crossings ();
    render_share () in
  List.iter (fun id -> on (input id) Dom_html.Event.input (fun _ -> change_tolerance id)) [ tolerance_id; horizon_tolerance_id ];
  let change_shape id =
    Option.iter (fun shape ->
      open_kepler_peak shape (!selection).solver (!selection).resolution !frame;
      render_eccentricity_panel ();
      render_component_planner ()) (Accuracy.shape_of_key (get_select id)) in
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ -> change_shape id)) linked_shape_ids;
  on (input budget_id) Dom_html.Event.input (fun _ ->
    selection := { !selection with budget_km = Accuracy.budget_of_key (budget_text budget_id) };
    render_sweep ();
    render_share ());
  List.iter (fun id -> on (input id) Dom_html.Event.input (fun _ ->
    apply_force_budget (Js.to_string (input id)##.value))) force_input_ids;
  let show_replay solver resolution =
    set_select "accuracy-solver" (Accuracy.solver_key solver);
    set_select "accuracy-steps" (string_of_int (Accuracy.steps resolution));
    recalculate ();
    (get "accuracy-steps")##focus in
  click replay_id (fun () -> Option.iter (show_replay (!selection).solver) !replay_choice);
  click force_replay_id (fun () ->
    Option.iter (fun (sample : Accuracy.work_sample) ->
      show_replay sample.solver (Accuracy.resolution_to_show sample.steps)) !force_choice);
  let open_disagreement_pair solver resolution =
    share_replay_crossings := true;
    set_select "accuracy-solver" (Accuracy.solver_key solver);
    set_select "accuracy-steps" (string_of_int (Accuracy.steps resolution));
    recalculate ();
    (get "accuracy-replay-crossings-title")##focus in
  List.iter (fun resolution ->
    click (disagreement_resolution_id resolution ^ "-open") (fun () -> open_disagreement_pair (!selection).solver resolution);
    List.iter (fun solver ->
      click (disagreement_solver_id solver resolution ^ "-open") (fun () -> open_disagreement_pair solver resolution))
      comparison_solvers) Accuracy.resolutions;
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ -> recalculate ()))
    [ "accuracy-shape"; "accuracy-steps"; "accuracy-horizon"; "accuracy-solver" ];
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ ->
    set_select "accuracy-horizon" (get_select id);
    recalculate ())) linked_horizon_ids;
  on (get "accuracy-metric") Dom_html.Event.change (fun _ ->
    let key = get_select "accuracy-metric" in
    let return_view = Accuracy.return_view_of_key key in
    let round_trip = Option.is_some return_view in
    let same_direction = round_trip = (!selection).round_trip in
    selection := { !selection with metric = Accuracy.metric_of_key key; round_trip
      ; return_view = Option.value return_view ~default:Accuracy.Position_mismatch };
    update_timeline ();
    seek (if same_direction then !frame else turnaround_frame () - !frame);
    render_phase_panel ();
    render_eccentricity_panel ();
    render_component_planner ();
    render_turnaround_sweep ());
  on (get phase_step_id) Dom_html.Event.change (fun _ ->
    selection := { !selection with phase_view = Accuracy.phase_view_of_key (get_select phase_step_id) };
    render_phase_panel ();
    render_share ());
  let change_component id =
    let key = get_select id in
    let kepler_component = Accuracy.position_component_of_key key in
    selection := { !selection with kepler_component };
    set_select component_id key;
    set_select eccentricity_component_id key;
    update_error_labels ();
    render ();
    render_phase_panel ();
    render_eccentricity_panel ();
    render_component_planner () in
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ -> change_component id)) [ component_id; eccentricity_component_id ];
  let read_turnaround () = int_of_string_opt (Js.to_string (input turnaround_id)##.value) in
  on (input turnaround_id) Dom_html.Event.input (fun _ -> Option.iter show_turnaround (read_turnaround ()));
  on (input turnaround_id) Dom_html.Event.change (fun _ ->
    Option.iter (fun index ->
      if (!selection).round_trip && index <> turnaround_frame () then choose_turnaround index !frame) (read_turnaround ()));
  on (get "accuracy-axis") Dom_html.Event.change (fun _ ->
    selection := { !selection with axis = Accuracy.axis_of_key (get_select "accuracy-axis") };
    render_sweep ();
    render_share ());
  on (get "accuracy-objective") Dom_html.Event.change (fun _ ->
    selection := { !selection with objective = Accuracy.objective_of_key (get_select "accuracy-objective") };
    render_sweep ();
    render_share ());
  on (input "accuracy-playhead") Dom_html.Event.input (fun _ ->
    Option.iter seek (int_of_string_opt (Js.to_string (input "accuracy-playhead")##.value)));
  click "accuracy-start" (fun () -> seek 0);
  click "accuracy-peak" (fun () ->
    let peak = if (!selection).round_trip then (
        let run = (return_pass ()).coarse_return in
        if growth_view () then run.growth_peak_frame else run.return_peak_frame)
      else Accuracy.error_peak_frame (replay_metric !selection) (!result).coarse in
    seek peak);
  let jump_to_growth choose =
    if growth_view () then (
      let run : Accuracy.return_run = choose (return_pass ()) in
      seek run.growth_peak_frame;
      (get "accuracy-playhead")##focus)
  in
  click "accuracy-growth-angle-coarse" (fun () -> jump_to_growth (fun returned -> returned.coarse_return));
  click "accuracy-growth-angle-fine" (fun () -> jump_to_growth (fun returned -> returned.fine_return));
  click "accuracy-end" (fun () -> seek (last_frame ()));
  click "accuracy-play" (fun () ->
    if !frame = last_frame () then frame := 0;
    playing := not !playing;
    render ());
  click "accuracy-share" (fun () ->
    playing := false;
    sharing := not !sharing;
    set "accuracy-share-status" "";
    render ());
  click "accuracy-copy" (Share_link.copy ~input_id:"accuracy-url" ~panel_id:"accuracy-share-box" ~status_id:"accuracy-share-status");
  click "accuracy-export" (fun () ->
    let setup = snapshot () in
    let steps = Accuracy.steps setup.resolution in
    let suffix = match setup.solver with Accuracy.Leapfrog -> "" | Accuracy.Rk4 -> "-rk4" in
    let cut = if setup.round_trip && turnaround_frame () < forward_last () then
        Printf.sprintf "-turn%d" (turnaround_frame ()) else "" in
    let growth = if growth_view () then "-growth" else "" in
    let filename = Printf.sprintf "orbit-lab-%s-e%s-%d-orbits-%d-%d%s%s%s.csv"
      (if setup.round_trip then "return" else "accuracy")
      (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) steps (2 * steps) suffix cut growth in
    let contents = if setup.round_trip then Accuracy_csv.render_retrace setup !result (return_pass ())
      else Accuracy_csv.render setup !result in
    download_csv ~link_id:"accuracy-download" ~filename contents);
  click "accuracy-replay-crossings-export" (fun () ->
    let setup = snapshot () in
    match setup.component_tolerance_km, !cap_compare_tolerance, !replay_crossings_cache with
    | Some primary, Some comparison, Some (key, exposures, half_step, _)
      when kepler_phase () && key = replay_crossings_key setup primary comparison ->
      let filename = Printf.sprintf "orbit-lab-replay-crossings-e%s-%d-orbits-%d-%s-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.steps setup.resolution)
        (Accuracy.solver_key setup.solver) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-replay-crossings-download" ~filename
        (Accuracy_csv.render_replay_crossings ?half_step setup ~primary ~comparison exposures)
    | _ -> ());
  click "accuracy-replay-disagreement-export" (fun () ->
    let setup = snapshot () in
    match setup.component_tolerance_km, !cap_compare_tolerance, !replay_crossings_cache with
    | Some primary, Some comparison, Some (key, _, _, Some ((primary_windows, comparison_windows) as disagreements))
      when kepler_phase () && key = replay_crossings_key setup primary comparison
           && (primary_windows <> [] || comparison_windows <> []) ->
      let filename = Printf.sprintf "orbit-lab-replay-disagreements-e%s-%d-orbits-%d-%s-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.steps setup.resolution)
        (Accuracy.solver_key setup.solver) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-replay-disagreement-download" ~filename
        (Accuracy_csv.render_replay_disagreements setup ~primary ~comparison disagreements)
    | _ -> ());
  let replay_resolution_report () =
    let setup = snapshot () in
    match setup.component_tolerance_km, !cap_compare_tolerance, !disagreement_sweep_cache with
    | Some primary, Some comparison, Some (cached, by_solver)
      when kepler_phase () && !show_replay_half_step && cached = replay_tolerance_key setup primary comparison ->
      Some (setup, primary, comparison, by_solver)
    | _ -> None in
  click "accuracy-replay-resolution-export" (fun () ->
    Option.iter (fun ((setup : Accuracy.setup), primary, comparison, by_solver) ->
      let filename = Printf.sprintf "orbit-lab-replay-resolution-e%s-%d-orbits-%s-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.solver_key setup.solver)
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-replay-resolution-download" ~filename
        (Accuracy_csv.render_replay_resolution_comparison setup ~primary ~comparison (List.assoc setup.solver by_solver)))
      (replay_resolution_report ()));
  click "accuracy-replay-solver-export" (fun () ->
    Option.iter (fun ((setup : Accuracy.setup), primary, comparison, by_solver) ->
      let filename = Printf.sprintf "orbit-lab-replay-solvers-e%s-%d-orbits-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-replay-solver-download" ~filename
        (Accuracy_csv.render_replay_solver_comparison setup ~primary ~comparison by_solver))
      (replay_resolution_report ()));
  click "accuracy-phase-export" (fun () ->
    match !phase_cache with
    | Some (key, Matched_phase matched, _) when phase_visible () && key = phase_key () ->
      let setup = !selection in
      let forward = kepler_phase () in
      let shape = Accuracy.shape_key setup.shape and orbits = Accuracy.orbits setup.horizon in
      let filename = if forward then
          let suffix = if setup.kepler_component = Accuracy.Total then ""
            else "-" ^ Accuracy.position_component_key setup.kepler_component in
          Printf.sprintf "orbit-lab-kepler-phase-e%s-%d-orbits%s.csv" shape orbits suffix
        else Printf.sprintf "orbit-lab-phase-e%s-%d-orbits-turn%d.csv" shape orbits (turnaround_frame ()) in
      download_csv ~link_id:"accuracy-phase-download" ~filename (Accuracy_csv.render_matched_phase ~forward setup matched)
    | _ -> ());
  click "accuracy-eccentricity-export" (fun () ->
    if kepler_phase () then (
      let setup = !selection in
      let filename = Printf.sprintf "orbit-lab-eccentricity-%d-orbits-%s.csv"
        (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-eccentricity-download" ~filename
        (Accuracy_csv.render_eccentricity_sweep setup (eccentricity_samples setup.horizon))));
  click "accuracy-component-plan-export" (fun () ->
    if kepler_phase () then (
      let setup = !selection in
      Option.iter (fun limit ->
        let filename = Printf.sprintf "orbit-lab-tolerance-%d-orbits-%s.csv"
          (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
        download_csv ~link_id:"accuracy-component-plan-download" ~filename
          (Accuracy_csv.render_component_tolerance setup ~limit !tolerance_results)) setup.component_tolerance_km));
  click "accuracy-tolerance-curve-export" (fun () ->
    let setup = !selection in
    match !tolerance_curve_cache with
    | Some (key, curves) when kepler_phase () && key = tolerance_curve_key setup && Option.is_some setup.component_tolerance_km ->
      let filename = Printf.sprintf "orbit-lab-tolerance-curve-e%s-%d-orbits-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-tolerance-curve-download" ~filename (Accuracy_csv.render_tolerance_curve setup curves)
    | _ -> ());
  click "accuracy-horizon-plan-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.force_budget with
    | Some limit, Some force_limit when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-horizon-plan-e%s-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-horizon-plan-download" ~filename
        (Accuracy_csv.render_horizon_tolerance setup ~limit ~force_limit !horizon_results)
    | _ -> ());
  click "accuracy-horizon-sweep-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.force_budget with
    | Some limit, Some force_limit when kepler_phase () ->
      let filename = "orbit-lab-longest-fits-" ^ Accuracy.position_component_key setup.kepler_component ^ ".csv" in
      download_csv ~link_id:"accuracy-horizon-sweep-download" ~filename
        (Accuracy_csv.render_longest_horizons setup ~limit ~force_limit !horizon_sweep_results)
    | _ -> ());
  click "accuracy-crossing-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.force_budget with
    | Some limit, Some force_limit when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-crossings-e%s-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-crossing-download" ~filename
        (Accuracy_csv.render_horizon_crossings setup ~limit ~force_limit !horizon_results)
    | _ -> ());
  click "accuracy-excursion-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.force_budget with
    | Some limit, Some force_limit when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-excursions-e%s-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-excursion-download" ~filename
        (Accuracy_csv.render_horizon_excursions setup ~limit ~force_limit !horizon_results)
    | _ -> ());
  click "accuracy-exposure-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.force_budget with
    | Some limit, Some force_limit when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-share-%d-orbits-%s.csv" (Accuracy.orbits setup.horizon)
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-exposure-download" ~filename
        (Accuracy_csv.render_eccentricity_exposure setup ~limit ~force_limit !exposure_sweep_results)
    | _ -> ());
  click "accuracy-force-exposure-export" (fun () ->
    let setup = !selection in
    match !force_exposure_cache, setup.component_tolerance_km with
    | Some (key, curves), Some limit when kepler_phase () && key = force_exposure_key setup ->
      let filename = Printf.sprintf "orbit-lab-work-cap-e%s-%d-orbits-%s.csv" (Accuracy.shape_key setup.shape)
        (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-force-exposure-download" ~filename
        (Accuracy_csv.render_force_exposure setup ~limit curves)
    | _ -> ());
  click "accuracy-share-target-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.max_above_percent with
    | Some limit, Some maximum when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-share-target-%d-orbits-%s.csv" (Accuracy.orbits setup.horizon)
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-target-download" ~filename
        (Accuracy_csv.render_share_target setup ~limit ~maximum !share_target_results)
    | _ -> ());
  click "accuracy-share-horizon-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.max_above_percent, setup.force_budget with
    | Some limit, Some maximum, Some _ when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-share-horizons-e%s-%s.csv" (Accuracy.shape_key setup.shape)
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-horizon-download" ~filename
        (Accuracy_csv.render_share_horizons setup ~limit ~maximum !share_horizon_results)
    | _ -> ());
  click "accuracy-share-horizon-sweep-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.max_above_percent, setup.force_budget with
    | Some limit, Some maximum, Some _ when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-longest-share-horizons-%s.csv" (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-horizon-sweep-download" ~filename
        (Accuracy_csv.render_longest_share_horizons setup ~limit ~maximum !share_horizon_sweep_results)
    | _ -> ());
  click "accuracy-share-horizon-curve-export" (fun () ->
    let setup = !selection in
    match !share_horizon_curve_cache, setup.component_tolerance_km with
    | Some (key, curves), Some limit when kepler_phase () && key = share_horizon_curve_key setup ->
      let filename = Printf.sprintf "orbit-lab-share-thresholds-e%s-%s.csv" (Accuracy.shape_key setup.shape)
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-horizon-curve-download" ~filename
        (Accuracy_csv.render_share_horizon_curve setup ~limit curves)
    | _ -> ());
  click "accuracy-share-cap-curve-export" (fun () ->
    let setup = !selection in
    match !share_cap_curve_cache, setup.component_tolerance_km with
    | Some (key, curves), Some limit when kepler_phase () && key = force_exposure_key setup ->
      let kind = if !work_by_share then "required-work-thresholds" else "work-share" in
      let filename = Printf.sprintf "orbit-lab-%s-e%s-%d-orbits-%s.csv" kind (Accuracy.shape_key setup.shape)
        (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-cap-curve-download" ~filename
        (Accuracy_csv.render_share_cap_curve ~by_target:!work_by_share setup ~limit curves)
    | _ -> ());
  click "accuracy-share-requirements-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.max_above_percent with
    | Some limit, Some maximum when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-required-caps-e%s-%s.csv" (Accuracy.shape_key setup.shape)
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-requirements-download" ~filename
        (Accuracy_csv.render_share_horizon_requirements setup ~limit ~maximum (requirements_for_shape setup.shape))
    | _ -> ());
  click "accuracy-share-cost-export" (fun () ->
    let setup = !selection in
    match share_cost_for_shape setup.shape (share_cost_for_length setup.horizon), setup.component_tolerance_km, setup.share_targets with
    | Some sample, Some limit, Some targets when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-share-cost-e%s-%d-orbits-%s.csv" (Accuracy.shape_key setup.shape)
        (Accuracy.orbits setup.horizon) (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-cost-download" ~filename
        (Accuracy_csv.render_share_work_comparison setup ~limit targets (sample.leapfrog_cost, sample.rk4_cost))
    | _ -> ());
  click "accuracy-share-cost-sweep-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.share_targets with
    | Some limit, Some targets when kepler_phase () ->
      let component = Accuracy.position_component_key setup.kepler_component in
      let filename, csv =
        if !cost_by_length then
          Printf.sprintf "orbit-lab-share-cost-by-run-length-e%s-%s.csv" (Accuracy.shape_key setup.shape) component,
          Accuracy_csv.render_share_work_cost_lengths setup ~limit targets (share_cost_lengths setup.shape)
        else
          Printf.sprintf "orbit-lab-share-cost-by-eccentricity-%d-orbits-%s.csv" (Accuracy.orbits setup.horizon) component,
          Accuracy_csv.render_share_work_cost_sweep setup ~limit targets (share_cost_for_length setup.horizon) in
      download_csv ~link_id:"accuracy-share-cost-sweep-download" ~filename csv
    | _ -> ());
  click "accuracy-share-cost-visible-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.share_targets with
    | Some limit, Some targets when kepler_phase () && !share_cost_filter <> Accuracy.All_results ->
      let rows = filtered_share_cost_rows ~filter:!share_cost_filter setup (share_cost_sweep_rows setup) in
      if Array.length rows > 0 then (
        let scope = if !cost_by_length then "e" ^ Accuracy.shape_key setup.shape
          else Printf.sprintf "%d-orbits" (Accuracy.orbits setup.horizon) in
        let filename = Printf.sprintf "orbit-lab-share-cost-visible-%s-%s-%s.csv"
          (filter_key !share_cost_filter) scope (Accuracy.position_component_key setup.kepler_component) in
        download_csv ~link_id:"accuracy-share-cost-visible-download" ~filename
          (Accuracy_csv.render_visible_share_work_costs setup ~limit ~view_suffix:(visible_share_cost_suffix ()) targets rows))
    | _ -> ());
  click "accuracy-share-cost-cap-cases-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.share_targets, !cap_cases with
    | Some limit, Some targets, Some (filter, solver) when kepler_phase () ->
      let rows = share_cost_cap_case_rows setup filter solver in
      if Array.length rows > 0 then (
        let scope = Option.fold ~none:"all" ~some:Accuracy.solver_key solver in
        let filename = Printf.sprintf "orbit-lab-share-cost-cases-%s-%s-%s.csv"
          (filter_key filter) scope (Accuracy.position_component_key setup.kepler_component) in
        download_csv ~link_id:"accuracy-share-cost-cap-cases-download" ~filename
          (Accuracy_csv.render_visible_share_work_costs setup ~limit ~view_suffix:(cap_cases_suffix filter solver) targets rows))
    | _ -> ());
  click "accuracy-share-cost-grid-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.share_targets with
    | Some limit, Some targets when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-share-cost-all-%s.csv" (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-cost-grid-download" ~filename
        (Accuracy_csv.render_share_work_cost_grid setup ~limit targets !share_cost_results)
    | _ -> ());
  click "accuracy-share-cost-cap-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.share_targets, setup.force_budget with
    | Some limit, Some targets, Some force_cap when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-share-cost-cap-%Ld-%s.csv" force_cap
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-share-cost-cap-download" ~filename
        (Accuracy_csv.render_share_work_cost_grid ~force_cap setup ~limit targets !share_cost_results)
    | _ -> ());
  click "accuracy-share-cost-cap-curve-export" (fun () ->
    let setup = snapshot () in
    match setup.component_tolerance_km, setup.share_targets with
    | Some limit, Some targets when kepler_phase () ->
      let steps = Accuracy.share_cost_cap_steps !share_cost_results in
      if Array.length steps > 0 then (
        let component = Accuracy.position_component_key setup.kepler_component in
        let filename = "orbit-lab-share-cost-cap-thresholds-" ^ component ^ ".csv" in
        download_csv ~link_id:"accuracy-share-cost-cap-curve-download" ~filename
          (Accuracy_csv.render_share_cost_cap_thresholds ?compare_tolerance:!cap_compare_tolerance setup
            ~limit ~case_count:(share_cost_case_total ()) targets steps))
    | _ -> ());
  click "accuracy-share-cost-cap-changes-export" (fun () ->
    let setup = snapshot () in
    match setup.component_tolerance_km, !cap_compare_tolerance, setup.share_targets, setup.force_budget with
    | Some limit, Some compare_tolerance, Some targets, Some force_cap when kepler_phase () ->
      let steps = Accuracy.share_cost_cap_steps !share_cost_results in
      let changes = share_cost_cap_changes setup.force_budget (Option.map fst (cap_comparison steps)) in
      if changes <> [] then (
        let component = Accuracy.position_component_key setup.kepler_component in
        let filename = Printf.sprintf "orbit-lab-share-cost-cap-changes-%Ld-%s.csv" force_cap component in
        download_csv ~link_id:"accuracy-share-cost-cap-changes-download" ~filename
          (Accuracy_csv.render_share_cost_cap_changes setup ~limit ~compare_tolerance ~force_cap targets changes))
    | _ -> ());
  click "accuracy-eccentricity-requirements-export" (fun () ->
    let setup = !selection in
    match setup.component_tolerance_km, setup.max_above_percent with
    | Some limit, Some maximum when kepler_phase () ->
      let filename = Printf.sprintf "orbit-lab-required-caps-by-eccentricity-%s.csv"
        (Accuracy.position_component_key setup.kepler_component) in
      download_csv ~link_id:"accuracy-eccentricity-requirements-download" ~filename
        (Accuracy_csv.render_share_requirements_by_eccentricity setup ~limit ~maximum !share_requirements_results)
    | _ -> ());
  click "accuracy-turnaround-export" (fun () ->
    Option.iter (fun (samples, _) ->
      let setup = !selection in
      let filename = Printf.sprintf "orbit-lab-turnaround-e%s-%d-orbits-%d-%s.csv"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon)
        (Accuracy.steps setup.resolution) (Accuracy.solver_key setup.solver) in
      download_csv ~link_id:"accuracy-turnaround-download" ~filename (Accuracy_csv.render_turnaround_sweep setup samples))
      !turnaround_cache);
  on Dom_html.window Dom_html.Event.resize (fun _ ->
    render (); render_sweep (); render_turnaround_selection (); render_eccentricity_panel ();
    draw_tolerance_curve (); draw_horizon_sweep (); draw_crossings (); draw_exposure_sweep ();
    draw_force_exposure (); draw_share_target (); draw_share_horizons (); draw_share_horizon_sweep ();
    draw_share_horizon_curve (); draw_share_cap_curve (); draw_share_requirements (); draw_share_cost_sweep ();
    let steps = Accuracy.share_cost_cap_steps !share_cost_results in
    draw_share_cost_cap_steps steps (Option.map snd (cap_comparison steps)));
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () ->
    if !playing then (
      let last = last_frame () and stride = Accuracy.intervals_per_orbit in
      let frames_per_tick = (last + stride - 1) / stride in
      frame := min last (!frame + frames_per_tick);
      if !frame = last then playing := false;
      render ()))) (Js.number_of_float 33.));
  render ();
  render_sweep ();
  render_phase_panel ();
  render_eccentricity_panel ();
  render_component_planner ();
  render_turnaround_sweep ()
