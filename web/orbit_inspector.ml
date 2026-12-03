open Js_of_ocaml
open Orbit
open Browser

let path_label = function
  | Orbit_estimate.Elliptic _ -> "Bound ellipse"
  | Parabolic -> "Escape threshold"
  | Hyperbolic _ -> "Unbound hyperbola"
  | Radial -> "Radial motion"

let direction_label = function
  | Orbit_shape.Clockwise -> "Clockwise"
  | Counterclockwise -> "Counterclockwise"

let show id format = function None -> set id "—" | Some value -> set id (format value)

let drawable (orbit : Orbit_estimate.t) = orbit.path <> Radial

let massive_pair = function
  | Some (_, body) as pair when not (Physics.is_tracer body) -> pair
  | _ -> None

let render_tides pair =
  let pair = massive_pair pair in
  hide "tidal-forces" (Option.is_none pair);
  if details_open "tidal-forces" then (
    let estimate = Option.bind pair (fun (reference, body) -> Tides.estimate ~reference body) in
    hide "tidal-unavailable" (Option.is_some estimate);
    hide "tidal-reading" (Option.is_none estimate);
    Option.iter (fun (reading : Tides.t) ->
      let acceleration value = numeric value ^ " m/s²" in
      let relative value =
        acceleration value ^ " · " ^ numeric (100. *. value /. reading.surface_gravity) ^ "% of surface gravity" in
      set "tidal-near" (relative reading.near_outward);
      set "tidal-far" (relative reading.far_outward);
      attribute (get "tidal-far-arrow") "style"
        (Printf.sprintf "width: %.2f%%" (100. *. reading.far_outward /. reading.near_outward));
      set "tidal-surface" (acceleration reading.surface_gravity);
      set "tidal-separation" (length reading.separation);
      hide "tidal-roche" (Option.is_none reading.fluid_roche_distance);
      Option.iter (fun roche ->
        let inside = reading.separation < roche in
        set "tidal-roche-distance" (length roche);
        set "tidal-roche-ratio" (numeric (reading.separation /. roche) ^ "×");
        attribute (get "tidal-roche-status") "data-inside" (string_of_bool inside);
        set "tidal-roche-status" (if inside then "Inside the fluid Roche estimate" else "At or outside the fluid Roche estimate"))
        reading.fluid_roche_distance)
      estimate)

type forecast_jump = { span : int; step : int }

type response_plan = { planned_seconds : float; planned_heat_percent : float option }

type duration_reading = { curve : Tidal_forecast_plot.duration_curve; selected : Tides.heat_duration_sample }

type comparison_reading =
  { seconds : float
  ; model : Tides.synchronization
  ; peak_jump : forecast_jump option
  ; target_jump : forecast_jump option
  ; heat_target_percent : float option
  ; heat_interval : Tides.heat_interval option
  ; interval_peaks : Tides.heat_interval_peaks option
  ; interval_model_peaks : Tides.heat_interval_model_peaks option
  ; duration_reading : duration_reading option
  ; interval_start_jump : forecast_jump option
  ; interval_end_jump : forecast_jump option
  ; primary_heat_jump : forecast_jump option
  ; second_heat_jump : forecast_jump option
  }

type locking_reading =
  { body_id : int
  ; reference_id : int
  ; response_seconds : float
  ; forecast : Tides.synchronization
  ; elapsed_years : float
  ; preview_span : int
  ; reduction_percent : float option
  ; planned_response : response_plan option
  ; target_jump : forecast_jump option
  ; comparison : comparison_reading option
  }

let number_entered field =
  Js.to_string field##.value <> "" || Js.to_bool field##.validity##.badInput

let positive_response field =
  let seconds = Js.float_of_number field##.valueAsNumber in
  if Float.is_finite seconds && seconds > 0. then Some seconds else None

let format_quantity value = numeric (if value = 0. then 0. else value)
let quantity unit value = format_quantity value ^ " " ^ unit

let target_time_label ~synchronized ~percent = function
  | Some target -> period_label target.Tides.elapsed_years
  | None when synchronized && Option.is_some percent -> "Already synchronous"
  | None -> "—"

let forecast_end_years ~span (model : Tides.synchronization) =
  float_of_int span *. model.relaxation_years

let forecast_end_label ~span model = period_label (forecast_end_years ~span model)

let extend_jump ~span ~clock ~years step_at =
  Option.bind (Tides.preview_span_covering ~minimum:(span + 1) clock ~years) (fun span ->
    Option.map (fun step -> { span; step }) (step_at span))

let plan_target_jump ?(goal = Tides.Spin_reduction) ~span ~clock ~model ~percent = function
  | None -> None
  | Some target ->
    (match target.Tides.preview_step with
     | Some step -> Some { span; step }
     | None ->
       extend_jump ~span ~clock ~years:target.elapsed_years (fun span ->
         Option.bind percent (fun percent ->
           Option.bind (Tides.forecast_target ~goal ~span ~preview_clock:clock model ~percent)
             (fun target -> target.Tides.preview_step))))

let plot_target ~horizon ~fraction primary second =
  let plot_time target = Option.bind target (fun target ->
    Option.map (fun _ -> target.Tides.elapsed_years /. horizon) target.Tides.preview_step) in
  { Tidal_forecast_plot.fraction; primary_time_fraction = plot_time primary
  ; second_time_fraction = plot_time second }

let set_jump_label id ~span ~label jump =
  let label =
    match jump with
    | Some jump when jump.span > span -> "Extend and " ^ String.uncapitalize_ascii label
    | _ -> label in
  set id label

let nearest_jump ~span model ~years =
  Option.map (fun (span, step) -> { span; step }) (Tides.nearest_preview_sample ~minimum:span model ~years)

let render_time_seek ~span model =
  let field = input "tidal-lock-seek-years" in
  let entered = number_entered field in
  let years = Js.float_of_number field##.valueAsNumber in
  let valid = Float.is_finite years && years >= 0. in
  let jump = if valid then nearest_jump ~span model ~years else None in
  let note =
    match jump with
    | Some jump when jump.span > span -> Printf.sprintf "This extends the preview to %d relaxation times." jump.span
    | None when not entered -> ""
    | None when not valid -> "Enter a finite elapsed time of zero or more years."
    | None -> "This time is beyond the available forecast spans."
    | Some _ -> "" in
  attribute field "aria-invalid" (string_of_bool (entered && Option.is_none jump));
  set "tidal-lock-seek-note" note;
  hide "tidal-lock-seek-note" (note = "");
  disable "tidal-lock-seek-submit" (Option.is_none jump);
  set_jump_label "tidal-lock-seek-submit" ~span ~label:"Go to time" jump;
  jump

let render_response_plan ~forecast_at ~model ~response_seconds ~percent =
  if not (details_open "tidal-lock-response-plan") then None
  else (
    let field = input "tidal-lock-plan-years" in
    let entered = number_entered field in
    let years = positive_response field in
    let choice = get_select "tidal-lock-plan-goal" in
    let share_goal = choice = "heat" and energy_goal = choice = "energy" in
    let heat_goal = share_goal || energy_goal in
    let heat_field = input "tidal-lock-plan-heat-percent" in
    let energy_field = input "tidal-lock-plan-heat-joules" in
    let energy_entered = number_entered energy_field in
    let energy = positive_response energy_field in
    let limit = if energy_goal then Option.bind (Tides.heat_limit_joules model)
      (fun limit -> if limit > 0. then Some limit else None) else None in
    let goal, percent =
      if energy_goal then
        Tides.Heat_fraction, Option.bind energy (fun joules -> Tides.heat_target_percent model ~joules)
      else if share_goal then
        let percent = Js.float_of_number heat_field##.valueAsNumber in
        Tides.Heat_fraction, (if Tides.valid_target_percent percent then Some percent else None)
      else Tides.Spin_reduction, percent in
    let heat = if energy_goal then energy
      else if share_goal then Option.bind percent (fun percent -> Tides.heat_target_joules model ~percent)
      else None in
    let response =
      Option.bind years (fun years ->
        Option.bind percent (fun percent -> Tides.response_for_target ~goal model ~response_seconds ~percent ~years)) in
    let response = Option.bind response (fun seconds -> Option.map (fun _ -> seconds) (forecast_at seconds)) in
    let energy_note () =
      match limit, energy with
      | Some limit, Some joules when joules >= limit -> "Enter a heat target below the heat limit."
      | Some _, Some _ -> "This target is outside the forecast’s numeric range."
      | Some _, None ->
        if energy_entered then "Enter a finite heat target greater than zero." else ""
      | _ -> "This forecast has no positive finite heat limit." in
    let note =
      match percent, years, response with
      | _ when Tides.is_synchronous model -> "The body starts synchronous."
      | None, _, _ when energy_goal -> energy_note ()
      | None, _, _ when share_goal -> "Enter a heat share greater than 0 and less than 100."
      | None, _, _ -> "Choose a spin reduction percentage first."
      | _, None, _ when entered -> "Enter a finite target time greater than zero."
      | _, Some _, None -> "The required response is outside the forecast’s numeric range."
      | _ -> "" in
    attribute field "aria-invalid" (string_of_bool (entered && Option.is_none years));
    attribute heat_field "aria-invalid" (string_of_bool (share_goal && Option.is_none percent));
    attribute energy_field "aria-invalid" (string_of_bool (energy_goal && energy_entered && Option.is_none percent));
    set "tidal-lock-plan-time-label" (if heat_goal then "Reach the heat target by (yr)" else "Reach the selected spin target by (yr)");
    hide "tidal-lock-plan-heat-field" (not share_goal);
    hide "tidal-lock-plan-energy-field" (not energy_goal);
    let limit_note = match limit with
      | Some limit when not (Tides.is_synchronous model) ->
        "Heat limit " ^ quantity "J" limit ^ ". Scientific notation is accepted."
      | _ -> "" in
    set "tidal-lock-plan-heat-limit" limit_note;
    hide "tidal-lock-plan-heat-limit" (limit_note = "");
    set "tidal-lock-plan-note" note;
    hide "tidal-lock-plan-note" (note = "");
    hide "tidal-lock-plan-result" (Option.is_none response);
    disable "tidal-lock-plan-use" (Option.is_none response);
    show "tidal-lock-plan-response" (quantity "s") response;
    hide "tidal-lock-plan-heat-result" (not heat_goal);
    show "tidal-lock-plan-heat" (quantity "J") heat;
    hide "tidal-lock-plan-share-result" (not energy_goal);
    show "tidal-lock-plan-share" (Printf.sprintf "%.6g%%") percent;
    Option.map (fun planned_seconds ->
      { planned_seconds; planned_heat_percent = if heat_goal then percent else None }) response)

let span_note subject jump =
  match jump with
  | Some jump -> Printf.sprintf "%s falls beyond the selected forecast span. The jump extends it to %d relaxation times."
      subject jump.span
  | None -> subject ^ " falls beyond the available forecast spans."

let render_locking_power ~span ~primary ~comparison ~step =
  let start model = Option.map (fun heat -> heat.Tides.power_watts) (Tides.heating_after model ~years:0.) in
  let show_chart = function
    | Some primary, Some comparison -> max primary comparison > 0.
    | _ -> false in
  let powers = start primary, start comparison in
  hide "tidal-lock-power-figure" (not (show_chart powers));
  let note =
    match powers with
    | Some first, Some second when max first second > 0. ->
      let peak_watts = max first second in
      let horizon = forecast_end_years ~span primary in
      let crossing =
        if min first second > 0. then Tides.heating_power_crossing_years primary comparison else None in
      let crossing_fraction =
        match crossing with Some years when years <= horizon -> Some (years /. horizon) | _ -> None in
      hide "tidal-lock-power-crossing" (Option.is_none crossing_fraction);
      Tidal_forecast_plot.draw Tidal_forecast_plot.heating_power ~span ~step ~end_label:(period_label horizon)
        (Heating_power
           { relaxation_ratio = primary.relaxation_years /. comparison.relaxation_years
           ; primary_fraction = first /. peak_watts; comparison_fraction = second /. peak_watts
           ; peak_watts; crossing_fraction });
      (match crossing with
       | Some years ->
         "Equal heating power at " ^ period_label years ^
         (if Option.is_some crossing_fraction then "" else " (beyond the preview)")
       | None when primary.relaxation_years = comparison.relaxation_years ->
         "Both responses predict the same heating power at every forecast time."
       | None -> "")
    | Some _, Some _ -> "Both responses predict zero heating power."
    | _ -> "Heating power is unavailable for this comparison." in
  set "tidal-lock-power-note" note;
  hide "tidal-lock-power-note" (note = "")

let interval_curve_available primary interval =
  Tides.heat_interval_duration interval > 0. && Option.is_some (Tides.heat_limit_joules primary)

let render_interval_difference ~span ~primary ~comparison interval equal_interval =
  let horizon = forecast_end_years ~span primary in
  let fraction (interval : Tides.heat_interval) =
    if interval.start_years <= horizon then Some (interval.start_years /. horizon) else None in
  match interval with
  | Some interval when details_open "tidal-lock-heat-interval" && interval_curve_available primary interval ->
    let start_fraction = fraction interval in
    let balance_fraction = Option.bind equal_interval fraction in
    let curve = Tidal_forecast_plot.interval_curve ~span primary comparison interval in
    hide "tidal-lock-heat-interval-figure" false;
    hide "tidal-lock-heat-interval-curve-export" false;
    hide "tidal-lock-heat-interval-start-key" (Option.is_none start_fraction);
    hide "tidal-lock-heat-interval-balance-key" (Option.is_none balance_fraction);
    Tidal_forecast_plot.draw Tidal_forecast_plot.interval_difference ~span ~step:0 ~end_label:(period_label horizon)
      (Interval_difference { curve; start_fraction; balance_fraction });
    Some curve
  | _ ->
    hide "tidal-lock-heat-interval-figure" true;
    hide "tidal-lock-heat-interval-curve-export" true;
    None

let interval_time_label years = if years = 0. then "0 yr" else period_label years

let render_interval_jumps ~id ~span ~interval (start_jump, end_jump) =
  let endpoint name label jump =
    let button = id ^ "-jump-" ^ name in
    disable button (Option.is_none jump);
    set_jump_label button ~span ~label jump in
  endpoint "start" "Jump to start" start_jump;
  endpoint "end" "Jump to end" end_jump;
  let note =
    match interval, start_jump, end_jump with
    | Some _, None, _ -> "Both endpoints are beyond the available forecast spans."
    | Some _, Some _, None -> "The end is beyond the available forecast spans."
    | _ -> "" in
  set (id ^ "-jump-note") note;
  hide (id ^ "-jump-note") (note = "")

let show_interval_peak id peak =
  hide id (Option.is_none peak);
  show (id ^ "-heat") (quantity "J") (Option.map (fun (_, gap) -> abs_float gap) peak);
  show (id ^ "-time") interval_time_label
    (Option.map (fun ((window : Tides.heat_interval), _) -> window.start_years) peak)

let render_best_interval_timeline ~span ~horizon ~years ~heat_interval ~jumps (peaks : Tides.heat_interval_model_peaks) =
  let timeline = "tidal-lock-heat-duration-model-timeline" in
  let primary = Option.map fst peaks.primary_maximum and second = Option.map fst peaks.comparison_maximum in
  let measured = if heat_interval = primary || heat_interval = second then None else heat_interval in
  let latest = Option.fold ~none:horizon ~some:(fun (window : Tides.heat_interval) -> window.end_years) in
  let finish = List.fold_left (fun finish window -> max finish (latest window)) horizon [ primary; second; measured ] in
  let percent value = 100. *. (value /. finish) in
  let marker name time =
    attribute (get (timeline ^ "-" ^ name)) "style" (Printf.sprintf "--position: %.12g%%" (percent time)) in
  let place id (window : Tides.heat_interval) =
    attribute (get (id ^ "-range")) "style" (Printf.sprintf "--start: %.12g%%; --width: %.12g%%"
      (percent window.start_years) (percent (Tides.heat_interval_duration window))) in
  let lane name response interval =
    let id = timeline ^ "-" ^ name in
    hide id (Option.is_none interval);
    hide (id ^ "-key") (Option.is_none interval);
    Option.iter (fun (window : Tides.heat_interval) ->
      let button = get id in
      attribute button "aria-label" (Printf.sprintf "Use the %s interval from %s to %s"
        response (interval_time_label window.start_years) (interval_time_label window.end_years));
      attribute button "aria-current" (string_of_bool (heat_interval = Some window));
      place id window) interval in
  lane "primary" "primary response’s" primary;
  lane "second" "second response’s" second;
  let measured_id = timeline ^ "-measured" in
  hide measured_id (Option.is_none measured);
  hide (measured_id ^ "-key") (Option.is_none measured);
  Option.iter (fun (window : Tides.heat_interval) ->
    attribute (get measured_id) "aria-label" (Printf.sprintf "Measured interval from %s to %s"
      (interval_time_label window.start_years) (interval_time_label window.end_years));
    place measured_id window) measured;
  set (timeline ^ "-end") (interval_time_label finish);
  marker "cursor" years;
  set (timeline ^ "-cursor-key") ("Cursor at " ^ interval_time_label years);
  hide (timeline ^ "-horizon") (finish = horizon);
  hide (timeline ^ "-horizon-key") (finish = horizon);
  marker "horizon" horizon;
  set (timeline ^ "-horizon-key") ("Preview ends at " ^ interval_time_label horizon);
  hide (timeline ^ "-jumps") (Option.is_none heat_interval);
  render_interval_jumps ~id:timeline ~span ~interval:heat_interval jumps

let render_heat_duration ~span ~primary ~comparison ~years ~heat_interval ~jumps =
  let panel = "tidal-lock-heat-duration" in
  let visible = details_open "tidal-lock-heat-interval" in
  hide panel (not visible);
  if not (visible && details_open panel) then None
  else
    let curve = Tidal_forecast_plot.duration_curve ~span primary comparison in
    hide (panel ^ "-unavailable") (Option.is_some curve);
    hide (panel ^ "-content") (Option.is_none curve);
    Option.map (fun (curve : Tidal_forecast_plot.duration_curve) ->
      let slider = input (panel ^ "-step") in
      let step = int_of_float (Js.float_of_number slider##.valueAsNumber) in
      let selected = curve.samples.(step) in
      let length = interval_time_label selected.duration_years in
      set (panel ^ "-length") length;
      attribute slider "aria-valuetext" length;
      let best_lengths = curve.best_lengths in
      hide (panel ^ "-best") (Option.is_none best_lengths.primary_duration_peak
        && Option.is_none best_lengths.comparison_duration_peak);
      let show_best id peak =
        hide id (Option.is_none peak);
        show (id ^ "-length") interval_time_label
          (Option.map (fun point -> curve.samples.(point.Tides.duration_step).duration_years) peak);
        show (id ^ "-heat") (quantity "J") (Option.map (fun point -> point.Tides.lead_joules) peak) in
      show_best (panel ^ "-best-primary") best_lengths.primary_duration_peak;
      show_best (panel ^ "-best-second") best_lengths.comparison_duration_peak;
      let model_best = curve.model_best_lengths in
      hide (panel ^ "-model-best") (Option.is_none model_best.primary_maximum
        && Option.is_none model_best.comparison_maximum);
      let show_model_best id peak =
        show_interval_peak id peak;
        let interval = Option.map fst peak in
        show (id ^ "-length") interval_time_label
          (Option.map Tides.heat_interval_duration interval);
        show (id ^ "-end") interval_time_label
          (Option.map (fun (interval : Tides.heat_interval) -> interval.end_years) interval);
        let heat = Option.map (Tides.compare_interval_heat primary comparison) interval in
        show (id ^ "-primary-heat") (quantity "J") (Option.bind heat (fun heat -> heat.Tides.primary_joules));
        show (id ^ "-comparison-heat") (quantity "J") (Option.bind heat (fun heat -> heat.Tides.comparison_joules)) in
      show_model_best (panel ^ "-model-best-primary") model_best.primary_maximum;
      show_model_best (panel ^ "-model-best-second") model_best.comparison_maximum;
      let peaks = selected.model_peaks in
      show_interval_peak (panel ^ "-primary") peaks.primary_maximum;
      show_interval_peak (panel ^ "-second") peaks.comparison_maximum;
      hide (panel ^ "-tie") (Option.is_some peaks.primary_maximum || Option.is_some peaks.comparison_maximum);
      let horizon = curve.samples.(Tides.heat_duration_steps).duration_years in
      if details_open (panel ^ "-model-best") then render_best_interval_timeline ~span ~horizon ~years ~heat_interval ~jumps model_best;
      let end_label = interval_time_label horizon in
      Tidal_forecast_plot.draw Tidal_forecast_plot.duration_leads ~span ~step ~end_label (Duration_leads curve);
      { curve; selected }) curve

let render_heat_interval ~span ~primary ~comparison ~years =
  let start = input "tidal-lock-heat-interval-start" and finish = input "tidal-lock-heat-interval-end" in
  let start_years = Js.float_of_number start##.valueAsNumber in
  let end_years = Js.float_of_number finish##.valueAsNumber in
  let valid years = Float.is_finite years && years >= 0. in
  let start_invalid = number_entered start && not (valid start_years) in
  let end_invalid = number_entered finish && not (valid end_years) in
  let reversed = valid start_years && valid end_years && end_years < start_years in
  let interval = Tides.heat_interval ~start_years ~end_years in
  let note =
    if start_invalid || end_invalid then "Enter finite elapsed times of zero or more years."
    else if reversed then "The end must be at or after the start."
    else "" in
  attribute start "aria-invalid" (string_of_bool start_invalid);
  attribute finish "aria-invalid" (string_of_bool (end_invalid || reversed));
  set "tidal-lock-heat-interval-note" note;
  set "tidal-lock-heat-interval-cursor" (if years = 0. then "0 yr" else period_label years);
  hide "tidal-lock-heat-interval-note" (note = "");
  hide "tidal-lock-heat-interval-results" (Option.is_none interval);
  let moved = Option.bind interval (fun interval -> Tides.move_heat_interval interval ~start_years:years) in
  disable "tidal-lock-heat-interval-move" (Option.is_none moved);
  show "tidal-lock-heat-interval-duration" (fun years -> if years = 0. then "0 yr" else period_label years)
    (Option.map Tides.heat_interval_duration interval);
  hide "tidal-lock-heat-interval-move-note" (Option.is_none interval || Option.is_some moved);
  let equal_interval = Option.bind interval (Tides.equal_heat_interval primary comparison) in
  let curve = render_interval_difference ~span ~primary ~comparison interval equal_interval in
  let interval_peaks = Option.map (fun curve -> curve.Tidal_forecast_plot.peaks) curve in
  let interval_model_peaks = Option.map (fun curve -> curve.Tidal_forecast_plot.model_peaks) curve in
  let measurement (point : Tides.heat_interval_peak) = point.interval, point.gap_joules in
  let primary_peak = Option.map measurement (Option.bind interval_peaks (fun peaks -> peaks.Tides.primary_peak)) in
  let comparison_peak = Option.map measurement (Option.bind interval_peaks (fun peaks -> peaks.Tides.comparison_peak)) in
  let primary_maximum = Option.bind interval_model_peaks (fun peaks -> peaks.Tides.primary_maximum) in
  let comparison_maximum = Option.bind interval_model_peaks (fun peaks -> peaks.Tides.comparison_maximum) in
  hide "tidal-lock-heat-interval-peaks" (Option.is_none primary_peak && Option.is_none comparison_peak);
  hide "tidal-lock-heat-interval-model-peaks" (Option.is_none primary_maximum && Option.is_none comparison_maximum);
  show_interval_peak "tidal-lock-heat-interval-primary-peak" primary_peak;
  show_interval_peak "tidal-lock-heat-interval-second-peak" comparison_peak;
  show_interval_peak "tidal-lock-heat-interval-model-primary" primary_maximum;
  show_interval_peak "tidal-lock-heat-interval-model-second" comparison_maximum;
  hide "tidal-lock-heat-interval-equal" (Option.is_none equal_interval);
  disable "tidal-lock-heat-interval-balance" (Option.is_none equal_interval);
  show "tidal-lock-heat-interval-balance-time" (fun years -> if years = 0. then "0 yr" else period_label years)
    (Option.map (fun (interval : Tides.heat_interval) -> interval.start_years) equal_interval);
  let endpoint_jump years = Option.bind interval (fun _ -> nearest_jump ~span primary ~years) in
  let start_jump = endpoint_jump start_years and end_jump = endpoint_jump end_years in
  render_interval_jumps ~id:"tidal-lock-heat-interval" ~span ~interval (start_jump, end_jump);
  let result = Option.map (Tides.compare_interval_heat primary comparison) interval in
  show "tidal-lock-heat-interval-primary" (quantity "J") (Option.bind result (fun result -> result.Tides.primary_joules));
  show "tidal-lock-heat-interval-second" (quantity "J") (Option.bind result (fun result -> result.Tides.comparison_joules));
  let lead =
    match result with
    | Some { Tides.primary_joules = Some first; comparison_joules = Some second
           ; comparison_minus_primary_joules = Some gap } ->
      if gap = 0. then "Both responses generate the same heat."
      else if abs_float gap /. max first second <= 4. *. epsilon_float then
        "Both responses generate the same heat to numerical precision."
      else Printf.sprintf "%s response generates %s more."
        (if gap > 0. then "Second" else "Primary") (quantity "J" (abs_float gap))
    | _ -> "" in
  set "tidal-lock-heat-interval-lead" lead;
  hide "tidal-lock-heat-interval-lead" (lead = "");
  interval, start_jump, end_jump, interval_peaks, interval_model_peaks

let render_locking_heat ~span ~primary ~(comparison : Tides.synchronization) ~step ~heat_interval =
  let limit = Tides.heat_limit_joules primary in
  let available = Option.fold ~none:false ~some:(fun value -> value > 0.) limit in
  let can_set_target = available && not (Tides.is_synchronous primary) in
  let horizon = forecast_end_years ~span primary in
  let interval_fraction = Option.bind heat_interval (fun (interval : Tides.heat_interval) ->
    let finish = min interval.end_years horizon in
    if interval.start_years < finish then Some (interval.start_years /. horizon, finish /. horizon) else None) in
  let field = input "tidal-lock-heat-target" in
  let percent = Js.float_of_number field##.valueAsNumber in
  let valid = Tides.valid_target_percent percent in
  let invalid = number_entered field && not valid in
  let heat_target_percent = if valid then Some percent else None in
  let calculate model =
    Option.bind heat_target_percent (fun percent ->
      Tides.forecast_target ~goal:Tides.Heat_fraction ~span ~preview_clock:primary model ~percent) in
  let primary_target = calculate primary and second_target = calculate comparison in
  let target_plot = if can_set_target then Option.map (fun percent ->
    plot_target ~horizon ~fraction:(percent /. 100.) primary_target second_target) heat_target_percent else None in
  let target_jump model target =
    plan_target_jump ~goal:Tides.Heat_fraction ~span ~clock:primary ~model ~percent:heat_target_percent target in
  let primary_jump = target_jump primary primary_target in
  let second_jump = target_jump comparison second_target in
  let time_label = function
    | Some target -> period_label target.Tides.elapsed_years ^
      (if Option.is_none target.preview_step then " (beyond preview)" else "")
    | None -> "Outside numeric range" in
  attribute field "aria-invalid" (string_of_bool invalid);
  hide "tidal-lock-heat-target-field" (not can_set_target);
  hide "tidal-lock-heat-target-note" (not invalid || not can_set_target);
  hide "tidal-lock-heat-target-results" (Option.is_none target_plot);
  hide "tidal-lock-heat-target-key" (Option.is_none target_plot);
  show "tidal-lock-heat-target-joules" (quantity "J")
    (Option.bind heat_target_percent (fun percent -> Tides.heat_target_joules primary ~percent));
  set "tidal-lock-heat-primary-time" (time_label primary_target);
  set "tidal-lock-heat-second-time" (time_label second_target);
  hide "tidal-lock-heat-primary-jump" (Option.is_none primary_jump);
  hide "tidal-lock-heat-second-jump" (Option.is_none second_jump);
  set_jump_label "tidal-lock-heat-primary-jump" ~span ~label:"Jump to primary heat target" primary_jump;
  set_jump_label "tidal-lock-heat-second-jump" ~span ~label:"Jump to second heat target" second_jump;
  let peak = Tides.peak_heat_difference primary comparison in
  let peak_fraction =
    match peak with
    | Some peak when peak.peak_years <= horizon -> Some (peak.peak_years /. horizon)
    | _ -> None in
  let peak_jump = Option.bind peak (fun peak ->
    nearest_jump ~span primary ~years:peak.peak_years) in
  hide "tidal-lock-heat-figure" (not available);
  hide "tidal-lock-heat-interval-key" (Option.is_none interval_fraction);
  hide "tidal-lock-heat-gap-key" (Option.is_none peak_fraction);
  hide "tidal-lock-heat-jump" (Option.is_none peak_jump);
  set_jump_label "tidal-lock-heat-jump" ~span ~label:"Jump to peak difference" peak_jump;
  let note =
    match limit with
    | Some limit_joules when limit_joules > 0. ->
      Tidal_forecast_plot.draw Tidal_forecast_plot.accumulated_heat ~span ~step ~end_label:(period_label horizon)
        (Accumulated_heat
           { relaxation_ratio = primary.relaxation_years /. comparison.relaxation_years
           ; limit_joules; peak_fraction; target = target_plot; interval_fraction });
      "Shared heat limit " ^ quantity "J" limit_joules
    | Some _ -> "Both responses generate zero heat."
    | None -> "The heat limit is outside the forecast’s numeric range." in
  let gap =
    match peak, limit with
    | Some peak, _ ->
      let delta = peak.comparison_minus_primary_joules in
      let span_hint =
        match peak_fraction, peak_jump with
        | None, Some jump -> Printf.sprintf " The jump extends the preview to %d relaxation times." jump.span
        | _ -> "" in
      Printf.sprintf "Peak heat difference at %s%s. %s response leads by %s.%s"
        (period_label peak.peak_years)
        (if Option.is_some peak_fraction then "" else " (beyond the preview)")
        (if delta > 0. then "Second" else "Primary") (quantity "J" (abs_float delta)) span_hint
    | None, Some limit_joules when limit_joules > 0. && primary.relaxation_years = comparison.relaxation_years ->
      "Both responses generate the same amount of heat."
    | _ -> "" in
  set "tidal-lock-heat-note" note;
  set "tidal-lock-heat-gap" gap;
  hide "tidal-lock-heat-gap" (gap = "");
  heat_target_percent, primary_jump, second_jump, peak_jump

let render_locking_comparison ~span ~forecast_at ~primary ~primary_target ~years ~percent ~step =
  if not (details_open "tidal-lock-comparison") then None
  else (
    let field = input "tidal-lock-comparison-response" in
    let response = positive_response field in
    let alternate = Option.bind response forecast_at in
    let note =
      match response, alternate with
      | None, _ -> "Enter a finite comparison response greater than zero."
      | Some _, None -> "This response is outside the forecast’s numeric range."
      | Some _, Some _ -> "" in
    attribute field "aria-invalid" (string_of_bool (Option.is_none alternate));
    set "tidal-lock-comparison-note" note;
    hide "tidal-lock-comparison-note" (note = "");
    hide "tidal-lock-comparison-table" (Option.is_none alternate);
    hide "tidal-lock-comparison-export" (Option.is_none alternate);
    hide "tidal-lock-power" (Option.is_none alternate);
    hide "tidal-lock-heat" (Option.is_none alternate);
    let synchronized = Tides.is_synchronous primary in
    hide "tidal-lock-comparison-figure" (synchronized || Option.is_none alternate);
    let second_target = Option.bind alternate (fun model ->
      Option.bind percent (fun percent -> Tides.spin_reduction_target ~span ~preview_clock:primary model ~percent)) in
    let second_step = Option.bind second_target (fun target -> target.Tides.preview_step) in
    let target_jump = Option.bind alternate (fun model ->
      plan_target_jump ~span ~clock:primary ~model ~percent second_target) in
    let target_note =
      match alternate, percent, second_target with
      | Some _, Some _, Some _ when Option.is_none second_step -> span_note "The second target" target_jump
      | Some _, Some _, None when not synchronized -> "The second target time exceeds the forecast’s numeric range."
      | _ -> "" in
    hide "tidal-lock-second-jump" (Option.is_none target_jump);
    set_jump_label "tidal-lock-second-jump" ~span ~label:"Jump to second target" target_jump;
    set "tidal-lock-second-target-note" target_note;
    hide "tidal-lock-second-target-note" (target_note = "");
    Option.bind alternate (fun (alternate : Tides.synchronization) ->
      let render_column column (model : Tides.synchronization) target =
        let id key = "tidal-compare-" ^ column ^ "-" ^ key in
        let remaining = Tides.spin_remaining_percent model ~relaxation_times:(years /. model.relaxation_years) in
        let heating = Tides.heating_after model ~years in
        set (id "target") (target_time_label ~synchronized ~percent target);
        set (id "remaining") (numeric remaining ^ "%");
        show (id "power") format_quantity (Option.map (fun result -> result.Tides.power_watts) heating);
        show (id "heat") format_quantity (Option.map (fun result -> result.Tides.heat_joules) heating);
        show (id "heat-left") format_quantity (Tides.heat_remaining_after model ~years)
      in
      set "tidal-lock-comparison-elapsed" (if years = 0. then "the start" else period_label years);
      render_column "primary" primary primary_target;
      render_column "alternate" alternate second_target;
      render_locking_power ~span ~primary ~comparison:alternate ~step;
      let heat_interval, interval_start_jump, interval_end_jump, interval_peaks, interval_model_peaks =
        render_heat_interval ~span ~primary ~comparison:alternate ~years in
      let duration_reading = render_heat_duration ~span ~primary ~comparison:alternate ~years ~heat_interval
        ~jumps:(interval_start_jump, interval_end_jump) in
      let heat_target_percent, primary_heat_jump, second_heat_jump, peak_jump =
        render_locking_heat ~span ~primary ~comparison:alternate ~step ~heat_interval in
      if not synchronized then (
        let horizon = forecast_end_years ~span primary in
        let target =
          Option.map (fun value ->
            plot_target ~horizon ~fraction:((100. -. value) /. 100.) primary_target second_target) percent in
        hide "tidal-lock-comparison-target" (Option.is_none target);
        let relaxation_ratio = primary.relaxation_years /. alternate.relaxation_years in
        Tidal_forecast_plot.draw Tidal_forecast_plot.comparison ~span ~step ~end_label:(forecast_end_label ~span primary)
          (Comparison { relaxation_ratio; target }));
      Option.map (fun seconds -> { seconds; model = alternate; peak_jump; target_jump
        ; heat_target_percent; heat_interval; interval_peaks; interval_model_peaks; duration_reading
        ; interval_start_jump; interval_end_jump
        ; primary_heat_jump; second_heat_jump }) response))

let render_locking ~span pair estimate =
  let available = Option.is_some (massive_pair pair) in
  hide "tidal-locking" (not available);
  if not available || not (details_open "tidal-locking") then None
  else (
    let response = positive_response (input "tidal-lock-response") in
    let forecast_at response_seconds = Option.bind estimate (fun (reference, body, orbit) ->
      Tides.synchronization ~reference body orbit ~response_seconds) in
    let forecast = Option.bind response forecast_at in
    let span_overflow = Option.fold ~none:false
      ~some:(fun model -> not (Float.is_finite (forecast_end_years ~span model))) forecast in
    let forecast = if span_overflow then None else forecast in
    attribute (input "tidal-lock-response") "aria-invalid" (string_of_bool (Option.is_none response));
    hide "tidal-lock-results" (Option.is_none forecast);
    hide "tidal-lock-unavailable" (Option.is_some forecast);
    match estimate, response, forecast with
    | Some (reference, body, _), Some response_seconds, Some forecast ->
      let spin_label spin =
        if spin = 0. then "No spin"
        else numeric (Physics.spin_hours spin) ^ " hr · " ^ (if spin < 0. then "CW" else "CCW") in
      let slider = input "tidal-lock-time" in
      let step = Option.value (int_of_string_opt (Js.to_string slider##.value)) ~default:0 in
      let e_folds = Tides.relaxation_times_at_step ~span step in
      let years = e_folds *. forecast.relaxation_years in
      let elapsed = if years = 0. then "Start" else period_label years in
      let synchronized = Tides.is_synchronous forecast in
      let target_input = input "tidal-lock-reduction" in
      let value = Js.float_of_number target_input##.valueAsNumber in
      let percent = if Tides.valid_target_percent value then Some value else None in
      let target = Option.bind percent (fun percent -> Tides.spin_reduction_target ~span forecast ~percent) in
      let target_step = Option.bind target (fun target -> target.Tides.preview_step) in
      let target_jump = plan_target_jump ~span ~clock:forecast ~model:forecast ~percent target in
      let target_time = target_time_label ~synchronized ~percent target in
      let target_message =
        match percent, target with
        | None, _ -> "Enter a percentage greater than 0 and less than 100."
        | Some _, None when not synchronized -> "The target time exceeds the forecast’s numeric range."
        | Some _, Some _ when Option.is_none target_step -> span_note "This target" target_jump
        | _ -> ""
      in
      attribute target_input "aria-invalid" (string_of_bool (Option.is_none percent));
      set "tidal-lock-target-time" target_time;
      set "tidal-lock-target-note" target_message;
      hide "tidal-lock-target-note" (target_message = "");
      disable "tidal-lock-jump" (Option.is_none target_jump);
      set_jump_label "tidal-lock-jump" ~span ~label:"Jump to target" target_jump;
      let remaining = Tides.spin_remaining_percent forecast ~relaxation_times:e_folds in
      set "tidal-lock-start" (spin_label forecast.initial_spin);
      set "tidal-lock-target" (spin_label forecast.synchronous_spin);
      show "tidal-lock-prediction" spin_label (Tides.spin_after forecast ~years);
      set "tidal-lock-elapsed" elapsed;
      attribute slider "aria-valuetext" elapsed;
      ignore (render_time_seek ~span forecast);
      attribute (get "tidal-lock-remaining") "value" (Printf.sprintf "%.8g" remaining);
      set "tidal-lock-remaining-label" (numeric remaining ^ "%");
      let planned_response = render_response_plan ~forecast_at ~model:forecast ~response_seconds ~percent in
      let comparison =
        render_locking_comparison ~span ~forecast_at ~primary:forecast ~primary_target:target ~years ~percent ~step in
      if details_open "tidal-lock-heating" then (
        let heating = Tides.heating_after forecast ~years in
        show "tidal-heat-torque" (quantity "N·m") (Option.map (fun result -> result.Tides.torque_nm) heating);
        show "tidal-heat-power" (quantity "W") (Option.map (fun result -> result.Tides.power_watts) heating);
        show "tidal-heat-total" (quantity "J") (Option.map (fun result -> result.Tides.heat_joules) heating);
        show "tidal-heat-left" (quantity "J") (Tides.heat_remaining_after forecast ~years));
      if details_open "tidal-forecast-curves" then (
        hide "tidal-forecast-figure" synchronized;
        hide "tidal-forecast-synchronous" (not synchronized);
        hide "tidal-forecast-target-key" (Option.is_none target_step);
        if not synchronized then (
          let marker = Option.bind target (fun target ->
            Option.map (fun _ -> target.Tides.relaxation_times) target.Tides.preview_step) in
          Tidal_forecast_plot.draw Tidal_forecast_plot.primary ~span ~step ~end_label:(forecast_end_label ~span forecast)
            (Forecast marker)));
      Some { body_id = body.Physics.id; reference_id = reference.Physics.id
           ; response_seconds; forecast; elapsed_years = years; preview_span = span
           ; reduction_percent = percent; planned_response; target_jump; comparison }
    | _ ->
      set "tidal-lock-unavailable"
        (if Option.is_none response then "Enter a finite tidal response greater than zero."
         else if span_overflow then "This span exceeds the forecast’s numeric range. Choose a shorter span."
         else "The forecast requires a usable response and a bound, non-overlapping orbit with eccentricity at most 0.05.");
      None)

let render_elements reference (orbit : Orbit_estimate.t) ~proposed =
  set "orbit-conic" (path_label orbit.path);
  set "orbit-sense" (Option.fold ~none:"" ~some:direction_label orbit.direction);
  show "estimated-eccentricity" numeric orbit.eccentricity;
  show "estimated-orbit-period" period_label orbit.period;
  show "estimated-periapsis" length orbit.periapsis;
  show "estimated-apoapsis" length orbit.apoapsis;
  set "estimated-orbit-energy" (numeric orbit.specific_energy ^ " AU²/yr²");
  let proposed_path = Option.fold ~none:false ~some:drawable proposed in
  let chart = drawable orbit || proposed_path in
  hide "orbit-estimate-figure" (not chart);
  hide "maneuver-current-key" (Option.is_none proposed || not (drawable orbit));
  hide "maneuver-path-key" (not proposed_path);
  if chart then (
    set "orbit-estimate-primary" reference;
    Orbit_inspector_plot.draw orbit ~proposed)

type draft = { reference : int; direction : Maneuver.direction; delta_km_s : float }

let direction () =
  match get_select "maneuver-direction" with
  | "against" -> Maneuver.Against_velocity
  | "outward" -> Maneuver.Radial_out
  | "inward" -> Maneuver.Radial_in
  | _ -> Maneuver.Along_velocity

let forecast ~reference (body : Physics.body) draft =
  match Maneuver.change ~reference body ~direction:draft.direction ~delta_km_s:draft.delta_km_s with
  | Error message -> Error message
  | Ok velocity ->
    match Orbit_estimate.estimate ~reference { body with velocity } with
    | Some orbit -> Ok (velocity, orbit)
    | None -> Error "The proposed orbit could not be estimated."

let render_forecast ~(reference : Physics.body) (body : Physics.body) velocity (orbit : Orbit_estimate.t) =
  let speed velocity = Maneuver.speed_km_s (Physics.subtract velocity reference.velocity) in
  let sense = Option.fold ~none:"" ~some:(fun sense -> " · " ^ direction_label sense) orbit.direction in
  set "maneuver-conic" (path_label orbit.path ^ sense);
  set "maneuver-speed" (Printf.sprintf "%.4g → %.4g km/s" (speed body.velocity) (speed velocity));
  show "maneuver-periapsis" length orbit.periapsis;
  show "maneuver-apoapsis" length orbit.apoapsis;
  show "maneuver-period" period_label orbit.period

let bind ~model ~view_changed dispatch =
  let preferred = ref None in
  let menu_state = ref None in
  let panel = get "orbit-inspector" in
  let planner = get "maneuver-planner" in
  let amount = input "maneuver-delta" in
  let pending = ref None in
  let locking = ref None in
  let preview_span = ref Tides.default_preview_span in
  let staged_locking = ref None in
  let context = ref None in
  let set_locking_controls ~response_seconds ~step ~span ~reduction_percent ~comparison_seconds ~heat_target_percent
      ~heat_interval ~heating_open ~curves_open =
    preview_span := span;
    set_select "tidal-lock-span" (string_of_int span);
    set_input "tidal-lock-response" (Printf.sprintf "%.17g" response_seconds);
    set_input "tidal-lock-time" (string_of_int step);
    set_input "tidal-lock-seek-years" "";
    set_input "tidal-lock-plan-years" "";
    set_input "tidal-lock-plan-heat-joules" "";
    set_select "tidal-lock-plan-goal" "spin";
    (input "tidal-lock-plan-heat-percent")##.valueAsNumber := Js.number_of_float Tides.default_reduction_percent;
    (input "tidal-lock-reduction")##.valueAsNumber := Js.number_of_float reduction_percent;
    (input "tidal-lock-comparison-response")##.valueAsNumber :=
      Js.number_of_float (Option.value comparison_seconds ~default:2.);
    set_input "tidal-lock-heat-target" (Option.fold ~none:"" ~some:(Printf.sprintf "%.17g") heat_target_percent);
    let start, finish = match heat_interval with
      | Some (interval : Tides.heat_interval) ->
        Printf.sprintf "%.17g" interval.start_years, Printf.sprintf "%.17g" interval.end_years
      | None -> "0", "" in
    set_input "tidal-lock-heat-interval-start" start;
    set_input "tidal-lock-heat-interval-end" finish;
    flag "tidal-lock-heat-interval" "open" (Option.is_some heat_interval);
    flag "tidal-lock-comparison" "open" (Option.is_some comparison_seconds);
    flag "tidal-lock-response-plan" "open" false;
    flag "tidal-lock-heating" "open" heating_open;
    flag "tidal-forecast-curves" "open" curves_open
  in
  let restore (setup : Shared_setup.t) =
    staged_locking := Option.map (fun view -> setup.selected, setup.frame, view) setup.tidal_locking;
    flag "tidal-locking" "open" false;
    set_locking_controls ~response_seconds:1. ~step:0 ~span:Tides.default_preview_span
      ~reduction_percent:Tides.default_reduction_percent
      ~comparison_seconds:None ~heat_target_percent:None ~heat_interval:None ~heating_open:false ~curves_open:false
  in
  let apply_staged_locking (state : Session.t) =
    match !staged_locking, state.mode with
    | Some _, Replay replay when Option.is_some replay.requested -> ()
    | Some (selected, frame, (view : Shared_setup.tidal_locking)), mode ->
      staged_locking := None;
      let current_frame = match mode with Setup -> None | Replay replay -> Some replay.index in
      let reference_available =
        Array.exists (fun (body : Physics.body) -> body.id = view.reference_id && not (Physics.is_tracer body))
          (Session.current state).bodies
      in
      if selected = state.selected && frame = current_frame && reference_available then (
        preferred := Some view.reference_id;
        set_locking_controls ~response_seconds:view.response_seconds ~step:view.forecast_step ~span:view.preview_span
          ~reduction_percent:view.reduction_percent ~comparison_seconds:view.comparison_seconds
          ~heat_target_percent:view.heat_target_percent ~heat_interval:view.heat_interval
          ~heating_open:view.heating_open ~curves_open:view.curves_open;
        flag "orbit-inspector" "open" true;
        flag "tidal-locking" "open" true)
    | None, _ -> ()
  in
  let status message =
    set "maneuver-status" message;
    hide "maneuver-status" (message = "")
  in
  let render_planner (state : Session.t) ~(reference : Physics.body) (body : Physics.body) =
    let timing =
      match state.mode with
      | Setup -> None
      | Replay replay -> Some (replay.index, time state replay.sample.time)
    in
    let next = state.system, body.id, reference.id, timing in
    (match !context with
     | Some (system, selected, primary, previous)
       when system == state.system && selected = body.id && primary = reference.id && previous = timing -> ()
     | _ -> context := Some next; status "");
    let undoable =
      state.mode = Setup && Option.fold ~none:false ~some:(fun (id, _) -> id = body.id) state.undo_velocity
    in
    hide "maneuver-undo" (not undoable);
    let help, action =
      match timing with
      | None -> "Change this body’s velocity at the start of the run.", "Apply change"
      | Some (frame, label) ->
        Printf.sprintf "Schedule the change at %s, frame %d." label frame, "Schedule maneuver"
    in
    set "maneuver-help" (help ^ " Direction is relative to the body chosen above.");
    set "maneuver-apply" action;
    let value = Js.to_string amount##.value in
    let preview =
      match float_of_string_opt value with
      | Some delta_km_s ->
        let draft = { reference = reference.id; direction = direction (); delta_km_s } in
        Result.map (fun (velocity, orbit) -> Some (draft, velocity, orbit)) (forecast ~reference body draft)
      | None when value = "" && not (Js.to_bool amount##.validity##.badInput) -> Ok None
      | None -> Error "Enter a positive speed change."
    in
    let message = match preview with Error message -> message | _ -> "" in
    set "maneuver-error" message;
    hide "maneuver-error" (message = "");
    attribute amount "aria-invalid" (string_of_bool (message <> ""));
    let preview = Result.to_option preview |> Option.join in
    disable "maneuver-apply" (Option.is_none preview);
    hide "maneuver-forecast" (Option.is_none preview);
    pending := Option.map (fun (draft, _, _) -> draft) preview;
    Option.map (fun (_, velocity, orbit) -> render_forecast ~reference body velocity orbit; orbit) preview
  in
  let render (state : Session.t) =
    apply_staged_locking state;
    pending := None;
    locking := None;
    let inspect_open = Js.Opt.test (panel##getAttribute (string "open")) in
    let analysis_open = details_open "tidal-locking" in
    let bodies = (Session.current state).bodies in
    let selected = Array.find_opt (fun (body : Physics.body) -> body.id = state.selected) bodies in
    let analysis_available = Option.fold ~none:false ~some:(fun body -> not (Physics.is_tracer body)) selected
      && Array.exists (fun (body : Physics.body) -> body.id <> state.selected && not (Physics.is_tracer body)) bodies in
    hide "tidal-locking" (not analysis_available);
    hide "open-tidal-analysis" (not analysis_available);
    attribute (get "open-tidal-analysis") "aria-expanded" (string_of_bool (analysis_available && analysis_open));
    if inspect_open || (analysis_available && analysis_open) then (
      let candidates =
        Array.fold_right (fun (body : Physics.body) candidates ->
          if body.id = state.selected || Physics.is_tracer body then candidates else body :: candidates)
          bodies []
      in
      let strongest =
        List.fold_left (fun best (body : Physics.body) ->
          match best with Some (previous : Physics.body) when previous.mass >= body.mass -> best | _ -> Some body)
          None candidates
      in
      let reference =
        match Option.bind !preferred (fun id -> List.find_opt (fun (body : Physics.body) -> body.id = id) candidates) with
        | Some body -> Some body
        | None -> strongest
      in
      let choices = List.map (fun (body : Physics.body) -> body.id, body.name) candidates in
      let chosen = Option.map (fun (body : Physics.body) -> body.id) reference in
      let next_menu = Some (choices, chosen) in
      if !menu_state <> next_menu then (
        menu_state := next_menu;
        List.iter (fun field ->
          let menu = select field in
          text menu "";
          List.iter (fun (id, name) ->
            let option = Dom_html.createOption document in
            option##.value := string (string_of_int id);
            text option name;
            add menu option) choices;
          Option.iter (fun id -> set_select field (string_of_int id)) chosen)
          [ "orbit-reference"; "tidal-analysis-reference" ]);
      hide "orbit-reference-field" (candidates = []);
      let pair =
        Option.bind reference (fun reference ->
          Option.map (fun body -> reference, body) selected) in
      show "tidal-analysis-body" (fun ((reference : Physics.body), (body : Physics.body)) -> body.name ^ " relative to " ^ reference.name) pair;
      let estimate = Option.bind pair (fun (reference, body) ->
        Option.map (fun orbit -> reference, body, orbit) (Orbit_estimate.estimate ~reference body)) in
      locking := render_locking ~span:!preview_span pair estimate;
      if inspect_open then (
        render_tides pair;
        hide "orbit-elements" (Option.is_none estimate);
        hide "orbit-inspector-empty" (Option.is_some estimate);
        let can_plan = Option.is_some estimate && (state.mode = Setup || Session.can_schedule_maneuver state) in
        hide "maneuver-planner" (not can_plan);
        match estimate with
        | Some (reference, body, orbit) ->
          let proposed =
            if can_plan && Js.Opt.test (planner##getAttribute (string "open"))
            then render_planner state ~reference body else None
          in
          render_elements reference.name orbit ~proposed
        | None ->
          set "orbit-inspector-empty"
            (if candidates = [] then "An estimate needs another massive body in this frame."
             else "There isn’t enough separation to estimate an orbit in this frame.")))
  in
  let locking_changed () =
    render (model ());
    view_changed ()
  in
  click "open-tidal-analysis" (fun () ->
    List.iter (fun id -> flag id "open" true)
      [ "tidal-locking"; "tidal-lock-comparison"; "tidal-lock-heat-interval"
      ; "tidal-lock-heat-duration"; "tidal-lock-heat-duration-model-best" ];
    locking_changed ();
    let target = if Option.is_some !locking then "tidal-interval-heading" else "tidal-analysis-heading" in
    (get target)##focus);
  let seek_forecast step =
    staged_locking := None;
    set_input "tidal-lock-time" (string_of_int step);
    locking_changed ()
  in
  on (select "tidal-lock-span") Dom_html.Event.change (fun _ ->
    match int_of_string_opt (get_select "tidal-lock-span") with
    | Some next when Tides.valid_preview_span next && next <> !preview_span ->
      let step = Option.value (int_of_string_opt (Js.to_string (input "tidal-lock-time")##.value)) ~default:0 in
      let scaled_step = float_of_int (step * !preview_span) /. float_of_int next in
      preview_span := next;
      seek_forecast (min Tides.preview_steps (int_of_float (Float.round scaled_step)))
    | _ -> set_select "tidal-lock-span" (string_of_int !preview_span));
  List.iter (fun id -> on (get id) (Dom_html.Event.make "toggle") (fun _ -> locking_changed ()))
    [ "orbit-inspector"; "tidal-locking"; "tidal-lock-response-plan"; "tidal-lock-comparison"; "tidal-lock-heating"; "tidal-forecast-curves" ];
  List.iter (fun id -> on (get id) (Dom_html.Event.make "toggle") (fun _ -> render (model ())))
    [ "tidal-forces"; "tidal-lock-heat-interval"; "tidal-lock-heat-duration"; "tidal-lock-heat-duration-model-best" ];
  List.iter (fun (plot, details) ->
    on (get plot.Tidal_forecast_plot.id) Dom_html.Event.click (fun event ->
      Option.iter seek_forecast (Tidal_forecast_plot.step_at plot event));
    Tidal_forecast_plot.observe_size plot (fun () ->
      if details_open details then render (model ())))
    [ Tidal_forecast_plot.primary, "tidal-forecast-curves"
    ; Tidal_forecast_plot.comparison, "tidal-lock-comparison"
    ; Tidal_forecast_plot.heating_power, "tidal-lock-comparison"
    ; Tidal_forecast_plot.accumulated_heat, "tidal-lock-comparison" ];
  Tidal_forecast_plot.observe_size Tidal_forecast_plot.interval_difference (fun () ->
    if details_open "tidal-lock-heat-interval" then render (model ()));
  let duration_step = "tidal-lock-heat-duration-step" in
  let duration_plot = Tidal_forecast_plot.duration_leads in
  let seek_duration_step step =
    set_input duration_step (string_of_int step);
    render (model ()) in
  attribute (input duration_step) "max" (string_of_int Tides.heat_duration_steps);
  on (input duration_step) Dom_html.Event.input (fun _ -> render (model ()));
  on (get duration_plot.id) Dom_html.Event.click (fun event ->
    Option.iter seek_duration_step (Tidal_forecast_plot.step_at ~steps:Tides.heat_duration_steps duration_plot event));
  let seek_duration_peak select () =
    match !locking with
    | Some { comparison = Some { duration_reading = Some { curve; _ }; _ }; _ } ->
      Option.iter (fun peak -> seek_duration_step peak.Tides.duration_step) (select curve.best_lengths)
    | _ -> () in
  click "tidal-lock-heat-duration-best-primary-jump" (seek_duration_peak (fun peaks -> peaks.Tides.primary_duration_peak));
  click "tidal-lock-heat-duration-best-second-jump" (seek_duration_peak (fun peaks -> peaks.Tides.comparison_duration_peak));
  Tidal_forecast_plot.observe_size duration_plot (fun () ->
    if details_open "tidal-lock-heat-duration" && details_open "tidal-lock-heat-interval" then render (model ()));
  let seek_jump jump =
    if jump.span <> !preview_span then (
      preview_span := jump.span;
      set_select "tidal-lock-span" (string_of_int jump.span));
    seek_forecast jump.step
  in
  let time_jump () =
    Option.bind !locking (fun reading -> render_time_seek ~span:reading.preview_span reading.forecast) in
  on (input "tidal-lock-seek-years") Dom_html.Event.input (fun _ -> ignore (time_jump ()));
  on (get "tidal-lock-seek-form") Dom_html.Event.submit (fun event ->
    Dom.preventDefault event;
    Option.iter seek_jump (time_jump ()));
  click "tidal-lock-jump" (fun () ->
    Option.iter seek_jump (Option.bind !locking (fun reading -> reading.target_jump)));
  let seek_comparison event () =
    let comparison = Option.bind !locking (fun reading -> reading.comparison) in
    Option.iter seek_jump (Option.bind comparison event)
  in
  click "tidal-lock-second-jump" (seek_comparison (fun reading -> reading.target_jump));
  click "tidal-lock-heat-jump" (seek_comparison (fun reading -> reading.peak_jump));
  click "tidal-lock-heat-primary-jump" (seek_comparison (fun reading -> reading.primary_heat_jump));
  click "tidal-lock-heat-second-jump" (seek_comparison (fun reading -> reading.second_heat_jump));
  let jump_to_interval_start = seek_comparison (fun reading -> reading.interval_start_jump) in
  let jump_to_interval_end = seek_comparison (fun reading -> reading.interval_end_jump) in
  click "tidal-lock-heat-interval-jump-start" jump_to_interval_start;
  click "tidal-lock-heat-duration-model-timeline-jump-start" jump_to_interval_start;
  click "tidal-lock-heat-interval-jump-end" jump_to_interval_end;
  click "tidal-lock-heat-duration-model-timeline-jump-end" jump_to_interval_end;
  let use_cursor field () =
    match !locking with
    | Some { elapsed_years; comparison = Some _; _ } ->
      staged_locking := None;
      (input field)##.valueAsNumber := Js.number_of_float elapsed_years;
      locking_changed ()
    | _ -> () in
  click "tidal-lock-heat-interval-use-start" (use_cursor "tidal-lock-heat-interval-start");
  click "tidal-lock-heat-interval-use-end" (use_cursor "tidal-lock-heat-interval-end");
  let write_interval (interval : Tides.heat_interval) =
    (input "tidal-lock-heat-interval-start")##.valueAsNumber := Js.number_of_float interval.start_years;
    (input "tidal-lock-heat-interval-end")##.valueAsNumber := Js.number_of_float interval.end_years in
  let set_interval interval =
    staged_locking := None;
    write_interval interval;
    locking_changed () in
  on (get Tidal_forecast_plot.interval_difference.id) Dom_html.Event.click (fun event ->
    match !locking, Tidal_forecast_plot.step_at Tidal_forecast_plot.interval_difference event with
    | Some { forecast; preview_span; comparison = Some { heat_interval = Some interval; _ }; _ }, Some step ->
      let start_years = Tides.relaxation_times_at_step ~span:preview_span step *. forecast.relaxation_years in
      Option.iter write_interval (Tides.move_heat_interval interval ~start_years);
      seek_forecast step
    | _ -> ());
  let jump_to_interval_peak select () =
    match !locking with
    | Some { comparison = Some { interval_peaks = Some peaks; _ }; _ } ->
      Option.iter (fun (point : Tides.heat_interval_peak) ->
        write_interval point.interval;
        seek_forecast point.step) (select peaks)
    | _ -> () in
  click "tidal-lock-heat-interval-primary-peak-jump" (jump_to_interval_peak (fun peaks -> peaks.Tides.primary_peak));
  click "tidal-lock-heat-interval-second-peak-jump" (jump_to_interval_peak (fun peaks -> peaks.Tides.comparison_peak));
  let use_interval_model_peak select () =
    match !locking with
    | Some { comparison = Some { interval_model_peaks = Some peaks; _ }; _ } ->
      Option.iter (fun (interval, _) -> set_interval interval) (select peaks)
    | _ -> () in
  click "tidal-lock-heat-interval-model-primary-use" (use_interval_model_peak (fun peaks -> peaks.Tides.primary_maximum));
  click "tidal-lock-heat-interval-model-second-use" (use_interval_model_peak (fun peaks -> peaks.Tides.comparison_maximum));
  let use_duration_peak peaks select () =
    match !locking with
    | Some { comparison = Some { duration_reading = Some reading; _ }; _ } ->
      Option.iter (fun (interval, _) -> set_interval interval) (select (peaks reading))
    | _ -> () in
  let selected_length reading = reading.selected.model_peaks in
  let model_best_length reading = reading.curve.model_best_lengths in
  click "tidal-lock-heat-duration-primary-use" (use_duration_peak selected_length (fun peaks -> peaks.Tides.primary_maximum));
  click "tidal-lock-heat-duration-second-use" (use_duration_peak selected_length (fun peaks -> peaks.Tides.comparison_maximum));
  let use_model_primary = use_duration_peak model_best_length (fun peaks -> peaks.Tides.primary_maximum) in
  let use_model_second = use_duration_peak model_best_length (fun peaks -> peaks.Tides.comparison_maximum) in
  click "tidal-lock-heat-duration-model-best-primary-use" use_model_primary;
  click "tidal-lock-heat-duration-model-timeline-primary" use_model_primary;
  click "tidal-lock-heat-duration-model-best-second-use" use_model_second;
  click "tidal-lock-heat-duration-model-timeline-second" use_model_second;
  click "tidal-lock-heat-interval-move" (fun () ->
    match !locking with
    | Some { elapsed_years; comparison = Some { heat_interval = Some interval; _ }; _ } ->
      Option.iter set_interval (Tides.move_heat_interval interval ~start_years:elapsed_years)
    | _ -> ());
  click "tidal-lock-heat-interval-balance" (fun () ->
    match !locking with
    | Some { forecast; comparison = Some { model; heat_interval = Some interval; _ }; _ } ->
      Option.iter set_interval (Tides.equal_heat_interval forecast model interval)
    | _ -> ());
  on (input "tidal-lock-plan-years") Dom_html.Event.input (fun _ -> render (model ()));
  on (input "tidal-lock-plan-heat-percent") Dom_html.Event.input (fun _ -> render (model ()));
  on (input "tidal-lock-plan-heat-joules") Dom_html.Event.input (fun _ -> render (model ()));
  on (select "tidal-lock-plan-goal") Dom_html.Event.change (fun _ -> render (model ()));
  click "tidal-lock-plan-use" (fun () ->
    Option.iter (fun plan ->
      staged_locking := None;
      (input "tidal-lock-comparison-response")##.valueAsNumber := Js.number_of_float plan.planned_seconds;
      Option.iter (fun percent ->
        (input "tidal-lock-heat-target")##.valueAsNumber := Js.number_of_float percent) plan.planned_heat_percent;
      flag "tidal-lock-comparison" "open" true;
      locking_changed ()) (Option.bind !locking (fun reading -> reading.planned_response)));
  click "tidal-forecast-export" (fun () ->
    Option.iter (fun { body_id; reference_id; response_seconds; forecast; preview_span; _ } ->
      download_csv ~link_id:"tidal-forecast-download" ~filename:"orbit-lab-tidal-forecast.csv"
        (Tides.forecast_csv ~span:preview_span ~body_id ~reference_id ~response_seconds forecast)) !locking);
  click "tidal-lock-comparison-export" (fun () ->
    Option.iter (fun reading ->
      Option.iter (fun comparison ->
        download_csv ~link_id:"tidal-lock-comparison-download" ~filename:"orbit-lab-tidal-response-comparison.csv"
          (Tides.comparison_csv ~span:reading.preview_span ~body_id:reading.body_id ~reference_id:reading.reference_id
             ~reduction_percent:reading.reduction_percent ~heat_target_percent:comparison.heat_target_percent
             ~primary:(reading.response_seconds, reading.forecast)
             ~comparison:(comparison.seconds, comparison.model))) reading.comparison) !locking);
  click "tidal-lock-heat-interval-export" (fun () ->
    match !locking with
    | Some { body_id; reference_id; response_seconds; forecast
           ; comparison = Some { seconds; model; heat_interval = Some interval; _ }; _ } ->
      download_csv ~link_id:"tidal-lock-heat-interval-download" ~filename:"orbit-lab-tidal-heat-interval.csv"
        (Tides.heat_interval_csv ~body_id ~reference_id ~primary:(response_seconds, forecast)
           ~comparison:(seconds, model) interval)
    | _ -> ());
  click "tidal-lock-heat-interval-curve-export" (fun () ->
    match !locking with
    | Some { body_id; reference_id; response_seconds; forecast; preview_span
           ; comparison = Some { seconds; model; heat_interval = Some interval; _ }; _ }
      when interval_curve_available forecast interval ->
      download_csv ~link_id:"tidal-lock-heat-interval-curve-download" ~filename:"orbit-lab-tidal-heat-curve.csv"
        (Tides.heat_interval_sweep_csv ~span:preview_span ~body_id ~reference_id
           ~primary:(response_seconds, forecast) ~comparison:(seconds, model) interval)
    | _ -> ());
  click "tidal-lock-heat-duration-export" (fun () ->
    match !locking with
    | Some { body_id; reference_id; response_seconds; preview_span
           ; comparison = Some { seconds; duration_reading = Some { curve; _ }; _ }; _ } ->
      download_csv ~link_id:"tidal-lock-heat-duration-download" ~filename:"orbit-lab-tidal-heat-duration.csv"
        (Tides.heat_duration_csv ~span:preview_span ~body_id ~reference_id ~primary_seconds:response_seconds
           ~comparison_seconds:seconds curve.samples)
    | _ -> ());
  click "tidal-lock-heat-duration-model-best-export" (fun () ->
    match !locking with
    | Some { body_id; reference_id; response_seconds; preview_span; forecast
           ; comparison = Some { seconds; model; duration_reading = Some { curve; _ }; _ }; _ } ->
      download_csv ~link_id:"tidal-lock-heat-duration-model-best-download" ~filename:"orbit-lab-tidal-best-intervals.csv"
        (Tides.heat_duration_model_peaks_csv ~span:preview_span ~body_id ~reference_id
           ~primary:(response_seconds, forecast) ~comparison:(seconds, model) curve.model_best_lengths)
    | _ -> ());
  List.iter (fun id -> on (input id) Dom_html.Event.input (fun _ ->
    staged_locking := None;
    locking_changed ()))
    [ "tidal-lock-response"; "tidal-lock-time"; "tidal-lock-reduction"; "tidal-lock-comparison-response"; "tidal-lock-heat-target"
    ; "tidal-lock-heat-interval-start"; "tidal-lock-heat-interval-end" ];
  List.iter (fun field -> on (select field) Dom_html.Event.change (fun _ ->
    staged_locking := None;
    preferred := int_of_string_opt (get_select field);
    locking_changed ())) [ "orbit-reference"; "tidal-analysis-reference" ];
  on planner (Dom_html.Event.make "toggle") (fun _ -> render (model ()));
  let edit () = status ""; render (model ()) in
  on amount Dom_html.Event.input (fun _ -> edit ());
  on (select "maneuver-direction") Dom_html.Event.change (fun _ -> edit ());
  on (get "maneuver-form") Dom_html.Event.submit (fun event ->
    Dom.preventDefault event;
    Option.iter (fun draft ->
      let before : Session.t = model () in
      set_input "maneuver-delta" "";
      dispatch (Session.Change_velocity (draft.reference, draft.direction, draft.delta_km_s));
      let after : Session.t = model () in
      if after.system != before.system then status "Starting velocity updated."
      else if after == before then render after)
      !pending);
  click "maneuver-undo" (fun () ->
    let before : Session.t = model () in
    dispatch Session.Undo_velocity;
    if (model () : Session.t).system != before.system then status "Previous velocity restored.");
  let snapshot (state : Session.t) : Shared_setup.tidal_locking option =
    match !locking with
    | Some { body_id; reference_id; response_seconds; preview_span; reduction_percent; comparison; _ }
      when body_id = state.selected && details_open "tidal-locking" ->
      let step = int_of_string_opt (Js.to_string (input "tidal-lock-time")##.value) in
      let reduction_percent = Option.value reduction_percent ~default:Tides.default_reduction_percent in
      let comparison_seconds = Option.map (fun reading -> reading.seconds) comparison in
      let heat_target_percent = Option.bind comparison (fun reading -> reading.heat_target_percent) in
      let heat_interval = Option.bind comparison (fun reading -> reading.heat_interval) in
      Option.map (fun forecast_step ->
        { Shared_setup.reference_id; response_seconds; forecast_step; preview_span; reduction_percent; comparison_seconds; heat_target_percent
        ; heat_interval
        ; heating_open = details_open "tidal-lock-heating"
        ; curves_open = details_open "tidal-forecast-curves" }) step
    | _ -> None
  in
  render, snapshot, restore
