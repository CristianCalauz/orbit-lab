open Js_of_ocaml
open Orbit
open Browser

type runs = { reference : Replay.t; variant : Replay.t; cancel : unit -> unit }

let duration_label frame = Printf.sprintf "%.3f yr" (Comparison.time frame)
let distance_label value = numeric value ^ " AU"
let link id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.a |> Option.get

let absolute_link query =
  let href = Js.to_string Dom_html.window##.location##.href in
  let base = String.split_on_char '#' href |> List.hd |> String.split_on_char '?' |> List.hd in
  base ^ query

let copy_url () =
  let field = input "compare-url" in
  let value = field##.value in
  let current () =
    Js.to_string field##.value = Js.to_string value
    && not (Js.Opt.test ((get "compare-share-box")##getAttribute (string "hidden")))
  in
  let manual () =
    if current () then (
      field##focus;
      field##select;
      set "compare-share-status" "The link is selected. Use your device’s copy command.")
  in
  try
    let navigator = Js.Unsafe.get Dom_html.window "navigator" in
    let clipboard = Js.Unsafe.get navigator "clipboard" in
    let promise = Js.Unsafe.meth_call clipboard "writeText" [| Js.Unsafe.inject value |] in
    ignore (Js.Unsafe.meth_call promise "then"
      [| Js.Unsafe.inject (Js.wrap_callback (fun () -> if current () then set "compare-share-status" "Link copied."))
       ; Js.Unsafe.inject (Js.wrap_callback (fun _ -> manual ())) |])
  with _ -> manual ()

let start (setup : Comparison.setup) =
  let intervals = Comparison.timeline.intervals in
  let selection = ref setup in
  let frame = ref 0 and playing = ref false in
  let active = ref None and key_moments = ref None and failed = ref false in
  let sharing = ref false in
  let render_share () =
    hide "compare-share-box" (not !sharing);
    attribute (get "compare-share") "aria-expanded" (string_of_bool !sharing);
    if !sharing then (
      let url = absolute_link (Comparison.query { !selection with frame = Some !frame }) in
      if Js.to_string (input "compare-url")##.value <> url then set "compare-share-status" "";
      set_input "compare-url" url)
  in
  let events moments =
    let at_time =
      if !frame = 0 then "compare-event-start"
      else if !frame = moments.Comparison.closest_pass then "compare-event-pass"
      else if !frame = moments.widest_gap then "compare-event-gap"
      else ""
    in
    List.iter
      (fun (id, index) ->
        let target = link id in
        target##.href := string (Comparison.query { !selection with frame = Some index });
        if id = at_time then attribute target "aria-current" "time"
        else target##removeAttribute (string "aria-current"))
      [ "compare-event-start", 0; "compare-event-pass", moments.Comparison.closest_pass; "compare-event-gap", moments.widest_gap ];
    set "compare-pass-time" (duration_label moments.closest_pass);
    set "compare-gap-time" (duration_label moments.widest_gap)
  in
  let render () =
    let ready = Option.is_some !key_moments in
    hide "compare-progress" (ready || !failed);
    hide "compare-error" (not !failed);
    hide "compare-retry" (not !failed);
    hide "compare-events" (not ready);
    List.iter (fun id -> disable id (not ready)) [ "compare-playhead"; "compare-play"; "compare-reset"; "compare-share" ];
    let time = duration_label !frame in
    set "compare-time" time;
    attribute (get "compare-playhead") "aria-valuetext" time;
    attribute (get "compare-playhead") "style" (Printf.sprintf "--progress:%.4f%%" (100. *. float_of_int !frame /. float_of_int intervals));
    set_input "compare-playhead" (string_of_int !frame);
    set "compare-play" (if !playing then "Pause" else if !frame = intervals then "Play from start" else "Play");
    let measure = Option.bind !active (fun runs -> Comparison.measure ~reference:runs.reference ~variant:runs.variant !frame) in
    let show id compute = set id (Option.fold ~none:"—" ~some:(fun value -> distance_label (compute value)) measure) in
    show "compare-gap" (fun m -> m.path_gap);
    show "compare-reference-distance" (fun m -> m.reference_distance);
    show "compare-variant-distance" (fun m -> m.variant_distance);
    show "compare-pass-distance" (fun m -> m.variant_pass);
    render_share ();
    Option.iter events !key_moments;
    Option.iter (fun runs ->
      let progress = min (Replay.available runs.reference) (Replay.available runs.variant) in
      if not ready then set "compare-progress" (Printf.sprintf "Calculating both runs · %d%% ready" (100 * progress / intervals));
      let extent = Option.fold ~none:1.24 ~some:(fun m -> m.Comparison.extent) !key_moments in
      Compare_plot.draw ~reference:runs.reference ~variant:runs.variant ~extent ~frame:!frame)
      !active
  in
  let seek index =
    playing := false;
    frame := index;
    render ()
  in
  let calculate (setup : Comparison.setup) =
    Option.iter (fun runs -> runs.cancel ()) !active;
    selection := setup;
    playing := false;
    sharing := false;
    failed := false;
    key_moments := None;
    frame := 0;
    set_select "compare-mass" (string_of_int (Comparison.factor setup.multiplier));
    let reference_bodies, reference = Comparison.start One in
    let variant_bodies, variant = Comparison.start setup.multiplier in
    let received () =
      if Replay.complete reference && Replay.complete variant then (
        let moments = Comparison.moments ~reference ~variant in
        key_moments := Some moments;
        frame := Option.value setup.frame ~default:moments.closest_pass);
      render ()
    in
    let on_error () =
      Option.iter (fun runs -> runs.cancel ()) !active;
      failed := true;
      set "compare-error" "The comparison calculation stopped. Retry to run both setups again.";
      render ()
    in
    let run bodies track =
      Driver.start ~timeline:Comparison.timeline ~initial:bodies ~track
        ~receive:(fun start buffer impacts -> if Replay.append track ~start ~impacts buffer then received ())
        ~failed:on_error
    in
    let stop_reference = run reference_bodies reference and stop_variant = run variant_bodies variant in
    active := Some { reference; variant; cancel = (fun () -> stop_reference (); stop_variant ()) };
    render ()
  in
  hide "sandbox" true;
  hide "comparison" false;
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "comparison-nav") "aria-current" "page";
  on (select "compare-mass") Dom_html.Event.change
    (fun _ -> Option.iter (fun multiplier ->
      let keep = if Option.is_some !key_moments then Some !frame else (!selection).frame in
      calculate { multiplier; frame = keep }) (Comparison.multiplier (get_select "compare-mass")));
  click "compare-retry" (fun () -> calculate !selection);
  click "compare-reset" (fun () -> seek 0);
  click "compare-play" (fun () ->
    if !frame = intervals then frame := 0;
    playing := not !playing;
    render ());
  click "compare-share" (fun () ->
    playing := false;
    sharing := not !sharing;
    set "compare-share-status" "";
    render_share ();
    set "compare-play" (if !frame = intervals then "Play from start" else "Play"));
  click "compare-copy" copy_url;
  on (input "compare-playhead") Dom_html.Event.input (fun _ ->
    Option.iter seek (int_of_string_opt (Js.to_string (input "compare-playhead")##.value)));
  List.iter (fun (id, index) ->
    on (link id) Dom_html.Event.click (fun event ->
      if not (Js.to_bool event##.ctrlKey || Js.to_bool event##.metaKey
              || Js.to_bool event##.shiftKey || Js.to_bool event##.altKey) then
        Option.iter (fun moments -> Dom.preventDefault event; seek (index moments)) !key_moments))
    [ "compare-event-start", (fun _ -> 0)
    ; "compare-event-pass", (fun m -> m.Comparison.closest_pass)
    ; "compare-event-gap", (fun m -> m.Comparison.widest_gap) ];
  on Dom_html.window Dom_html.Event.resize (fun _ -> render ());
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () ->
    if !playing then (
      frame := min intervals (!frame + 2);
      if !frame = intervals then playing := false;
      render ()))) (Js.number_of_float 33.));
  calculate setup
