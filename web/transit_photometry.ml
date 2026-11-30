open Js_of_ocaml
open Orbit
open Browser

let minute_value offset =
  let time = 60. *. Transit.hours (Transit.midpoint + offset) in
  if offset = 0 then "0.0" else Printf.sprintf "%+.1f" time

let minutes offset = minute_value offset ^ " min"

let noise_description model =
  match model with
  | Photometry.Independent -> "independent errors"
  | Photometry.Correlated ->
    Printf.sprintf "an adjacent error correlation of %.2f" (Photometry.correlation model)

let render_timing id estimate =
  let times (range : Photometry.timing_range) =
    if range.first_offset = range.last_offset then minutes range.first_offset
    else minute_value range.first_offset ^ " to " ^ minutes range.last_offset
  in
  hide (id ^ "-range-row") (Option.is_none estimate);
  hide (id ^ "-range-limit") (not (Option.fold ~none:false
    ~some:(fun (fit : Photometry.timing_fit) -> fit.reaches_limit) estimate));
  set (id ^ "-time") (Option.fold ~none:"—"
    ~some:(fun (fit : Photometry.timing_fit) -> minutes fit.midpoint_offset) estimate);
  set (id ^ "-range") (Option.fold ~none:""
    ~some:(fun (fit : Photometry.timing_fit) -> String.concat ", " (List.map times fit.ranges)) estimate)

let start ?coverage_trial ~initial ~current_setup (observation : Transit.result) ~on_change =
  let observation = ref observation in
  let options = ref (Option.value initial ~default:Photometry.default) in
  let active = ref (Option.is_some initial) in
  let panel = get "transit-photometry" in
  let measurement = ref None in
  let update_coverage = Transit_coverage.bind ?coverage_trial ~current_setup ~on_level_change:(fun level ->
    options := Photometry.with_coverage_level level !options;
    on_change (if !active then Some !options else None)) () in
  let noise = "transit-photometry-noise" and visits = "transit-photometry-visits" in
  let model = "transit-photometry-noise-model" in
  let fit_model = "transit-photometry-fit-noise" in
  let timing = "transit-photometry-timing" and offset = "transit-photometry-offset" in
  let redraw () =
    Option.iter (Transit_plot.photometry ~focus_timing:(Option.is_some (!options).timing_offset)) !measurement
  in
  let refresh () =
    let trials = (!options).coverage_trials in
    measurement := if !active then (
      let ideal = Array.map (fun (sample : Transit.reading) -> sample.flux) (!observation).samples in
      let result = Photometry.observe !options ~flux:ideal in
      update_coverage ~trials (if (!options).noise_ppm > 0 && Option.is_some result.depths then Some (!options, ideal) else None);
      let rms = Printf.sprintf "%.1f ppm RMS" in
      set "transit-photometry-first-rms" (rms result.first_rms_ppm);
      set "transit-photometry-average-rms" (rms result.average_rms_ppm);
      set "transit-photometry-expected" (Printf.sprintf "%.1f ppm" result.expected_rms_ppm);
      let noise_model = (!options).noise_model in
      let assumed = Photometry.assumed_noise_model !options in
      hide "transit-photometry-noise-help" (noise_model = Photometry.Independent && assumed = Photometry.Independent);
      set "transit-photometry-noise-help" (Printf.sprintf
        "The simulation uses %s. The fit assumes %s."
        (noise_description noise_model) (noise_description assumed));
      let has_depths = Option.is_some result.depths in
      let fits_timing = Option.is_some (!options).timing_offset in
      let first_timing = Option.bind result.depths (fun depths -> depths.first_depth.timing)
      and average_timing = Option.bind result.depths (fun depths -> depths.average_depth.timing) in
      let first_lag = Option.bind result.depths (fun depths -> depths.first_depth.residual_lag)
      and average_lag = Option.bind result.depths (fun depths -> depths.average_depth.residual_lag) in
      let has_ranges = Option.is_some first_timing || Option.is_some average_timing in
      set "transit-photometry-fit-key-text" (if fits_timing then "Timing and depth fit" else "Depth fit");
      hide "transit-photometry-offset-control" (not fits_timing);
      List.iter (fun id -> hide id (not (has_depths && fits_timing)))
        [ "transit-photometry-first-time-row"; "transit-photometry-average-time-row" ];
      hide "transit-photometry-range-key" (not has_ranges);
      hide "transit-photometry-range-help" (not has_ranges);
      set "transit-photometry-range-help"
        (if (!options).noise_ppm = 0 then "Shading marks exact matches on the trial grid."
         else "Shading marks trial times within one χ² unit of the best fit under its noise assumption.");
      hide "transit-photometry-lag-help" (Option.is_none first_lag && Option.is_none average_lag);
      List.iter (fun (id, lag) ->
        hide (id ^ "-row") (Option.is_none lag);
        set id (Option.fold ~none:"" ~some:(Printf.sprintf "%.2f") lag))
        [ "transit-photometry-first-lag", first_lag; "transit-photometry-average-lag", average_lag ];
      render_timing "transit-photometry-first" first_timing;
      render_timing "transit-photometry-average" average_timing;
      List.iter (fun id -> hide id (not has_depths))
        [ "transit-photometry-depth-key"; "transit-photometry-first-depth-row"
        ; "transit-photometry-average-depth-row"; "transit-photometry-ideal-row"
        ; "transit-photometry-depth-help" ];
      Option.iter (fun (depths : Photometry.depth_comparison) ->
        let depth (fit : Photometry.depth_fit) =
          Printf.sprintf "%.0f ± %.0f ppm" fit.depth_ppm fit.standard_error_ppm in
        set "transit-photometry-first-depth" (depth depths.first_depth);
        set "transit-photometry-average-depth" (depth depths.average_depth);
        set "transit-photometry-depth-help" (if fits_timing then
          "The timing fit searches ±60 minutes from nominal in 1.5-minute steps. Depth uncertainty is one standard error at the fitted time."
        else
          "The fit uses the supplied transit shape and timing. The ± value gives one standard error under the selected noise model.");
        set "transit-photometry-ideal-depth" (Printf.sprintf "%.0f ppm" (1e6 *. (!observation).depth))) result.depths;
      disable "transit-photometry-new" ((!options).noise_ppm = 0);
      Some result
    ) else (update_coverage ~trials None; None);
    disable "transit-photometry-export" (Option.is_none !measurement);
    redraw ()
  in
  let publish () =
    refresh ();
    on_change (if !active then Some !options else None)
  in
  let select_options () =
    match int_of_string_opt (get_select noise), int_of_string_opt (get_select visits),
          Photometry.noise_model_of_key (get_select model) with
    | Some noise_ppm, Some visits, Some noise_model ->
      let timing_offset = if Js.to_bool (input timing)##.checked then
          Photometry.timing_offset_of_key (get_select offset)
        else None in
      let fit_noise_model = Photometry.noise_model_of_key (get_select fit_model) in
      let coverage_target = Photometry.coverage_target_of_key (get_select Transit_coverage.target_id) in
      let coverage_trials =
        Option.value (int_of_string_opt (get_select Transit_coverage.trials_id)) ~default:Photometry.default.coverage_trials in
      Option.iter (fun config ->
        options := config |> Photometry.with_noise_model noise_model
          |> Photometry.with_fit_noise_model fit_noise_model |> Photometry.with_coverage_target coverage_target
          |> Photometry.with_coverage_level (!options).coverage_level |> Photometry.with_coverage_trials coverage_trials;
        publish ()) (Photometry.make ~noise_ppm ~visits ~seed:(!options).seed ~timing_offset)
    | _ -> ()
  in
  set_select noise (string_of_int (!options).noise_ppm);
  set_select model (Photometry.noise_model_key (!options).noise_model);
  set_select fit_model (Option.fold ~none:"match" ~some:Photometry.noise_model_key (!options).fit_noise_model);
  set_select Transit_coverage.target_id (Photometry.coverage_target_key (!options).coverage_target);
  set_select Transit_coverage.level_id (Photometry.coverage_level_key (!options).coverage_level);
  set_select Transit_coverage.trials_id (string_of_int (!options).coverage_trials);
  set_select visits (string_of_int (!options).visits);
  set_checked timing (Option.is_some (!options).timing_offset);
  Option.iter (fun frames -> set_select offset (string_of_int frames)) (!options).timing_offset;
  if !active then attribute panel "open" "";
  on panel (Dom_html.Event.make "toggle") (fun _ ->
    let opened = Js.to_bool (panel##hasAttribute (string "open")) in
    if opened <> !active then (
      active := opened;
      publish ()));
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ -> select_options ()))
    [ noise; model; visits; fit_model; timing; offset; Transit_coverage.target_id; Transit_coverage.trials_id ];
  click "transit-photometry-new" (fun () ->
    options := Photometry.next_sample !options;
    publish ());
  click "transit-photometry-export" (fun () ->
    Option.iter (fun samples ->
      let filename = Printf.sprintf "orbit-lab-transit-seed-%d.csv" (!options).seed in
      Option.iter (download_csv ~link_id:"transit-photometry-download" ~filename)
        (Transit_csv.render (current_setup ()) samples)) !measurement);
  on Dom_html.window Dom_html.Event.resize (fun _ -> redraw ());
  refresh ();
  fun updated ->
    observation := updated;
    refresh ()
