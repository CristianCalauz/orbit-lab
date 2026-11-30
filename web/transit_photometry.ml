open Js_of_ocaml
open Orbit
open Browser

let start ~initial (observation : Transit.result) ~on_change =
  let observation = ref observation in
  let options = ref (Option.value initial ~default:Photometry.default) in
  let active = ref (Option.is_some initial) in
  let panel = get "transit-photometry" in
  let measurement = ref None in
  let noise = "transit-photometry-noise" and visits = "transit-photometry-visits" in
  let redraw () =
    Option.iter (fun (ideal, result) -> Transit_plot.photometry ~ideal result) !measurement
  in
  let refresh () =
    measurement := if !active then (
      let ideal = Array.map (fun (sample : Transit.reading) -> sample.flux) (!observation).samples in
      let result = Photometry.observe !options ~flux:ideal in
      let rms = Printf.sprintf "%.1f ppm RMS" in
      set "transit-photometry-first-rms" (rms result.first_rms_ppm);
      set "transit-photometry-average-rms" (rms result.average_rms_ppm);
      set "transit-photometry-expected" (Printf.sprintf "%.1f ppm" result.expected_rms_ppm);
      let has_depths = Option.is_some result.depths in
      List.iter (fun id -> hide id (not has_depths))
        [ "transit-photometry-depth-key"; "transit-photometry-first-depth-row"
        ; "transit-photometry-average-depth-row"; "transit-photometry-ideal-row"
        ; "transit-photometry-depth-help" ];
      Option.iter (fun (depths : Photometry.depth_comparison) ->
        let depth (fit : Photometry.depth_fit) =
          Printf.sprintf "%.0f ± %.0f ppm" fit.depth_ppm fit.standard_error_ppm in
        set "transit-photometry-first-depth" (depth depths.first_depth);
        set "transit-photometry-average-depth" (depth depths.average_depth);
        set "transit-photometry-ideal-depth" (Printf.sprintf "%.0f ppm" (1e6 *. (!observation).depth))) result.depths;
      disable "transit-photometry-new" ((!options).noise_ppm = 0);
      Some (ideal, result)
    ) else None;
    redraw ()
  in
  let publish () =
    refresh ();
    on_change (if !active then Some !options else None)
  in
  let select_options () =
    match int_of_string_opt (get_select noise), int_of_string_opt (get_select visits) with
    | Some noise_ppm, Some visits ->
      Option.iter (fun config ->
        options := config;
        publish ()) (Photometry.make ~noise_ppm ~visits ~seed:(!options).seed)
    | _ -> ()
  in
  set_select noise (string_of_int (!options).noise_ppm);
  set_select visits (string_of_int (!options).visits);
  if !active then attribute panel "open" "";
  on panel (Dom_html.Event.make "toggle") (fun _ ->
    let opened = Js.to_bool (panel##hasAttribute (string "open")) in
    if opened <> !active then (
      active := opened;
      publish ()));
  List.iter (fun id -> on (select id) Dom_html.Event.change (fun _ -> select_options ())) [ noise; visits ];
  click "transit-photometry-new" (fun () ->
    options := Photometry.next_sample !options;
    publish ());
  on Dom_html.window Dom_html.Event.resize (fun _ -> redraw ());
  refresh ();
  fun updated ->
    observation := updated;
    refresh ()
