open Js_of_ocaml
open Orbit
open Browser

let distance_label au =
  let km = Materials.kilometers au in
  if km >= 1e6 then Printf.sprintf "%.3fM km" (km /. 1e6)
  else if km >= 1000. then Printf.sprintf "%.1fk km" (km /. 1000.)
  else if km >= 1. then Printf.sprintf "%.1f km" km
  else Printf.sprintf "%.0f m" (1000. *. km)

let start (setup : Accuracy.setup) =
  let selection = ref setup in
  let result = ref (Accuracy.compare setup) in
  let frame = ref (Option.value setup.frame ~default:(!result).coarse.peak_frame) in
  let playing = ref false and sharing = ref false in
  let render () =
    let render_run suffix (run : Accuracy.run) =
      set ("accuracy-current-" ^ suffix) (distance_label run.readings.(!frame).error);
      set ("accuracy-peak-" ^ suffix) (distance_label run.readings.(run.peak_frame).error);
      set ("accuracy-energy-" ^ suffix) (Printf.sprintf "%.3g%%" run.peak_energy_drift)
    in
    let coarse = (!result).coarse and fine = (!result).fine in
    render_run "coarse" coarse;
    render_run "fine" fine;
    let reduction = coarse.readings.(coarse.peak_frame).error /. fine.readings.(fine.peak_frame).error in
    set "accuracy-reduction" (Printf.sprintf "%.2f×" reduction);
    let count = Accuracy.steps (!selection).resolution in
    set "accuracy-coarse-label" (Printf.sprintf "%d steps" count);
    set "accuracy-fine-label" (Printf.sprintf "%d steps" (2 * count));
    let label = Printf.sprintf "%.1f days" (365.25 *. Accuracy.time !frame) in
    set "accuracy-time" label;
    attribute (get "accuracy-playhead") "aria-valuetext" label;
    attribute (get "accuracy-playhead") "style"
      (Printf.sprintf "--progress: %.4f%%" (100. *. float_of_int !frame /. float_of_int Accuracy.intervals));
    set_input "accuracy-playhead" (string_of_int !frame);
    set "accuracy-play" (if !playing then "Pause" else if !frame = Accuracy.intervals then "Play from start" else "Play");
    hide "accuracy-share-box" (not !sharing);
    attribute (get "accuracy-share") "aria-expanded" (string_of_bool !sharing);
    if !sharing then (
      let url = Share_link.absolute (Accuracy.query { !selection with frame = Some !frame }) in
      if Js.to_string (input "accuracy-url")##.value <> url then set "accuracy-share-status" "";
      set_input "accuracy-url" url);
    Accuracy_plot.orbit !result ~frame:!frame;
    Accuracy_plot.error_chart !result ~frame:!frame
  in
  let seek index =
    playing := false;
    frame := index;
    render ()
  in
  let recalculate () =
    match Accuracy.shape_of_key (get_select "accuracy-shape"), Accuracy.resolution_of_key (get_select "accuracy-steps") with
    | Some shape, Some resolution ->
      selection := { Accuracy.shape; resolution; frame = None };
      result := Accuracy.compare !selection;
      seek !frame
    | _ -> ()
  in
  hide "sandbox" true;
  hide "accuracy" false;
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "accuracy-nav") "aria-current" "page";
  set_select "accuracy-shape" (Accuracy.shape_key setup.shape);
  set_select "accuracy-steps" (string_of_int (Accuracy.steps setup.resolution));
  List.iter (fun id -> on (get id) Dom_html.Event.change (fun _ -> recalculate ())) [ "accuracy-shape"; "accuracy-steps" ];
  on (input "accuracy-playhead") Dom_html.Event.input (fun _ ->
    Option.iter seek (int_of_string_opt (Js.to_string (input "accuracy-playhead")##.value)));
  click "accuracy-start" (fun () -> seek 0);
  click "accuracy-peak" (fun () -> seek (!result).coarse.peak_frame);
  click "accuracy-end" (fun () -> seek Accuracy.intervals);
  click "accuracy-play" (fun () ->
    if !frame = Accuracy.intervals then frame := 0;
    playing := not !playing;
    render ());
  click "accuracy-share" (fun () ->
    playing := false;
    sharing := not !sharing;
    set "accuracy-share-status" "";
    render ());
  click "accuracy-copy" (Share_link.copy ~input_id:"accuracy-url" ~panel_id:"accuracy-share-box" ~status_id:"accuracy-share-status");
  on Dom_html.window Dom_html.Event.resize (fun _ -> render ());
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () ->
    if !playing then (
      incr frame;
      if !frame = Accuracy.intervals then playing := false;
      render ()))) (Js.number_of_float 33.));
  render ()
