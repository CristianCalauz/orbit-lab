open Physics

type t =
  { separation : float
  ; near_outward : float
  ; far_outward : float
  ; surface_gravity : float
  ; fluid_roche_distance : float option
  }

let seconds_per_year = 365.25 *. 86_400.
let gravity_si = gravity *. Materials.kilometers 1. *. 1000. /. (seconds_per_year ** 2.)
let positive value = Float.is_finite value && value > 0.

let estimate ~(reference : body) body =
  let separation = distance reference.position body.position in
  if body.id = reference.id || not (positive separation && positive body.mass && positive body.radius
    && positive reference.mass && positive reference.radius) || separation < body.radius +. reference.radius
  then None
  else
    let proportion = body.radius /. separation in
    let near_distance = separation -. body.radius in
    let far_distance = separation +. body.radius in
    (* Factor the difference of inverse squares so a distant perturber
       still gives a measurable tide when the two accelerations round alike. *)
    let near_outward = gravity_si *. reference.mass /. near_distance /. near_distance
      *. proportion *. (2. -. proportion) in
    let far_outward = gravity_si *. reference.mass /. far_distance /. far_distance
      *. proportion *. (2. +. proportion) in
    let surface_gravity = gravity_si *. body.mass /. body.radius /. body.radius in
    let roche = 2.44 *. body.radius *. Float.cbrt (reference.mass /. body.mass) in
    let fluid_roche_distance =
      if reference.mass /. body.mass >= 10. && positive roche then Some roche else None in
    if positive near_outward && positive far_outward && positive surface_gravity then
      Some { separation; near_outward; far_outward; surface_gravity; fluid_roche_distance }
    else None

type synchronization =
  { initial_spin : float
  ; synchronous_spin : float
  ; relaxation_years : float
  ; inertia_kg_m2 : float
  }

let synchronization ~(reference : body) body (orbit : Orbit_estimate.t) ~response_seconds =
  match orbit.path, orbit.eccentricity, orbit.period, orbit.direction, orbit.periapsis with
  | Elliptic axis, Some eccentricity, Some period, Some direction, Some nearest
    when body.id <> reference.id && positive body.mass && positive reference.mass
      && positive body.radius && positive reference.radius && Float.is_finite body.spin
      && positive response_seconds && positive axis && positive period
      && eccentricity <= 0.05 && nearest >= body.radius +. reference.radius ->
    let sign = match direction with Orbit_shape.Clockwise -> -1. | Counterclockwise -> 1. in
    let synchronous_spin = sign *. 2. *. Float.pi /. period in
    let moment = inertia ~mass:body.mass ~radius:body.radius in
    let inertia_kg_m2 =
      inertia ~mass:(Materials.kilograms body.mass) ~radius:(Materials.kilometers body.radius *. 1000.) in
    let coupling = 3. *. gravity *. reference.mass *. reference.mass
      *. ((body.radius /. axis) ** 5.) /. axis *. (response_seconds /. seconds_per_year) in
    let relaxation_years = moment /. coupling in
    if Float.is_finite synchronous_spin && positive relaxation_years
       && Float.is_finite (5. *. relaxation_years) && positive inertia_kg_m2 then
      Some { initial_spin = body.spin; synchronous_spin; relaxation_years; inertia_kg_m2 }
    else None
  | _ -> None

let spin_after model ~years =
  if not (Float.is_finite years) || years < 0. then None
  else
    let fraction = -.expm1 (-.years /. model.relaxation_years) in
    Some (((1. -. fraction) *. model.initial_spin) +. (fraction *. model.synchronous_spin))

let is_synchronous model =
  abs_float (model.initial_spin -. model.synchronous_spin) <= 1e-12 *. abs_float model.synchronous_spin

let preview_steps = 500
let default_preview_span = 5
let preview_spans = [ 1; 5; 10; 20; 50 ]
let valid_preview_span span = List.mem span preview_spans
let steps_per_relaxation span = float_of_int preview_steps /. float_of_int span
let relaxation_times_at_step ?(span = default_preview_span) step =
  float_of_int step /. steps_per_relaxation span

let preview_horizon ~span model =
  relaxation_times_at_step ~span preview_steps *. model.relaxation_years

let preview_span_covering ~minimum model ~years =
  if not (Float.is_finite years) || years < 0. then None
  else List.find_opt (fun span ->
    let limit = float_of_int span *. model.relaxation_years in
    span >= minimum && Float.is_finite limit && years <= limit) preview_spans

let nearest_preview_sample ~minimum model ~years =
  Option.map (fun span ->
    let fraction = years /. (float_of_int span *. model.relaxation_years) in
    let step = int_of_float (Float.round (fraction *. float_of_int preview_steps)) in
    span, step) (preview_span_covering ~minimum model ~years)
let default_reduction_percent = 90.
let valid_target_percent percent = percent > 0. && percent < 100.
let valid_reduction_percent = valid_target_percent

type forecast_target = { elapsed_years : float; relaxation_times : float; preview_step : int option }

let initial_spin_offset model = (model.initial_spin -. model.synchronous_spin) /. seconds_per_year
let spin_energy model offset = 0.5 *. model.inertia_kg_m2 *. offset *. offset

let heat_limit_joules model =
  let heat = spin_energy model (initial_spin_offset model) in
  if Float.is_finite heat then Some heat else None

let heat_remaining_after model ~years =
  if not (Float.is_finite years) || years < 0. then None
  else Option.map (fun limit ->
    let log_fraction = -2. *. (years /. model.relaxation_years) in
    let fraction = exp log_fraction in
    if classify_float fraction = FP_normal then limit *. fraction
    else
      (* The fraction can underflow while the energy in joules is still representable. *)
      exp (log limit +. log_fraction)) (heat_limit_joules model)

type heat_interval = { start_years : float; end_years : float }

let heat_interval ~start_years ~end_years =
  if Float.is_finite start_years && Float.is_finite end_years && start_years >= 0. && end_years >= start_years
  then Some { start_years; end_years } else None

let heat_interval_duration interval = interval.end_years -. interval.start_years

let move_heat_interval interval ~start_years =
  let duration = heat_interval_duration interval in
  let end_years = start_years +. duration in
  if duration > 0. && end_years = start_years then None
  else heat_interval ~start_years ~end_years

let heat_in_interval model interval =
  let duration = heat_interval_duration interval in
  let fraction = -.expm1 (-2. *. (duration /. model.relaxation_years)) in
  Option.map (fun remaining ->
    if duration = 0. || classify_float fraction = FP_normal then remaining *. fraction
    else
      (* For a subnormal fraction, the exponential integral is linear to floating-point precision. *)
      exp (log remaining +. (log 2. +. log duration -. log model.relaxation_years)))
    (heat_remaining_after model ~years:interval.start_years)

type heat_interval_comparison =
  { primary_joules : float option
  ; comparison_joules : float option
  ; comparison_minus_primary_joules : float option
  }

let compare_interval_heat primary comparison interval =
  let primary_joules = heat_in_interval primary interval in
  let comparison_joules = heat_in_interval comparison interval in
  let comparison_minus_primary_joules =
    match primary_joules, comparison_joules with
    | Some first, Some second -> Some (second -. first)
    | _ -> None in
  { primary_joules; comparison_joules; comparison_minus_primary_joules }

type heat_interval_sample =
  { sample_start_years : float
  ; measurement : (heat_interval * heat_interval_comparison) option
  }

let heat_interval_sweep ~span ~primary ~comparison interval =
  Array.init (preview_steps + 1) (fun step ->
    let sample_start_years = relaxation_times_at_step ~span step *. primary.relaxation_years in
    let measurement = Option.map (fun moved -> moved, compare_interval_heat primary comparison moved)
      (move_heat_interval interval ~start_years:sample_start_years) in
    { sample_start_years; measurement })

type heat_interval_peak = { step : int; interval : heat_interval; gap_joules : float }

type heat_interval_peaks =
  { primary_peak : heat_interval_peak option
  ; comparison_peak : heat_interval_peak option
  }

let heat_interval_sweep_peaks samples =
  let primary = ref None and comparison = ref None in
  Array.iteri (fun step sample ->
    match sample.measurement with
    | Some (interval, { comparison_minus_primary_joules = Some gap_joules; _ }) when gap_joules <> 0. ->
      let peak = if gap_joules < 0. then primary else comparison in
      let exceeds = Option.fold ~none:true ~some:(fun old -> abs_float gap_joules > abs_float old.gap_joules) !peak in
      if exceeds then peak := Some { step; interval; gap_joules }
    | _ -> ()) samples;
  { primary_peak = !primary; comparison_peak = !comparison }

let equal_heat_interval_start primary comparison interval =
  let short = min primary.relaxation_years comparison.relaxation_years in
  let long = max primary.relaxation_years comparison.relaxation_years in
  let duration = heat_interval_duration interval in
  match heat_limit_joules primary, heat_limit_joules comparison with
  | Some first, Some second when first = second && first > 0.
      && not (is_synchronous primary || is_synchronous comparison)
      && duration > 0. && short < long ->
    let gap_fraction = (long -. short) /. long in
    let slow_time = 2. *. (duration /. long) in
    let gap_time = (duration /. short) *. (2. *. gap_fraction) in
    let log_duration = log 2. +. log duration in
    let log_fraction time log_time =
      let fraction = -.expm1 (-.time) in
      if classify_float fraction = FP_normal then log fraction else log_time in
    (* The faster response's heat fraction is the slower fraction plus
       exp(-slow_time) times the fraction due to the difference in rates. *)
    let log_gain = log_fraction gap_time (log_duration -. log short +. log gap_fraction)
      -. log_fraction slow_time (log_duration -. log long) -. slow_time in
    let log_epsilon = log epsilon_float in
    let start_years =
      (* A tiny gain can underflow before scaling by the relaxation time. *)
      if log_gain <= log_epsilon then
        exp (log short -. log 2. -. log gap_fraction +. log_gain)
      else
        let log_ratio = if log_gain >= -.log_epsilon then log_gain else log1p (exp log_gain) in
        short *. (0.5 *. log_ratio /. gap_fraction) in
    Some start_years
  | _ -> None

let equal_heat_interval primary comparison interval =
  Option.bind (equal_heat_interval_start primary comparison interval) (fun start_years ->
    move_heat_interval interval ~start_years)

let positive_heat_limit model =
  match heat_limit_joules model with
  | Some limit when limit > 0. -> Some limit
  | _ -> None

let heat_target_joules model ~percent =
  if not (valid_target_percent percent) || is_synchronous model then None
  else Option.map (fun limit -> limit *. (percent /. 100.)) (positive_heat_limit model)

let heat_target_percent model ~joules =
  if not (positive joules) || is_synchronous model then None
  else Option.bind (positive_heat_limit model) (fun limit ->
    let percent = (joules /. limit) *. 100. in
    if joules < limit && valid_target_percent percent then Some percent else None)

type response_goal = Spin_reduction | Heat_fraction

let goal_scale model = function
  | Spin_reduction -> Some 1.
  | Heat_fraction -> Option.map (fun _ -> 0.5) (positive_heat_limit model)

let target_relaxation_times percent =
  (* Near 100%, compute the surviving fraction before dividing. Keep
     log1p at the other end to preserve very small reductions. *)
  if percent <= 50. then -.log1p (-.percent /. 100.)
  else -.log ((100. -. percent) /. 100.)

let forecast_target ?(goal = Spin_reduction) ?(span = default_preview_span) ?preview_clock model ~percent =
  if not (valid_target_percent percent) || is_synchronous model then None
  else Option.bind (goal_scale model goal) (fun scale ->
    let relaxation_times = scale *. target_relaxation_times percent in
    let elapsed_years = relaxation_times *. model.relaxation_years in
    if not (Float.is_finite elapsed_years) then None
    else
      let reached =
        match preview_clock with
        | Some clock when clock.relaxation_years <> model.relaxation_years ->
          fun step -> relaxation_times_at_step ~span step *. clock.relaxation_years >= elapsed_years
        | _ -> fun step -> relaxation_times_at_step ~span step >= relaxation_times in
      let rec first low high =
        if low = high then low
        else
          let middle = (low + high) / 2 in
          if reached middle then first low middle else first (middle + 1) high in
      let preview_step = if reached preview_steps then Some (first 1 preview_steps) else None in
      Some { elapsed_years; relaxation_times; preview_step })

type spin_target = forecast_target
let spin_reduction_target ?span ?preview_clock model ~percent =
  forecast_target ?span ?preview_clock model ~percent

type forecast_fractions = { spin_remaining : float; power_remaining : float; heat_fraction : float }

let forecast_fractions relaxation_times =
  let spin_remaining = exp (-.relaxation_times) in
  { spin_remaining; power_remaining = spin_remaining *. spin_remaining
  ; heat_fraction = -.expm1 (-2. *. relaxation_times) }

let spin_remaining_percent model ~relaxation_times =
  if is_synchronous model then 0.
  else 100. *. (forecast_fractions relaxation_times).spin_remaining

type heating = { torque_nm : float; power_watts : float; heat_joules : float }

let response_for_target ?(goal = Spin_reduction) model ~response_seconds ~percent ~years =
  if not (positive years && positive response_seconds && valid_target_percent percent)
     || is_synchronous model then None
  else Option.bind (goal_scale model goal) (fun scale ->
    let times = target_relaxation_times percent in
    let ratio = model.relaxation_years /. years in
    let normalized = scale *. times *. ratio in
    let response = response_seconds *. normalized in
    if positive response && classify_float ratio = FP_normal && classify_float normalized = FP_normal
       && classify_float (scale *. times) = FP_normal then Some response
    else
      (* The ratio can overflow independently of the final response. *)
      let log_times = if times = 0. then log percent -. log 100. else log times in
      let response = exp (log response_seconds +. log model.relaxation_years +. log_times +. log scale -. log years) in
      if positive response then Some response else None)

let heating_after model ~years =
  if not (Float.is_finite years) || years < 0. then None
  else
    let fractions = forecast_fractions (years /. model.relaxation_years) in
    let initial_offset = initial_spin_offset model in
    let offset = initial_offset *. fractions.spin_remaining in
    let torque_nm = -.offset /. (model.relaxation_years *. seconds_per_year) *. model.inertia_kg_m2 in
    let power_watts = -.torque_nm *. offset in
    let heat_joules = spin_energy model initial_offset *. fractions.heat_fraction in
    if Float.is_finite torque_nm && Float.is_finite power_watts && Float.is_finite heat_joules then
      Some { torque_nm; power_watts; heat_joules }
    else None

let heating_power_crossing_years primary comparison =
  let short = min primary.relaxation_years comparison.relaxation_years in
  let long = max primary.relaxation_years comparison.relaxation_years in
  if short = long || is_synchronous primary then None
  else
    (* The shared spin energy cancels from the two exponential power curves.
       Use the difference of the time constants to retain close responses. *)
    let gap = long -. short in
    let relative_gap = gap /. short in
    let log_ratio =
      if Float.is_finite relative_gap then log1p relative_gap else log long -. log short in
    let years = short *. (0.5 *. log_ratio /. (gap /. long)) in
    if positive years then Some years else None

type heat_interval_model_peaks =
  { primary_maximum : (heat_interval * float) option
  ; comparison_maximum : (heat_interval * float) option
  }

let no_heat_interval_peaks = { primary_maximum = None; comparison_maximum = None }

let heat_interval_model_peaks ~span ~primary ~comparison interval =
  let horizon = preview_horizon ~span primary in
  match equal_heat_interval_start primary comparison interval, heating_power_crossing_years primary comparison with
  | Some balance, Some power_crossing when positive horizon ->
    (* The interval heats are exponentials with fixed coefficients. Their
       derivatives multiply those coefficients by the rates, shifting the
       equal-heat start by the same amount as the heating-power crossing. *)
    let turning_point = balance +. power_crossing in
    let measure peaks start_years =
      match move_heat_interval interval ~start_years with
      | None -> peaks
      | Some window ->
        let result = compare_interval_heat primary comparison window in
        let exceeds current gap =
          Option.fold ~none:true ~some:(fun (_, old_gap) -> abs_float gap > abs_float old_gap) current in
        match result.comparison_minus_primary_joules with
        | Some gap when gap < 0. && exceeds peaks.primary_maximum gap ->
          { peaks with primary_maximum = Some (window, gap) }
        | Some gap when gap > 0. && exceeds peaks.comparison_maximum gap ->
          { peaks with comparison_maximum = Some (window, gap) }
        | _ -> peaks in
    List.fold_left measure no_heat_interval_peaks [ 0.; min horizon turning_point; horizon ]
  | _ -> no_heat_interval_peaks

let heat_duration_model_peaks ~span ~primary ~comparison =
  let horizon = preview_horizon ~span primary in
  if not (positive horizon) then no_heat_interval_peaks
  else
    let measure end_years = heat_interval_model_peaks ~span ~primary ~comparison { start_years = 0.; end_years } in
    let longest = measure horizon in
    (* The faster response's cumulative lead has one maximum, at the power
       crossing. Its best interval starts at zero and ends at that crossing
       or at the horizon. Once an interval favors the slower response,
       extending its end increases the slower response's lead. *)
    match heating_power_crossing_years primary comparison with
    | Some crossing when crossing < horizon ->
      let shorter = measure crossing in
      if primary.relaxation_years < comparison.relaxation_years then
        { longest with primary_maximum = shorter.primary_maximum }
      else { longest with comparison_maximum = shorter.comparison_maximum }
    | _ -> longest

type heat_duration_sample =
  { duration_years : float
  ; model_peaks : heat_interval_model_peaks
  }

let heat_duration_steps = 100

let heat_duration_sweep ~span ~primary ~comparison =
  let horizon = preview_horizon ~span primary in
  match heat_limit_joules primary, heat_limit_joules comparison with
  | Some first, Some second when first = second && positive horizon ->
    Some (Array.init (heat_duration_steps + 1) (fun step ->
      let fraction = float_of_int step /. float_of_int heat_duration_steps in
      let duration_years = fraction *. horizon in
      let model_peaks =
        heat_interval_model_peaks ~span ~primary ~comparison { start_years = 0.; end_years = duration_years } in
      { duration_years; model_peaks }))
  | _ -> None

type heat_duration_peak = { duration_step : int; lead_joules : float }

type heat_duration_peaks =
  { primary_duration_peak : heat_duration_peak option
  ; comparison_duration_peak : heat_duration_peak option
  }

let heat_duration_sweep_peaks samples =
  let primary = ref None and comparison = ref None in
  let consider best duration_step = function
    | None -> ()
    | Some (_, gap) ->
      let lead_joules = abs_float gap in
      let previous = Option.fold ~none:0. ~some:(fun peak -> peak.lead_joules) !best in
      if lead_joules > previous then best := Some { duration_step; lead_joules } in
  Array.iteri (fun step sample ->
    consider primary step sample.model_peaks.primary_maximum;
    consider comparison step sample.model_peaks.comparison_maximum) samples;
  { primary_duration_peak = !primary; comparison_duration_peak = !comparison }

type heat_difference_peak = { peak_years : float; comparison_minus_primary_joules : float }

let peak_heat_difference primary comparison =
  Option.bind (heating_power_crossing_years primary comparison) (fun peak_years ->
    Option.bind (heat_limit_joules primary) (fun limit ->
      let first = primary.relaxation_years and second = comparison.relaxation_years in
      let slower = max first second in
      (* At the crossing, the power curves give the ratio of their remaining
         spin energies. Using that ratio avoids subtracting nearly equal heats. *)
      let fraction = exp (-2. *. (peak_years /. slower)) *. ((first -. second) /. slower) in
      let comparison_minus_primary_joules = limit *. fraction in
      if comparison_minus_primary_joules = 0. then None
      else Some { peak_years; comparison_minus_primary_joules }))

let append_heating csv model ~years =
  match heating_after model ~years with
  | Some heat -> Printf.bprintf csv "%.17g,%.17g,%.17g" heat.torque_nm heat.power_watts heat.heat_joules
  | None -> Buffer.add_string csv ",,"

let append_remaining_heat csv model ~years =
  Buffer.add_char csv ',';
  Option.iter (Printf.bprintf csv "%.17g") (heat_remaining_after model ~years)

let heat_interval_cells = function
  | None -> ",,"
  | Some result ->
    let joules = Option.fold ~none:"" ~some:(Printf.sprintf "%.17g") in
    Printf.sprintf "%s,%s,%s" (joules result.primary_joules) (joules result.comparison_joules)
      (joules result.comparison_minus_primary_joules)

let heat_interval_csv ~body_id ~reference_id ~primary:(primary_seconds, primary)
    ~comparison:(comparison_seconds, comparison) interval =
  let header = "body_id,reference_body_id,primary_response_seconds,comparison_response_seconds,\
    start_elapsed_years,end_elapsed_years,primary_interval_heat_j,comparison_interval_heat_j,\
    comparison_minus_primary_heat_j\r\n" in
  let result = compare_interval_heat primary comparison interval in
  header ^ Printf.sprintf "%d,%d,%.17g,%.17g,%.17g,%.17g,%s\r\n"
    body_id reference_id primary_seconds comparison_seconds interval.start_years interval.end_years
    (heat_interval_cells (Some result))

let heat_duration_model_peaks_csv ~span ~body_id ~reference_id ~primary:(primary_seconds, primary)
    ~comparison:(comparison_seconds, comparison) peaks =
  let csv = Buffer.create 512 in
  Buffer.add_string csv
    "body_id,reference_body_id,primary_response_seconds,comparison_response_seconds,preview_span,leading_response,\
     start_elapsed_years,end_elapsed_years,interval_duration_years,primary_interval_heat_j,\
     comparison_interval_heat_j,comparison_minus_primary_heat_j\r\n";
  let append leader = Option.iter (fun (interval, _) ->
    let result = compare_interval_heat primary comparison interval in
    Printf.bprintf csv "%d,%d,%.17g,%.17g,%d,%s,%.17g,%.17g,%.17g,%s\r\n"
      body_id reference_id primary_seconds comparison_seconds span leader interval.start_years interval.end_years
      (heat_interval_duration interval) (heat_interval_cells (Some result))) in
  append "primary" peaks.primary_maximum;
  append "comparison" peaks.comparison_maximum;
  Buffer.contents csv

let heat_interval_sweep_csv ~span ~body_id ~reference_id ~primary:(primary_seconds, primary)
    ~comparison:(comparison_seconds, comparison) interval =
  let csv = Buffer.create 70_000 in
  Buffer.add_string csv
    "body_id,reference_body_id,primary_response_seconds,comparison_response_seconds,forecast_step,\
     start_elapsed_years,end_elapsed_years,interval_duration_years,primary_interval_heat_j,\
     comparison_interval_heat_j,comparison_minus_primary_heat_j\r\n";
  let duration = heat_interval_duration interval in
  let samples = heat_interval_sweep ~span ~primary ~comparison interval in
  Array.iteri (fun step { sample_start_years; measurement } ->
    let finish, result = match measurement with
      | Some (moved, result) -> Printf.sprintf "%.17g" moved.end_years, Some result
      | None -> "", None in
    Printf.bprintf csv "%d,%d,%.17g,%.17g,%d,%.17g,%s,%.17g,%s\r\n"
      body_id reference_id primary_seconds comparison_seconds step sample_start_years finish duration
      (heat_interval_cells result)) samples;
  Buffer.contents csv

let heat_duration_csv ~span ~body_id ~reference_id ~primary_seconds ~comparison_seconds samples =
  let csv = Buffer.create 17_000 in
  Buffer.add_string csv
    "body_id,reference_body_id,primary_response_seconds,comparison_response_seconds,preview_span,\
     duration_step,interval_duration_years,primary_peak_start_years,primary_peak_end_years,primary_lead_j,\
     comparison_peak_start_years,comparison_peak_end_years,comparison_lead_j\r\n";
  let append_peak = function
    | Some (interval, gap) -> Printf.bprintf csv ",%.17g,%.17g,%.17g" interval.start_years interval.end_years (abs_float gap)
    | None -> Buffer.add_string csv ",,," in
  Array.iteri (fun step { duration_years; model_peaks } ->
    Printf.bprintf csv "%d,%d,%.17g,%.17g,%d,%d,%.17g"
      body_id reference_id primary_seconds comparison_seconds span step duration_years;
    append_peak model_peaks.primary_maximum;
    append_peak model_peaks.comparison_maximum;
    Buffer.add_string csv "\r\n") samples;
  Buffer.contents csv

let forecast_csv ?(span = default_preview_span) ~body_id ~reference_id ~response_seconds model =
  let csv = Buffer.create 60_000 in
  let decimals = if span = 1 then 3 else 2 in
  Buffer.add_string csv
    "body_id,reference_body_id,response_seconds,relaxation_times,elapsed_years,spin_rad_per_year,synchronous_spin_rad_per_year,torque_nm,heating_power_w,heat_generated_j,heat_remaining_j\r\n";
  for step = 0 to preview_steps do
    let relaxation_times = relaxation_times_at_step ~span step in
    let years = relaxation_times *. model.relaxation_years in
    Printf.bprintf csv "%d,%d,%.17g,%.*f,%.17g," body_id reference_id response_seconds decimals relaxation_times years;
    Option.iter (Printf.bprintf csv "%.17g") (spin_after model ~years);
    Printf.bprintf csv ",%.17g," model.synchronous_spin;
    append_heating csv model ~years;
    append_remaining_heat csv model ~years;
    Buffer.add_string csv "\r\n"
  done;
  Buffer.contents csv

let comparison_csv ~span ~body_id ~reference_id ~reduction_percent ~heat_target_percent ~primary:(primary_seconds, primary)
    ~comparison:(comparison_seconds, comparison) =
  let csv = Buffer.create 150_000 in
  let columns prefix = List.map (fun name -> prefix ^ "_" ^ name)
    [ "target_elapsed_years"; "spin_rad_per_year"; "spin_difference_remaining_percent"
    ; "torque_nm"; "heating_power_w"; "heat_generated_j" ] in
  let headings =
    [ "body_id"; "reference_body_id"; "primary_response_seconds"; "comparison_response_seconds"
    ; "forecast_step"; "elapsed_years"; "target_reduction_percent"; "synchronous_spin_rad_per_year" ]
    @ columns "primary" @ columns "comparison"
    @ [ "heat_target_percent"; "heat_target_j"; "primary_heat_target_elapsed_years"; "comparison_heat_target_elapsed_years"
      ; "primary_heat_remaining_j"; "comparison_heat_remaining_j" ] in
  Buffer.add_string csv (String.concat "," headings ^ "\r\n");
  let number = Printf.bprintf csv "%.17g" in
  let target model = Option.bind reduction_percent (fun percent ->
    Option.map (fun target -> target.elapsed_years) (spin_reduction_target model ~percent)) in
  let primary_target = target primary and comparison_target = target comparison in
  let heat_target_percent = Option.bind heat_target_percent (fun percent ->
    if valid_target_percent percent then Some percent else None) in
  let target_heat = Option.bind heat_target_percent (fun percent -> heat_target_joules primary ~percent) in
  let heat_target_time model = Option.bind heat_target_percent (fun percent ->
    Option.map (fun target -> target.elapsed_years) (forecast_target ~goal:Heat_fraction model ~percent)) in
  let heat_target_columns =
    [ heat_target_percent; target_heat; heat_target_time primary; heat_target_time comparison ]
    |> List.map (Option.fold ~none:"" ~some:(Printf.sprintf "%.17g"))
    |> String.concat "," in
  let append_response model target ~years =
    Option.iter number target;
    Buffer.add_char csv ',';
    Option.iter number (spin_after model ~years);
    Printf.bprintf csv ",%.17g,"
      (spin_remaining_percent model ~relaxation_times:(years /. model.relaxation_years));
    append_heating csv model ~years
  in
  for step = 0 to preview_steps do
    let years = relaxation_times_at_step ~span step *. primary.relaxation_years in
    Printf.bprintf csv "%d,%d,%.17g,%.17g,%d,%.17g,"
      body_id reference_id primary_seconds comparison_seconds step years;
    Option.iter number reduction_percent;
    Printf.bprintf csv ",%.17g," primary.synchronous_spin;
    append_response primary primary_target ~years;
    Buffer.add_char csv ',';
    append_response comparison comparison_target ~years;
    Buffer.add_char csv ',';
    Buffer.add_string csv heat_target_columns;
    append_remaining_heat csv primary ~years;
    append_remaining_heat csv comparison ~years;
    Buffer.add_string csv "\r\n"
  done;
  Buffer.contents csv
