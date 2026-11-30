open Js_of_ocaml
open Orbit
open Browser

let target_id = "transit-coverage-target"
let level_id = "transit-coverage-level"
let trials_id = "transit-coverage-trials"

let model_label = function
  | Photometry.Independent -> "Independent"
  | Photometry.Correlated -> "Correlated"

let signed_points fraction =
  if fraction = 0. then "0.0" else Printf.sprintf "%+.1f" (100. *. fraction)

let render_paired level same_model (report : Photometry.coverage_result) =
  let counts = Photometry.paired_counts_at level report in
  List.iter (fun (suffix, count) ->
    let id = "transit-paired-" ^ suffix in
    set id (string_of_int count);
    attribute (get (id ^ "-segment")) "style" (Printf.sprintf "--trials: %d" count))
    [ "both", counts.both_covered; "matching", counts.matching_only
    ; "selected", counts.selected_only; "neither", counts.neither_covered ];
  let difference = float_of_int (counts.matching_only - counts.selected_only) /. float_of_int report.trials in
  set "transit-paired-difference" (signed_points difference ^ " percentage points");
  let confidence =
    if same_model then "Both fits use the same noise model."
    else
      Option.fold ~none:"" ~some:(fun (lower, upper) ->
        Printf.sprintf "Paired 95%% CI %s to %s pp" (signed_points lower) (signed_points upper))
        (Photometry.paired_confidence_interval counts)
  in
  set "transit-paired-confidence" confidence

let bind ?coverage_trial ~current_setup ~on_level_change () =
  let input = ref None and completed = ref None and version = ref 0 in
  let pending_trial = ref coverage_trial in
  let update_trials = Transit_coverage_trial.bind ~current_setup () in
  let run_button = "transit-coverage-run" and status = "transit-coverage-status" in
  let export_button = "transit-coverage-export" in
  let results = "transit-coverage-results" in
  let clear_completed () =
    completed := None;
    disable export_button true;
    update_trials None
  in
  let schedule advance =
    ignore (Dom_html.window##setTimeout (Js.wrap_callback advance) (Js.number_of_float 0.))
  in
  let level () = Photometry.coverage_level_of_key (get_select level_id) in
  let timing () = Photometry.coverage_target_of_key (get_select target_id) = Photometry.Midpoint in
  let render id level count summary =
    let { Photometry.covered; edge_intervals } = Photometry.counts_at level summary in
    let percent = 100. *. float_of_int covered /. float_of_int count in
    set (id ^ "-rate") (Printf.sprintf "%d / %d · %.1f%%" covered count percent);
    let details =
      match Photometry.coverage_errors summary with
      | Photometry.Depth_errors { rmse_ppm; reported_error_ppm } ->
        let half_width = Photometry.coverage_multiplier level *. reported_error_ppm in
        Printf.sprintf "Depth RMSE %.0f ppm · Interval ±%.0f ppm" rmse_ppm half_width
      | Photometry.Midpoint_errors { rmse_samples; estimates } ->
        let sample_minutes = 60. *. Transit.hours (Transit.midpoint + 1) in
        let estimate = Option.fold ~none:"" ~some:(fun rms ->
          Printf.sprintf "Midpoint RMSE %.1f min · " (rms *. sample_minutes)) rmse_samples in
        Printf.sprintf "%sEstimates %d · At limit %d" estimate estimates edge_intervals
    in
    set (id ^ "-error") details;
    let bar_style =
      Printf.sprintf "--coverage: %.4f%%; --nominal: %s%%" percent (Photometry.coverage_level_key level) in
    let confidence, whisker_style =
      match Photometry.coverage_confidence_interval ~covered ~trials:count with
      | Some (lower, upper) ->
        let low = 100. *. lower and high = 100. *. upper in
        Printf.sprintf "95%% CI %.1f–%.1f%%" low high,
        Printf.sprintf "; --ci-low: %.4f%%; --ci-high: %.4f%%" low high
      | None -> "", ""
    in
    set (id ^ "-confidence") confidence;
    attribute (get (id ^ "-bar")) "style" (bar_style ^ whisker_style)
  in
  let render_completed ?trial () =
    let selected_level = level () in
    Option.iter (fun (same_model, (report : Photometry.coverage_result), trials) ->
      render "transit-coverage-matching" selected_level report.trials report.matching;
      render "transit-coverage-selected" selected_level report.trials report.selected;
      render_paired selected_level same_model report;
      update_trials ?trial (Some (selected_level, trials));
      let nominal = Photometry.coverage_level_key selected_level in
      set "transit-coverage-note" (Printf.sprintf
        "Whiskers show 95%% confidence intervals for the measured coverage rates. The dashed line marks the nominal %s%% reference." nominal);
      hide "transit-coverage-timing-note" (not (timing ())))
      !completed
  in
  on (get level_id) Dom_html.Event.change (fun _ ->
    on_level_change (level ());
    render_completed ());
  click export_button (fun () ->
    Option.iter (fun (_, _, trials) ->
      let setup = current_setup () in
      Option.iter (fun (photo : Photometry.setup) ->
        let target = Photometry.coverage_target_key photo.coverage_target in
        let nominal = Photometry.coverage_level_key photo.coverage_level in
        let filename = Printf.sprintf "orbit-lab-coverage-%s-%s-seed-%d-%d.csv"
          target nominal photo.seed photo.coverage_trials in
        Option.iter (download_csv ~link_id:"transit-coverage-download" ~filename)
          (Transit_csv.render_coverage setup trials)) setup.Transit.photometry) !completed);
  let run ?trial () =
    Option.iter (fun (setup, ideal) ->
      Option.iter (fun run ->
        let started = !version in
        let trial_count = setup.Photometry.coverage_trials in
        clear_completed ();
        let batch_size = if setup.Photometry.coverage_target = Photometry.Midpoint then 4 else 8 in
        disable run_button true;
        hide results true;
        set status (Printf.sprintf "0 of %d trials" trial_count);
        let rec advance remaining () =
          if started = !version then (
            let count = min batch_size remaining in
            let report = Photometry.advance_coverage run ~count in
            if remaining > count then (
              set status (Printf.sprintf "%d of %d trials" report.trials trial_count);
              schedule (advance (remaining - count)))
            else (
              let selected_model = Photometry.assumed_noise_model setup in
              completed := Some (selected_model = setup.Photometry.noise_model, report, Photometry.coverage_history report);
              render_completed ?trial ();
              set "transit-coverage-matching-label" ("Matching fit · " ^ model_label setup.Photometry.noise_model);
              set "transit-coverage-selected-label" ("Selected fit · " ^ model_label selected_model);
              hide results false;
              set status "";
              disable export_button false;
              disable run_button false;
              Option.iter (fun _ -> Transit_coverage_trial.reveal ()) trial))
        in
        schedule (advance trial_count)) (Photometry.start_coverage setup ~flux:ideal)) !input
  in
  click run_button (fun () -> run ());
  fun ~trials data ->
    incr version;
    input := data;
    clear_completed ();
    hide results true;
    set "transit-coverage-intro" (if timing () then
      "Count how often the fitted timing bands contain the simulated midpoint. Both fits use the same seeded stack and search the same time grid."
    else
      "Count how often the fitted depth interval includes the true depth. Both fits use the same seeded stack, with shape and timing supplied.");
    set run_button (Printf.sprintf "Run %d trials" trials);
    disable run_button (Option.is_none data);
    set status (if Option.is_some data then "" else "Choose a transit with a positive noise level.");
    let trial = !pending_trial in
    pending_trial := None;
    Option.iter (fun number -> run ~trial:number ()) trial
