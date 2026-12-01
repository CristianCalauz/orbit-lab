let header =
  String.concat ","
    [ "frame"; "elapsed_days"; "steps_per_orbit"; "reference_x_au"; "reference_y_au"
    ; "planet_x_au"; "planet_y_au"; "planet_vx_au_per_year"; "planet_vy_au_per_year"
    ; "position_error_km"; "radial_error_km"; "transverse_error_km"
    ; "semimajor_axis_drift_km"; "eccentricity_drift"; "energy_drift_percent"; "setup_query" ]

let render (setup : Accuracy.setup) (result : Accuracy.result) =
  let output = Buffer.create 65536 in
  let query = Accuracy.query setup and steps = Accuracy.steps setup.resolution in
  let km = Materials.kilometers in
  let optional format = Option.fold ~none:"" ~some:format in
  let write frame elapsed (reference : Physics.vector) steps (reading : Accuracy.reading) =
    Printf.bprintf output "%d,%.17g,%d,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%s,%s,%.17g,\"%s\"\r\n"
      frame elapsed steps reference.x reference.y reading.position.x reading.position.y
      reading.velocity.x reading.velocity.y (km reading.error) (km reading.radial_error)
      (km reading.transverse_error)
      (optional (fun axis -> Printf.sprintf "%.17g" (km axis)) reading.semimajor_error)
      (optional (Printf.sprintf "%.17g") reading.eccentricity_error)
      reading.energy_drift_percent query
  in
  Buffer.add_string output header;
  Buffer.add_string output "\r\n";
  Array.iteri (fun frame reference ->
    let elapsed = Accuracy.elapsed_days frame in
    write frame elapsed reference steps result.coarse.readings.(frame);
    write frame elapsed reference (2 * steps) result.fine.readings.(frame)) result.reference;
  Buffer.contents output

let render_retrace (setup : Accuracy.setup) (forward : Accuracy.result) (retrace : Accuracy.retrace) =
  let output = Buffer.create 65536 in
  let query = Accuracy.query setup and steps = Accuracy.steps setup.resolution in
  let last = Array.length retrace.coarse_return.samples - 1 in
  let growth = setup.return_view = Accuracy.Error_growth in
  let diagnostics = if growth then [ "position_error_growth_km_per_day"; "forward_reference_angle_deg" ] else [] in
  let header = String.concat ","
    ([ "return_frame"; "return_elapsed_days"; "forward_frame"; "steps_per_orbit"
     ; "forward_x_au"; "forward_y_au"; "forward_vx_au_per_year"; "forward_vy_au_per_year"
     ; "returned_x_au"; "returned_y_au"; "restored_vx_au_per_year"; "restored_vy_au_per_year"
     ; "position_error_km"; "velocity_error_m_per_s" ] @ diagnostics @ [ "setup_query" ]) in
  Buffer.add_string output header;
  Buffer.add_string output "\r\n";
  let write frame elapsed steps (run : Accuracy.run) (returned : Accuracy.return_run) =
    let forward_frame = last - frame in
    let matched = run.readings.(forward_frame) and sample = returned.samples.(frame) in
    Printf.bprintf output "%d,%.17g,%d,%d,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,"
      frame elapsed forward_frame steps matched.position.x matched.position.y matched.velocity.x matched.velocity.y
      sample.returned_position.x sample.returned_position.y sample.restored_velocity.x sample.restored_velocity.y
      (Materials.kilometers sample.position_error) (Accuracy.meters_per_second sample.velocity_error);
    if growth then (
      Option.iter (Printf.bprintf output "%.17g") (Accuracy.return_growth returned frame);
      Printf.bprintf output ",%.17g," (Accuracy.reference_angle forward forward_frame));
    Printf.bprintf output "\"%s\"\r\n" query in
  for frame = 0 to last do
    let elapsed = Accuracy.elapsed_days frame in
    write frame elapsed steps forward.coarse retrace.coarse_return;
    write frame elapsed (2 * steps) forward.fine retrace.fine_return
  done;
  Buffer.contents output

let render_turnaround_sweep (setup : Accuracy.setup) samples =
  let output = Buffer.create 4096 in
  Buffer.add_string output
    "turnaround_frame,turnaround_elapsed_days,steps_per_orbit,force_evaluations_per_pass,final_position_error_km,final_velocity_error_m_per_s,setup_query\r\n";
  let steps = Accuracy.steps setup.resolution in
  let write frame elapsed query steps (sample : Accuracy.return_sample) =
    Printf.bprintf output "%d,%.17g,%d,%d,%.17g,%.17g,\"%s\"\r\n"
      frame elapsed steps (Accuracy.force_evaluations_through_frame setup.solver frame steps)
      (Materials.kilometers sample.position_error) (Accuracy.meters_per_second sample.velocity_error) query in
  Array.iter (fun (sample : Accuracy.turnaround_sample) ->
    let frame = sample.turn_frame in
    let elapsed = Accuracy.elapsed_days frame in
    let query = Accuracy.query { setup with round_trip = true; turnaround = Some frame; frame = Some frame } in
    write frame elapsed query steps sample.coarse_end;
    write frame elapsed query (2 * steps) sample.fine_end) samples;
  Buffer.contents output

let position_error_column = function
  | Accuracy.Total -> "position_error_km"
  | Accuracy.Radial_component -> "radial_error_km"
  | Accuracy.Transverse_component -> "transverse_error_km"

let kepler_peak_query (setup : Accuracy.setup) ~shape ~solver ~resolution ~frame =
  Accuracy.query { setup with shape; solver; resolution; frame = Some frame; metric = Accuracy.Kepler_phase; round_trip = false }

let render_matched_phase ?(forward = false) (setup : Accuracy.setup) ((leapfrog, rk4) : Accuracy.phase_work_run * Accuracy.phase_work_run) =
  let output = Buffer.create 4096 in
  Buffer.add_string output "forward_orbit,solver,steps_per_orbit,force_evaluations_per_pass,";
  let sample_columns =
    if forward then "forward_frame,reference_angle_deg," ^ position_error_column setup.kepler_component
    else "return_frame,reference_angle_deg,position_error_growth_km_per_day" in
  Buffer.add_string output (sample_columns ^ ",setup_query\r\n");
  let write orbit (run : Accuracy.phase_work_run) =
    let cycle = run.cycles.(orbit) in
    let peak = cycle.points.(cycle.peak_index) in
    let query =
      if forward then kepler_peak_query setup ~shape:setup.shape ~solver:run.solver ~resolution:run.resolution ~frame:peak.frame
      else Accuracy.query { setup with solver = run.solver; resolution = run.resolution; frame = Some peak.frame
        ; round_trip = true; return_view = Accuracy.Error_growth; phase_view = Accuracy.Matched_work } in
    Printf.bprintf output "%d,%s,%d,%d,%d,%.17g,%.17g,\"%s\"\r\n"
      (orbit + 1) (Accuracy.solver_key run.solver) (Accuracy.steps run.resolution) run.evaluations
      peak.frame peak.angle peak.value query in
  for orbit = 0 to Array.length leapfrog.cycles - 1 do
    write orbit leapfrog;
    write orbit rk4
  done;
  Buffer.contents output

let render_eccentricity_sweep (setup : Accuracy.setup) samples =
  let output = Buffer.create 4096 in
  Printf.bprintf output "eccentricity,solver,steps_per_orbit,force_evaluations,forward_frame,reference_angle_deg,%s,setup_query\r\n"
    (position_error_column setup.kepler_component);
  let write shape solver peaks =
    let resolution = Accuracy.matched_resolution solver in
    let steps = Accuracy.steps resolution in
    let work = Accuracy.force_evaluations solver setup.horizon steps in
    let peak = Accuracy.component_peak setup.kepler_component peaks in
    let query = kepler_peak_query setup ~shape ~solver ~resolution ~frame:peak.frame in
    Printf.bprintf output "%s,%s,%d,%d,%d,%.17g,%.17g,\"%s\"\r\n"
      (Accuracy.shape_key shape) (Accuracy.solver_key solver) steps work peak.frame peak.angle peak.value query in
  Array.iter (fun (sample : Accuracy.kepler_eccentricity_sample) ->
    write sample.shape Accuracy.Leapfrog sample.leapfrog_peaks;
    write sample.shape Accuracy.Rk4 sample.rk4_peaks) samples;
  Buffer.contents output

let render_component_tolerance (setup : Accuracy.setup) ~limit samples =
  let output = Buffer.create 4096 in
  let setup = { setup with component_tolerance_km = Some limit } in
  Printf.bprintf output "eccentricity,solver,steps_per_orbit,force_evaluations,within_tolerance,tolerance_km,forward_frame,reference_angle_deg,%s,replay_column,setup_query\r\n"
    (position_error_column setup.kepler_component);
  let write shape solver (fit : Accuracy.tolerance_result) =
    let run = fit.run in
    let resolution = Accuracy.resolution_to_show run.steps in
    let column = if Accuracy.steps resolution = run.steps then "selected_step" else "half_step" in
    let peak = Accuracy.component_peak setup.kepler_component run.peaks in
    let query = kepler_peak_query setup ~shape ~solver ~resolution ~frame:peak.frame in
    Printf.bprintf output "%s,%s,%d,%d,%b,%.17g,%d,%.17g,%.17g,%s,\"%s\"\r\n"
      (Accuracy.shape_key shape) (Accuracy.solver_key solver) run.steps run.evaluations fit.meets
      limit peak.frame peak.angle peak.value column query in
  Array.iter (fun (sample : Accuracy.eccentricity_tolerance_sample) ->
    write sample.shape Accuracy.Leapfrog sample.leapfrog_fit;
    write sample.shape Accuracy.Rk4 sample.rk4_fit) samples;
  Buffer.contents output

let render_tolerance_curve (setup : Accuracy.setup) (leapfrog, rk4) =
  let output = Buffer.create 4096 in
  Printf.bprintf output "eccentricity,solver,steps_per_orbit,force_evaluations,minimum_tolerance_km,forward_frame,reference_angle_deg,%s,replay_column,setup_query\r\n"
    (position_error_column setup.kepler_component);
  let write solver (point : Accuracy.tolerance_breakpoint) =
    let run = point.run in
    let resolution = Accuracy.resolution_to_show run.steps in
    let column = if Accuracy.steps resolution = run.steps then "selected_step" else "half_step" in
    let peak = Accuracy.component_peak setup.kepler_component run.peaks in
    let replay = { setup with component_tolerance_km = Some point.tolerance_km } in
    let query = kepler_peak_query replay ~shape:setup.shape ~solver ~resolution ~frame:peak.frame in
    Printf.bprintf output "%s,%s,%d,%d,%.17g,%d,%.17g,%.17g,%s,\"%s\"\r\n"
      (Accuracy.shape_key setup.shape) (Accuracy.solver_key solver) run.steps run.evaluations
      point.tolerance_km peak.frame peak.angle peak.value column query in
  Array.iter (write Accuracy.Leapfrog) leapfrog;
  Array.iter (write Accuracy.Rk4) rk4;
  Buffer.contents output

let render_horizon_tolerance (setup : Accuracy.setup) ~limit ~force_limit samples =
  let output = Buffer.create 4096 in
  let setup = { setup with component_tolerance_km = Some limit; force_budget = Some force_limit } in
  Printf.bprintf output "eccentricity,reference_orbits,solver,steps_per_orbit,force_evaluations,status,tolerance_km,force_limit,forward_frame,reference_angle_deg,%s,replay_column,setup_query\r\n"
    (position_error_column setup.kepler_component);
  let write horizon solver (fit : Accuracy.horizon_fit) =
    let resolution = Accuracy.resolution_to_show fit.run.steps in
    let column = if Accuracy.steps resolution = fit.run.steps then "selected_step" else "half_step" in
    let peak = Accuracy.component_peak setup.kepler_component fit.run.peaks in
    let status = match fit.outcome with
      | Accuracy.Within_limits -> "within_limits"
      | Accuracy.Outside_tolerance -> "outside_tolerance"
      | Accuracy.Above_work_cap -> "above_work_cap" in
    let query = kepler_peak_query { setup with horizon } ~shape:setup.shape ~solver ~resolution ~frame:peak.frame in
    Printf.bprintf output "%s,%d,%s,%d,%d,%s,%.17g,%Ld,%d,%.17g,%.17g,%s,\"%s\"\r\n"
      (Accuracy.shape_key setup.shape) (Accuracy.orbits horizon) (Accuracy.solver_key solver)
      fit.run.steps fit.run.evaluations status limit force_limit peak.frame peak.angle peak.value column query in
  Array.iter (fun (row : Accuracy.horizon_tolerance_sample) ->
    write row.horizon Accuracy.Leapfrog row.leapfrog_horizon;
    write row.horizon Accuracy.Rk4 row.rk4_horizon) samples;
  Buffer.contents output

let render_longest_horizons (setup : Accuracy.setup) ~limit ~force_limit samples =
  let output = Buffer.create 4096 in
  let setup = { setup with component_tolerance_km = Some limit; force_budget = Some force_limit } in
  Printf.bprintf output "eccentricity,solver,status,reference_orbits,steps_per_orbit,force_evaluations,tolerance_km,force_limit,forward_frame,reference_angle_deg,%s,replay_column,setup_query\r\n"
    (position_error_column setup.kepler_component);
  let write shape solver (fit : Accuracy.longest_horizon_fit option) =
    Printf.bprintf output "%s,%s," (Accuracy.shape_key shape) (Accuracy.solver_key solver);
    match fit with
    | None -> Printf.bprintf output "no_tested_fit,,,,%.17g,%Ld,,,,,\r\n" limit force_limit
    | Some fit ->
      let horizon = fit.fit_horizon and run = fit.fit_run in
      let resolution = Accuracy.resolution_to_show run.steps in
      let column = if run.steps = Accuracy.steps resolution then "selected_step" else "half_step" in
      let peak = Accuracy.component_peak setup.kepler_component run.peaks in
      let query = kepler_peak_query { setup with horizon } ~shape ~solver ~resolution ~frame:peak.frame in
      Printf.bprintf output "within_limits,%d,%d,%d,%.17g,%Ld,%d,%.17g,%.17g,%s,\"%s\"\r\n"
        (Accuracy.orbits horizon) run.steps run.evaluations limit force_limit peak.frame peak.angle peak.value column query in
  Array.iter (fun (row : Accuracy.eccentricity_horizon_sample) ->
    write row.shape Accuracy.Leapfrog row.leapfrog_longest;
    write row.shape Accuracy.Rk4 row.rk4_longest) samples;
  Buffer.contents output

let render_horizon_crossings (setup : Accuracy.setup) ~limit ~force_limit samples =
  let output = Buffer.create 4096 in
  let component = setup.kepler_component in
  let setup = { setup with component_tolerance_km = Some limit; force_budget = Some force_limit } in
  Printf.bprintf output "eccentricity,reference_orbits,solver,steps_per_orbit,full_run_evaluations,tolerance_km,force_limit,status,forward_frame,elapsed_days,reference_angle_deg,%s,evaluations_through_frame,replay_column,setup_query\r\n"
    (position_error_column component);
  let write horizon solver (fit : Accuracy.horizon_fit) =
    let run = fit.run in
    Printf.bprintf output "%s,%d,%s,%d,%d,%.17g,%Ld,"
      (Accuracy.shape_key setup.shape) (Accuracy.orbits horizon) (Accuracy.solver_key solver)
      run.steps run.evaluations limit force_limit;
    match Accuracy.horizon_crossing ~component ~limit fit with
    | Unavailable -> Buffer.add_string output "above_work_cap,,,,,,,\r\n"
    | Within_tolerance -> Buffer.add_string output "within_tolerance,,,,,,,\r\n"
    | First_crossing sample ->
      let resolution = Accuracy.resolution_to_show run.steps in
      let column = if run.steps = Accuracy.steps resolution then "selected_step" else "half_step" in
      let query = kepler_peak_query { setup with horizon } ~shape:setup.shape ~solver ~resolution ~frame:sample.frame in
      let work = Accuracy.force_evaluations_through_frame solver sample.frame run.steps in
      Printf.bprintf output "crossed,%d,%.17g,%.17g,%.17g,%d,%s,\"%s\"\r\n"
        sample.frame (Accuracy.elapsed_days sample.frame) sample.angle sample.value work column query in
  Array.iter (fun (row : Accuracy.horizon_tolerance_sample) ->
    write row.horizon Accuracy.Leapfrog row.leapfrog_horizon;
    write row.horizon Accuracy.Rk4 row.rk4_horizon) samples;
  Buffer.contents output

let render_horizon_excursions (setup : Accuracy.setup) ~limit ~force_limit samples =
  let output = Buffer.create 4096 in
  let component = setup.kepler_component in
  let setup = { setup with component_tolerance_km = Some limit; force_budget = Some force_limit } in
  let error = position_error_column component in
  Printf.bprintf output "eccentricity,reference_orbits,solver,steps_per_orbit,full_run_evaluations,tolerance_km,force_limit,status,excursion,above_intervals,above_days,total_above_intervals,total_above_days,start_frame,end_frame,start_%s,recovery_%s,replay_column,start_query,recovery_query\r\n"
    error error;
  let number = Printf.sprintf "%.17g" in
  let days intervals = number (Accuracy.elapsed_days intervals) in
  let write horizon solver (fit : Accuracy.horizon_fit) =
    let run = fit.run in
    let row status fields =
      Printf.bprintf output "%s,%d,%s,%d,%d,%.17g,%Ld,%s,%s\r\n"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits horizon) (Accuracy.solver_key solver)
        run.steps run.evaluations limit force_limit status (String.concat "," fields) in
    match Accuracy.horizon_exposure ~component ~limit fit with
    | None -> row "above_work_cap" (List.init 12 (fun _ -> ""))
    | Some { excursions = []; _ } ->
      row "within_tolerance" [ ""; ""; ""; "0"; "0"; ""; ""; ""; ""; ""; ""; "" ]
    | Some exposure ->
      let resolution = Accuracy.resolution_to_show run.steps in
      let column = if run.steps = Accuracy.steps resolution then "selected_step" else "half_step" in
      let query frame = Printf.sprintf "\"%s\""
        (kepler_peak_query { setup with horizon } ~shape:setup.shape ~solver ~resolution ~frame) in
      List.iteri (fun index (excursion : Accuracy.tolerance_excursion) ->
        let first = excursion.crossing and count = excursion.interval_count in
        let status, recovery_error, recovery_query = match excursion.recovery with
          | None -> "open_at_end", "", ""
          | Some reading -> "recovered", number reading.value, query reading.frame in
        row status [ string_of_int (index + 1); string_of_int count; days count
          ; string_of_int exposure.above_intervals; days exposure.above_intervals
          ; string_of_int first.frame; string_of_int (first.frame + count)
          ; number first.value; recovery_error; column; query first.frame; recovery_query ]) exposure.excursions in
  Array.iter (fun (row : Accuracy.horizon_tolerance_sample) ->
    write row.horizon Accuracy.Leapfrog row.leapfrog_horizon;
    write row.horizon Accuracy.Rk4 row.rk4_horizon) samples;
  Buffer.contents output

let share_header =
  "eccentricity,reference_orbits,solver,steps_per_orbit,force_evaluations,tolerance_km,force_limit,error_component,status,above_intervals,total_intervals,above_days,above_percent,excursions,ends_above,replay_target,forward_frame,replay_column,setup_query\r\n"

let write_share output (setup : Accuracy.setup) ~limit ~force_limit ~shape ~solver
    (run : Accuracy.component_work_sample) exposure =
  let horizon = setup.horizon in
  Printf.bprintf output "%s,%d,%s,%d,%d,%.17g,%Ld,%s,"
    (Accuracy.shape_key shape) (Accuracy.orbits horizon) (Accuracy.solver_key solver)
    run.steps run.evaluations limit force_limit (Accuracy.position_component_key setup.kepler_component);
  match exposure with
  | None -> Buffer.add_string output "above_work_cap,,,,,,,,,,\r\n"
  | Some exposure ->
    let resolution = Accuracy.resolution_to_show run.steps in
    let replay = Accuracy.exposure_replay ~component:setup.kepler_component run exposure in
    let target_setup = { setup with component_tolerance_km = Some limit; force_budget = Some force_limit } in
    let query = kepler_peak_query target_setup ~shape ~solver ~resolution ~frame:replay.frame in
    let column = if run.steps = Accuracy.steps resolution then "selected_step" else "half_step" in
    let ends_above = List.exists (fun (excursion : Accuracy.tolerance_excursion) -> Option.is_none excursion.recovery) exposure.excursions in
    let target = if exposure.excursions = [] then "peak_error" else "first_crossing" in
    Printf.bprintf output "measured,%d,%d,%.17g,%.17g,%d,%b,%s,%d,%s,\"%s\"\r\n"
      exposure.above_intervals (Accuracy.intervals horizon) (Accuracy.elapsed_days exposure.above_intervals)
      (Accuracy.exposure_percent ~horizon exposure) (List.length exposure.excursions) ends_above target replay.frame column query

let render_eccentricity_exposure setup ~limit ~force_limit samples =
  let output = Buffer.create 4096 in
  Buffer.add_string output share_header;
  let write shape solver (result : Accuracy.exposure_fit) =
    write_share output setup ~limit ~force_limit ~shape ~solver result.exposure_run result.exposure in
  Array.iter (fun (row : Accuracy.eccentricity_exposure_sample) ->
    write row.shape Accuracy.Leapfrog row.leapfrog_exposure;
    write row.shape Accuracy.Rk4 row.rk4_exposure) samples;
  Buffer.contents output

let render_force_exposure (setup : Accuracy.setup) ~limit (leapfrog, rk4) =
  let output = Buffer.create 4096 in
  Buffer.add_string output share_header;
  let write solver (point : Accuracy.exposure_breakpoint) =
    let force_limit = Int64.of_int point.work_run.evaluations in
    write_share output setup ~limit ~force_limit ~shape:setup.shape ~solver point.work_run (Some point.work_exposure) in
  Array.iter (write Accuracy.Leapfrog) leapfrog;
  Array.iter (write Accuracy.Rk4) rk4;
  Buffer.contents output

let share_header_for target_column =
  Printf.sprintf "eccentricity,reference_orbits,solver,steps_per_orbit,force_evaluations,error_component,tolerance_km,%s,status,above_intervals,total_intervals,above_percent,force_cap,within_cap,replay_target,forward_frame,replay_column,setup_query\r\n"
    target_column

let share_target_header = share_header_for "max_above_percent"

let write_share_target ?(fragment = "") output (setup : Accuracy.setup) ~limit ~maximum ~shape ~solver ~status (point : Accuracy.exposure_breakpoint) =
  let component = setup.kepler_component and horizon = setup.horizon in
  let run = point.work_run and exposure = point.work_exposure in
  let resolution = Accuracy.resolution_to_show run.steps in
  let sample = Accuracy.exposure_replay ~component run exposure in
  let column = if Accuracy.steps resolution = run.steps then "selected_step" else "half_step" in
  let target = if exposure.excursions = [] then "peak_error" else "first_crossing" in
  let cap = Option.fold ~none:"" ~some:Int64.to_string setup.force_budget in
  let within = Option.fold ~none:"" ~some:(fun cap -> string_of_bool (Int64.of_int run.evaluations <= cap)) setup.force_budget in
  let replay = { setup with component_tolerance_km = Some limit; max_above_percent = Some maximum } in
  let query = kepler_peak_query replay ~shape ~solver ~resolution ~frame:sample.frame in
  Printf.bprintf output "%s,%d,%s,%d,%d,%s,%.17g,%.17g,%s,%d,%d,%.17g,%s,%s,%s,%d,%s,\"%s\"\r\n"
    (Accuracy.shape_key shape) (Accuracy.orbits horizon) (Accuracy.solver_key solver)
    run.steps run.evaluations (Accuracy.position_component_key component) limit maximum status
    exposure.above_intervals (Accuracy.intervals horizon) (Accuracy.exposure_percent ~horizon exposure)
    cap within target sample.frame column (query ^ fragment)

let render_share_target setup ~limit ~maximum samples =
  let output = Buffer.create 4096 in
  Buffer.add_string output share_target_header;
  let write shape solver (fit : Accuracy.share_fit) =
    let status = if fit.meets_share then "meets_share" else "closest_tested" in
    write_share_target output setup ~limit ~maximum ~shape ~solver ~status fit.chosen in
  Array.iter (fun (row : Accuracy.eccentricity_share_sample) ->
    write row.shape Accuracy.Leapfrog row.leapfrog_share;
    write row.shape Accuracy.Rk4 row.rk4_share) samples;
  Buffer.contents output

let render_share_horizons (setup : Accuracy.setup) ~limit ~maximum samples =
  let output = Buffer.create 4096 in
  Buffer.add_string output share_target_header;
  let write horizon solver (fit : Accuracy.share_horizon_fit) =
    let status = Accuracy.share_horizon_outcome_key fit.share_outcome in
    write_share_target output { setup with horizon } ~limit ~maximum ~shape:setup.shape ~solver ~status fit.share_choice in
  Array.iter (fun (sample : Accuracy.share_horizon_sample) ->
    write sample.share_length Accuracy.Leapfrog sample.leapfrog_share_horizon;
    write sample.share_length Accuracy.Rk4 sample.rk4_share_horizon) samples;
  Buffer.contents output

let render_longest_share_horizons (setup : Accuracy.setup) ~limit ~maximum samples =
  let output = Buffer.create 4096 in
  Buffer.add_string output share_target_header;
  let cap = Option.fold ~none:"" ~some:Int64.to_string setup.force_budget in
  let component = Accuracy.position_component_key setup.kepler_component in
  let write shape solver (fit : Accuracy.longest_share_fit option) =
    match fit with
    | Some fit ->
      write_share_target output { setup with horizon = fit.fit_length } ~limit ~maximum ~shape ~solver
        ~status:"within_limits" fit.fit_choice
    | None ->
      Printf.bprintf output "%s,,%s,,,%s,%.17g,%.17g,no_tested_fit,,,,%s,,,,,\r\n"
        (Accuracy.shape_key shape) (Accuracy.solver_key solver) component limit maximum cap in
  Array.iter (fun (sample : Accuracy.eccentricity_share_horizon_sample) ->
    write sample.shape Accuracy.Leapfrog sample.leapfrog_longest_share;
    write sample.shape Accuracy.Rk4 sample.rk4_longest_share) samples;
  Buffer.contents output

let render_share_horizon_curve (setup : Accuracy.setup) ~limit (leapfrog, rk4) =
  let output = Buffer.create 4096 in
  Buffer.add_string output (share_header_for "minimum_share_target_percent");
  let write solver (point : Accuracy.share_horizon_breakpoint) =
    let fit = point.qualified in
    write_share_target output { setup with horizon = fit.fit_length } ~limit ~maximum:point.minimum_percent
      ~shape:setup.shape ~solver ~status:"within_limits" fit.fit_choice in
  Array.iter (write Accuracy.Leapfrog) leapfrog;
  Array.iter (write Accuracy.Rk4) rk4;
  Buffer.contents output

let render_share_cap_curve ?(by_target = false) (setup : Accuracy.setup) ~limit curves =
  let output = Buffer.create 4096 in
  Buffer.add_string output (share_header_for "minimum_share_target_percent");
  let leapfrog, rk4 = if by_target then Accuracy.share_work_thresholds curves else curves in
  let fragment = if by_target then "#accuracy-work-by-share" else "" in
  let write solver (point : Accuracy.exposure_breakpoint) =
    let cap = Int64.of_int point.work_run.evaluations in
    let maximum = Accuracy.exposure_percent ~horizon:setup.horizon point.work_exposure in
    write_share_target ~fragment output { setup with force_budget = Some cap } ~limit ~maximum
      ~shape:setup.shape ~solver ~status:"within_limits" point in
  Array.iter (write Accuracy.Leapfrog) leapfrog;
  Array.iter (write Accuracy.Rk4) rk4;
  Buffer.contents output

let render_share_requirements_by_eccentricity (setup : Accuracy.setup) ~limit ~maximum samples =
  let output = Buffer.create 4096 in
  Buffer.add_string output share_target_header;
  let write shape horizon solver (fit : Accuracy.share_fit) =
    let status, force_budget = if fit.meets_share then
        "meets_share", Some (Int64.of_int fit.chosen.work_run.evaluations)
      else "closest_tested", setup.force_budget in
    write_share_target output { setup with horizon; force_budget } ~limit ~maximum ~shape ~solver ~status fit.chosen in
  Array.iter (fun (shape, rows) ->
    Array.iter (fun (row : Accuracy.share_horizon_requirement) ->
      write shape row.required_length Accuracy.Leapfrog row.leapfrog_required;
      write shape row.required_length Accuracy.Rk4 row.rk4_required) rows) samples;
  Buffer.contents output

let render_share_horizon_requirements (setup : Accuracy.setup) ~limit ~maximum samples =
  render_share_requirements_by_eccentricity setup ~limit ~maximum [| setup.shape, samples |]

let share_cost_fragment = "#accuracy-share-cost"
let share_cost_sweep_fragment = "#accuracy-share-cost-sweep"
let share_cost_length_fragment = "#accuracy-share-cost-by-length"
let share_cost_cap_curve_fragment = "#accuracy-share-cost-cap-curve"
let share_cost_cap_changes_fragment = "#accuracy-share-cost-cap-changes"
let replay_crossings_fragment = "#accuracy-replay-crossings"
let replay_solver_comparison_fragment = "#accuracy-replay-solver-comparison"
let replay_half_step_key = "replayHalfStep"
let replay_half_step_suffix enabled = if enabled then "&" ^ replay_half_step_key ^ "=1" else ""
let share_cost_compare_tolerance_key = "capCompareTolKm"

let share_cost_compare_tolerance_suffix = function
  | Some limit -> "&" ^ share_cost_compare_tolerance_key ^ "=" ^ Accuracy.budget_key limit
  | None -> ""

let replay_boundary_query (setup : Accuracy.setup) ~suffix frame =
  let query = kepler_peak_query setup ~shape:setup.shape ~solver:setup.solver ~resolution:setup.resolution ~frame in
  "\"" ^ query ^ suffix ^ "\""

let render_replay_crossings ?half_step (setup : Accuracy.setup) ~primary ~comparison selected =
  let output = Buffer.create 4096 in
  Buffer.add_string output "eccentricity,reference_orbits,solver,steps_per_orbit,error_component,primary_tolerance_km,comparison_tolerance_km,tolerance_track,excursion,status,above_intervals,above_days,track_above_intervals,total_intervals,crossing_frame,crossing_elapsed_days,crossing_error_km,crossing_setup_query,return_frame,return_elapsed_days,return_error_km,return_setup_query\r\n";
  let setup = { setup with component_tolerance_km = Some primary } in
  let steps = Accuracy.steps setup.resolution in
  let suffix = share_cost_compare_tolerance_suffix (Some comparison)
    ^ replay_half_step_suffix (Option.is_some half_step) ^ replay_crossings_fragment in
  let event_fields (sample : Accuracy.phase_sample) =
    [ string_of_int sample.frame; Printf.sprintf "%.17g" (Accuracy.elapsed_days sample.frame)
    ; Printf.sprintf "%.17g" sample.value; replay_boundary_query setup ~suffix sample.frame ] in
  let write steps track (exposure : Accuracy.tolerance_exposure) =
    List.iteri (fun index (event : Accuracy.tolerance_excursion) ->
      let status, recovery = match event.recovery with
        | Some sample -> "recovered", event_fields sample
        | None -> "open_at_end", [ ""; ""; ""; "" ] in
      Printf.bprintf output "%s,%d,%s,%d,%s,%.17g,%.17g,%s,%d,%s,%d,%.17g,%d,%d,%s\r\n"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.solver_key setup.solver)
        steps (Accuracy.position_component_key setup.kepler_component) primary comparison track (index + 1) status
        event.interval_count (Accuracy.elapsed_days event.interval_count) exposure.above_intervals (Accuracy.intervals setup.horizon)
        (String.concat "," (event_fields event.crossing @ recovery))) exposure.excursions in
  let write_run steps (primary_run, comparison_run) =
    write steps "primary" primary_run;
    write steps "comparison" comparison_run in
  write_run steps selected;
  Option.iter (write_run (2 * steps)) half_step;
  Buffer.contents output

let render_replay_disagreements (setup : Accuracy.setup) ~primary ~comparison (primary_windows, comparison_windows) =
  let output = Buffer.create 4096 in
  Buffer.add_string output "eccentricity,reference_orbits,solver,error_component,selected_steps_per_orbit,half_steps_per_orbit,primary_tolerance_km,comparison_tolerance_km,tolerance_track,window,above_replay,interval_count,duration_days,total_intervals,start_frame,start_elapsed_days,start_setup_query,end_frame_exclusive,end_elapsed_days,end_setup_query\r\n";
  let setup = { setup with component_tolerance_km = Some primary } in
  let steps = Accuracy.steps setup.resolution in
  let suffix = share_cost_compare_tolerance_suffix (Some comparison) ^ replay_half_step_suffix true ^ replay_crossings_fragment in
  let boundary frame =
    Printf.sprintf "%d,%.17g,%s" frame (Accuracy.elapsed_days frame) (replay_boundary_query setup ~suffix frame) in
  let write track windows =
    List.iteri (fun index (window : Accuracy.tolerance_disagreement) ->
      let above = match window.above with
        | Accuracy.Selected_step_above -> "selected_step"
        | Accuracy.Half_step_above -> "half_step" in
      let count = window.end_frame - window.start_frame in
      Printf.bprintf output "%s,%d,%s,%s,%d,%d,%.17g,%.17g,%s,%d,%s,%d,%.17g,%d,%s,%s\r\n"
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.solver_key setup.solver)
        (Accuracy.position_component_key setup.kepler_component) steps (2 * steps) primary comparison track (index + 1)
        above count (Accuracy.elapsed_days count) (Accuracy.intervals setup.horizon)
        (boundary window.start_frame) (boundary window.end_frame)) windows in
  write "primary" primary_windows;
  write "comparison" comparison_windows;
  Buffer.contents output

let render_replay_resolution_rows (setup : Accuracy.setup) ~primary ~comparison ~fragment ~agreement_columns by_solver =
  let output = Buffer.create 2048 in
  Buffer.add_string output "eccentricity,reference_orbits,solver,error_component,primary_tolerance_km,comparison_tolerance_km,selected_steps_per_orbit,half_steps_per_orbit,primary_disagreement_intervals,comparison_disagreement_intervals,total_intervals,selected_force_evaluations,half_step_force_evaluations,force_cap_evaluations,cap_status,setup_query";
  if agreement_columns then
    Buffer.add_string output ",primary_both_above_intervals,comparison_both_above_intervals,primary_both_within_intervals,comparison_both_within_intervals";
  Buffer.add_string output "\r\n";
  let setup = { setup with metric = Accuracy.Kepler_phase; round_trip = false; component_tolerance_km = Some primary } in
  let cap = Option.fold ~none:"" ~some:Int64.to_string setup.force_budget in
  let suffix = share_cost_compare_tolerance_suffix (Some comparison) ^ replay_half_step_suffix true ^ fragment in
  List.iter (fun (solver, samples) ->
    let setup = { setup with solver } in
    List.iter (fun (row : Accuracy.replay_disagreement_sample) ->
      let steps = Accuracy.steps row.resolution in
      let work = Accuracy.replay_pair_work setup row.resolution in
      let status = match work.cap_fit with
        | Some Both_within_cap -> "both_within_cap"
        | Some Selected_step_only -> "selected_step_only"
        | Some Both_over_cap -> "both_over_cap"
        | None -> "no_cap" in
      let query = Accuracy.query { setup with resolution = row.resolution } in
      Printf.bprintf output "%s,%d,%s,%s,%.17g,%.17g,%d,%d,%d,%d,%d,%d,%d,%s,%s,\"%s\""
        (Accuracy.shape_key setup.shape) (Accuracy.orbits setup.horizon) (Accuracy.solver_key solver)
        (Accuracy.position_component_key setup.kepler_component) primary comparison steps (2 * steps)
        row.primary_intervals row.comparison_intervals (Accuracy.intervals setup.horizon)
        work.selected_evaluations work.half_step_evaluations cap status (query ^ suffix);
      if agreement_columns then
        Printf.bprintf output ",%d,%d,%d,%d"
          row.primary_both_above_intervals row.comparison_both_above_intervals
          row.primary_both_within_intervals row.comparison_both_within_intervals;
      Buffer.add_string output "\r\n") samples) by_solver;
  Buffer.contents output

let render_replay_resolution_comparison (setup : Accuracy.setup) ~primary ~comparison samples =
  render_replay_resolution_rows setup ~primary ~comparison ~fragment:replay_crossings_fragment
    ~agreement_columns:false [ setup.solver, samples ]

let render_replay_solver_comparison setup ~primary ~comparison by_solver =
  render_replay_resolution_rows setup ~primary ~comparison ~fragment:replay_solver_comparison_fragment
    ~agreement_columns:true by_solver

type share_cost_caps = Replay_caps | Comparison_cap of int64 option

let render_share_cost_rows (setup : Accuracy.setup) ~limit ~suffix ~caps (targets : Accuracy.share_target_pair) samples =
  let output = Buffer.create 2048 in
  Buffer.add_string output "eccentricity,reference_orbits,solver,error_component,tolerance_km,baseline_target_percent,stricter_target_percent,total_intervals,status,additional_force_evaluations,baseline_steps_per_orbit,baseline_force_evaluations,baseline_above_intervals,baseline_frame,baseline_replay_column,baseline_setup_query,stricter_steps_per_orbit,stricter_force_evaluations,stricter_above_intervals,stricter_frame,stricter_replay_column,stricter_setup_query,force_evaluation_increase_percent";
  (match caps with
   | Replay_caps -> ()
   | Comparison_cap _ -> Buffer.add_string output ",comparison_force_cap,stricter_cap_margin_evaluations,stricter_cap_status");
  Buffer.add_string output "\r\n";
  let write horizon shape solver (result : Accuracy.share_work_comparison) =
    let status = match result.baseline_run, result.stricter_run with
      | _, Some _ -> "both_fit"
      | Some _, None -> "stricter_no_tested_fit"
      | None, None -> "neither_tested_fit" in
    let fields maximum = function
      | None -> [ ""; ""; ""; ""; ""; "" ]
      | Some (point : Accuracy.exposure_breakpoint) ->
        let run = point.work_run and component = setup.kepler_component in
        let resolution = Accuracy.resolution_to_show run.steps in
        let frame = (Accuracy.exposure_replay ~component run point.work_exposure).frame in
        let column = if Accuracy.steps resolution = run.steps then "selected_step" else "half_step" in
        let force_budget = match caps with
          | Replay_caps -> Some (Int64.of_int run.evaluations)
          | Comparison_cap cap -> cap in
        let replay = { setup with horizon; component_tolerance_km = Some limit; max_above_percent = Some maximum
          ; share_targets = Some targets; force_budget } in
        let query = kepler_peak_query replay ~shape ~solver ~resolution ~frame in
        [ string_of_int run.steps; string_of_int run.evaluations; string_of_int point.work_exposure.above_intervals
        ; string_of_int frame; column; "\"" ^ query ^ suffix ^ "\"" ] in
    let header =
      [ Accuracy.shape_key shape; string_of_int (Accuracy.orbits horizon); Accuracy.solver_key solver
      ; Accuracy.position_component_key setup.kepler_component; Printf.sprintf "%.17g" limit
      ; Printf.sprintf "%.17g" targets.baseline_target; Printf.sprintf "%.17g" targets.stricter_target
      ; string_of_int (Accuracy.intervals horizon); status
      ; Option.fold ~none:"" ~some:string_of_int result.additional_evaluations ] in
    let increase_percent = Accuracy.share_cost_increase result
      |> Option.fold ~none:"" ~some:(fun work -> Printf.sprintf "%.17g" (Accuracy.share_cost_percent work)) in
    Buffer.add_string output (String.concat "," (header
      @ fields targets.baseline_target result.baseline_run @ fields targets.stricter_target result.stricter_run @ [ increase_percent ]));
    (match caps with
     | Replay_caps -> ()
     | Comparison_cap force_cap ->
      let margin, status = match Accuracy.stricter_work_cap_margin ~force_cap result with
        | None -> "", (if Option.is_none result.stricter_run then "no_tested_fit" else "no_cap")
        | Some margin ->
          let status = if margin > 0L then "spare" else if margin < 0L then "short" else "at_cap" in
          Int64.to_string margin, status in
      let cap = Option.fold ~none:"" ~some:Int64.to_string force_cap in
      Printf.bprintf output ",%s,%s,%s" cap margin status);
    Buffer.add_string output "\r\n" in
  Array.iter (fun (horizon, shape, leapfrog, rk4) ->
    Option.iter (write horizon shape Accuracy.Leapfrog) leapfrog;
    Option.iter (write horizon shape Accuracy.Rk4) rk4) samples;
  Buffer.contents output

let share_cost_export_row horizon (sample : Accuracy.eccentricity_share_cost) =
  horizon, sample.shape, Some sample.leapfrog_cost, Some sample.rk4_cost

let render_share_work_cost_sweep (setup : Accuracy.setup) ~limit targets samples =
  let rows = Array.map (share_cost_export_row setup.horizon) samples in
  render_share_cost_rows setup ~limit ~suffix:share_cost_fragment ~caps:Replay_caps targets rows

let render_share_work_comparison (setup : Accuracy.setup) ~limit targets (leapfrog_cost, rk4_cost) =
  render_share_work_cost_sweep setup ~limit targets [| { Accuracy.shape = setup.shape; leapfrog_cost; rk4_cost } |]

let render_share_work_cost_lengths setup ~limit targets rows =
  let rows = Array.map (fun (horizon, sample) -> share_cost_export_row horizon sample) rows in
  render_share_cost_rows setup ~limit ~suffix:share_cost_length_fragment ~caps:Replay_caps targets rows

let render_share_work_cost_grid ?force_cap setup ~limit targets comparisons =
  let rows = Array.to_list comparisons
    |> List.map (fun (horizon, samples) -> Array.map (share_cost_export_row horizon) samples)
    |> Array.concat in
  let caps = Option.fold ~none:Replay_caps ~some:(fun cap -> Comparison_cap (Some cap)) force_cap in
  render_share_cost_rows setup ~limit ~suffix:share_cost_fragment ~caps targets rows

let render_visible_share_work_costs (setup : Accuracy.setup) ~limit ~view_suffix targets rows =
  render_share_cost_rows setup ~limit ~suffix:view_suffix ~caps:(Comparison_cap setup.force_budget) targets rows

let render_share_cost_cap_thresholds ?compare_tolerance (setup : Accuracy.setup) ~limit ~case_count
    (targets : Accuracy.share_target_pair) steps =
  let output = Buffer.create 2048 in
  Buffer.add_string output "cap_force_evaluations,leapfrog_within_cap,rk4_within_cap,total_within_cap,total_over_cap,total_no_tested_fit,total_solver_cases,error_component,tolerance_km,baseline_target_percent,stricter_target_percent,comparison_force_cap,setup_query\r\n";
  let available = Accuracy.share_cost_cap_total_at ~force_cap:Int64.max_int steps in
  let component = Accuracy.position_component_key setup.kepler_component in
  let comparison_cap = Option.fold ~none:"" ~some:Int64.to_string setup.force_budget in
  let suffix = share_cost_compare_tolerance_suffix compare_tolerance ^ share_cost_cap_curve_fragment in
  Array.iter (fun (step : Accuracy.share_cost_cap_step) ->
    let within = step.leapfrog_within + step.rk4_within in
    let at_threshold =
      { setup with metric = Accuracy.Kepler_phase; round_trip = false; component_tolerance_km = Some limit
      ; share_targets = Some targets; force_budget = Some (Int64.of_int step.cap_evaluations) } in
    Printf.bprintf output "%d,%d,%d,%d,%d,%d,%d,%s,%.17g,%.17g,%.17g,%s,\"%s%s\"\r\n"
      step.cap_evaluations step.leapfrog_within step.rk4_within within (available - within) (case_count - available)
      case_count component limit targets.baseline_target targets.stricter_target comparison_cap
      (Accuracy.query at_threshold) suffix) steps;
  Buffer.contents output

let render_share_cost_cap_changes (setup : Accuracy.setup) ~limit ~compare_tolerance ~force_cap
    (targets : Accuracy.share_target_pair) changes =
  let output = Buffer.create 2048 in
  Buffer.add_string output "eccentricity,reference_orbits,solver,error_component,baseline_target_percent,stricter_target_percent,comparison_force_cap,primary_tolerance_km,primary_cap_status,primary_force_evaluations,comparison_tolerance_km,comparison_cap_status,comparison_force_evaluations,setup_query\r\n";
  let component = Accuracy.position_component_key setup.kepler_component in
  let suffix = share_cost_compare_tolerance_suffix (Some compare_tolerance) ^ share_cost_cap_changes_fragment in
  let status_fields = function
    | Accuracy.Within_cap work -> "within_cap", string_of_int work
    | Accuracy.Over_cap work -> "over_cap", string_of_int work
    | Accuracy.No_tested_fit -> "no_tested_fit", "" in
  List.iter (fun (change : Accuracy.share_cost_cap_change) ->
    let horizon = change.change_horizon in
    let primary_status, primary_work = status_fields change.primary_status in
    let comparison_status, comparison_work = status_fields change.comparison_status in
    let selected_case =
      { setup with horizon; shape = change.change_shape; solver = change.change_solver
      ; metric = Accuracy.Kepler_phase; round_trip = false; component_tolerance_km = Some limit
      ; share_targets = Some targets; force_budget = Some force_cap
      ; frame = Option.map (min (Accuracy.intervals horizon)) setup.frame } in
    Printf.bprintf output "%s,%d,%s,%s,%.17g,%.17g,%Ld,%.17g,%s,%s,%.17g,%s,%s,\"%s%s\"\r\n"
      (Accuracy.shape_key change.change_shape) (Accuracy.orbits horizon) (Accuracy.solver_key change.change_solver)
      component targets.baseline_target targets.stricter_target force_cap limit primary_status primary_work
      compare_tolerance comparison_status comparison_work (Accuracy.query selected_case) suffix) changes;
  Buffer.contents output
