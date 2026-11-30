open Js_of_ocaml
open Orbit
open Browser

let trial_count = 128

let model_label = function
  | Photometry.Independent -> "Independent"
  | Photometry.Correlated -> "Correlated"

let bind () =
  let input = ref None and version = ref 0 in
  let run_button = "transit-coverage-run" and status = "transit-coverage-status" in
  let results = "transit-coverage-results" in
  let schedule advance =
    ignore (Dom_html.window##setTimeout (Js.wrap_callback advance) (Js.number_of_float 0.))
  in
  let render id count (summary : Photometry.coverage_summary) =
    let percent = 100. *. float_of_int summary.covered /. float_of_int count in
    set (id ^ "-rate") (Printf.sprintf "%d / %d · %.1f%%" summary.covered count percent);
    set (id ^ "-error") (Printf.sprintf "Depth RMSE %.0f ppm · Reported SE %.0f ppm"
      summary.rmse_ppm summary.reported_error_ppm);
    attribute (get (id ^ "-bar")) "style" (Printf.sprintf "--coverage: %.4f%%" percent)
  in
  click run_button (fun () ->
    Option.iter (fun (setup, ideal) ->
      Option.iter (fun run ->
        let started = !version in
        disable run_button true;
        hide results true;
        set status (Printf.sprintf "0 of %d trials" trial_count);
        let rec advance remaining () =
          if started = !version then (
            let count = min 8 remaining in
            let report = Photometry.advance_coverage run ~count in
            if remaining > count then (
              set status (Printf.sprintf "%d of %d trials" report.trials trial_count);
              schedule (advance (remaining - count)))
            else (
              render "transit-coverage-matching" report.trials report.matching;
              render "transit-coverage-selected" report.trials report.selected;
              set "transit-coverage-matching-label" ("Matching fit · " ^ model_label setup.Photometry.noise_model);
              set "transit-coverage-selected-label" ("Selected fit · " ^ model_label (Photometry.assumed_noise_model setup));
              hide results false;
              set status "";
              disable run_button false))
        in
        schedule (advance trial_count)) (Photometry.start_coverage setup ~flux:ideal)) !input);
  fun data ->
    incr version;
    input := data;
    hide results true;
    disable run_button (Option.is_none data);
    set status (if Option.is_some data then "" else "Choose a transit with a positive noise level.")
