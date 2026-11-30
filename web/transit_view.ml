open Js_of_ocaml
open Orbit
open Browser

let time frame =
  let elapsed = Transit.hours frame in
  if elapsed = 0. then "0.00 h" else Printf.sprintf "%+.2f h" elapsed

let start (setup : Transit.setup) =
  let trajectory = Transit.trajectory () in
  let selection = ref setup in
  let result = ref (Transit.observe trajectory setup) in
  let frame = ref (Option.value setup.frame ~default:Transit.midpoint) in
  let playing = ref false and sharing = ref false in
  let moments : (string * (Transit.moments -> int)) list =
    [ "transit-ingress", (fun m -> m.ingress)
    ; "transit-deepest", (fun m -> m.deepest)
    ; "transit-egress", (fun m -> m.egress) ]
  in
  let render () =
    let observation = !result in
    let current = observation.samples.(!frame) in
    let brightness = (!selection).brightness in
    let compare_uniform = brightness = Transit.Limb_darkening in
    let clock = time !frame in
    set "transit-time" clock;
    set "transit-flux" (Printf.sprintf "%.3f%%" (100. *. current.flux));
    set "transit-depth" (Printf.sprintf "%.3f%%" (100. *. observation.depth));
    hide "transit-uniform-reading" (not compare_uniform);
    hide "transit-comparison-key" (not compare_uniform);
    set "transit-uniform-depth" (Printf.sprintf "%.3f%%" (100. *. observation.uniform_depth));
    set "transit-model-description"
      (if compare_uniform then
         "The star’s edge is 40% as bright as its centre in this model. Both curves use the same planet radius, orbit, and viewing angle."
       else
         "The star has uniform brightness. The planet blocks light where the two discs overlap. Its mass and circular orbit at 0.05 AU stay fixed as you change its radius.");
    set "transit-kind" (match observation.kind with Full -> "Full transit" | Grazing -> "Grazing transit" | Miss -> "No transit");
    set "transit-duration"
      (Option.fold ~none:"—" ~some:(fun (m : Transit.moments) -> Printf.sprintf "%.2f h" m.duration_hours) observation.moments);
    set_input "transit-playhead" (string_of_int !frame);
    attribute (get "transit-playhead") "aria-valuetext" clock;
    attribute (get "transit-playhead") "style" (Printf.sprintf "--progress:%.4f%%"
      (100. *. float_of_int !frame /. float_of_int Transit.intervals));
    set "transit-play" (if !playing then "Pause" else if !frame = Transit.intervals then "Play from start" else "Play");
    List.iter (fun (id, pick) ->
      let index = Option.map pick observation.moments in
      disable id (Option.is_none index);
      set (id ^ "-time") (Option.fold ~none:"—" ~some:time index)) moments;
    hide "transit-share-box" (not !sharing);
    attribute (get "transit-share") "aria-expanded" (string_of_bool !sharing);
    if !sharing then (
      let url = Share_link.absolute (Transit.query { !selection with frame = Some !frame }) in
      if Js.to_string (input "transit-url")##.value <> url then set "transit-share-status" "";
      set_input "transit-url" url);
    Transit_plot.sky (!selection).radius brightness observation ~frame:!frame;
    Transit_plot.curve observation ~compare_uniform ~frame:!frame
  in
  let seek index =
    playing := false;
    frame := index;
    render ()
  in
  let change setup =
    selection := setup;
    result := Transit.observe trajectory setup;
    seek !frame
  in
  hide "sandbox" true;
  hide "transit" false;
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "transit-nav") "aria-current" "page";
  attribute (get "transit-playhead") "max" (string_of_int Transit.intervals);
  set_select "transit-radius" (Transit.radius_key setup.radius);
  set_select "transit-tilt" (Transit.tilt_key setup.tilt);
  set_select "transit-brightness" (Transit.brightness_key setup.brightness);
  on (select "transit-radius") Dom_html.Event.change (fun _ ->
    Option.iter (fun radius -> change { !selection with radius }) (Transit.radius_of_key (get_select "transit-radius")));
  on (select "transit-tilt") Dom_html.Event.change (fun _ ->
    Option.iter (fun tilt -> change { !selection with tilt }) (Transit.tilt_of_key (get_select "transit-tilt")));
  on (select "transit-brightness") Dom_html.Event.change (fun _ ->
    Option.iter (fun brightness -> change { !selection with brightness })
      (Transit.brightness_of_key (get_select "transit-brightness")));
  let slider = input "transit-playhead" in
  on slider Dom_html.Event.input (fun _ -> Option.iter seek (int_of_string_opt (Js.to_string slider##.value)));
  on (get "transit-curve") Dom_html.Event.click (fun event -> seek (Transit_plot.select_frame event));
  List.iter (fun (id, pick) -> click id (fun () -> Option.iter (fun m -> seek (pick m)) (!result).moments)) moments;
  click "transit-restart" (fun () -> seek 0);
  click "transit-play" (fun () ->
    if !frame = Transit.intervals then frame := 0;
    playing := not !playing;
    render ());
  click "transit-share" (fun () ->
    playing := false;
    sharing := not !sharing;
    set "transit-share-status" "";
    render ());
  click "transit-copy" (Share_link.copy ~input_id:"transit-url" ~panel_id:"transit-share-box" ~status_id:"transit-share-status");
  on Dom_html.window Dom_html.Event.resize (fun _ -> render ());
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () ->
    if !playing then (
      frame := min Transit.intervals (!frame + 3);
      if !frame = Transit.intervals then playing := false;
      render ()))) (Js.number_of_float 33.));
  render ()
