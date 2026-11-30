open Js_of_ocaml
open Orbit
open Browser

type run = { plan : Transfer.plan; track : Replay.t; cancel : unit -> unit }

let days years = Printf.sprintf "%.1f d" (365.25 *. years)
let radius value = Printf.sprintf "%.5f AU" value
let km_s delta = Maneuver.speed_km_s { x = delta; y = 0. }
let burn delta = (if delta < 0. then "−" else "+") ^ Printf.sprintf "%.3f km/s" (km_s delta)

let start (setup : Transfer.setup) =
  let selection = ref setup in
  let frame = ref 0 and playing = ref false and sharing = ref false in
  let active = ref None and failed = ref false in
  let arrival = input "transfer-arrival" in
  let moments =
    [ "transfer-departure", Transfer.departure; "transfer-arrive", Transfer.arrival; "transfer-later", Transfer.later ]
  in
  let render_share () =
    hide "transfer-share-box" (not !sharing);
    attribute (get "transfer-share") "aria-expanded" (string_of_bool !sharing);
    if !sharing then (
      let url = Share_link.absolute (Transfer.query { !selection with frame = Some !frame }) in
      if Js.to_string (input "transfer-url")##.value <> url then set "transfer-share-status" "";
      set_input "transfer-url" url)
  in
  let render () =
    Option.iter (fun { plan; track; _ } ->
      let ready = Replay.complete track && not !failed in
      let circularize = (!selection).circularize in
      hide "transfer-progress" (ready || !failed);
      hide "transfer-error" (not !failed);
      hide "transfer-retry" (not !failed);
      if not ready then set "transfer-progress" (Printf.sprintf "Calculating trajectory · %d%% ready"
        (100 * Replay.available track / Transfer.intervals));
      List.iter (fun id -> disable id (not ready))
        ([ "transfer-playhead"; "transfer-play"; "transfer-share" ] @ List.map fst moments);
      set "transfer-first-delta" (burn plan.departure_delta);
      set "transfer-second-delta" (if circularize then burn plan.arrival_delta else "Off");
      let total = km_s plan.departure_delta +. (if circularize then km_s plan.arrival_delta else 0.) in
      set "transfer-total-delta" (Printf.sprintf "%.3f km/s" total);
      set "transfer-coast" (days plan.coast);
      let clock = days (Transfer.time plan !frame) in
      set "transfer-time" clock;
      set_input "transfer-playhead" (string_of_int !frame);
      let slider = get "transfer-playhead" in
      attribute slider "aria-valuetext" clock;
      attribute slider "style" (Printf.sprintf "--progress:%.4f%%"
        (100. *. float_of_int !frame /. float_of_int Transfer.intervals));
      set "transfer-play"
        (if !playing then "Pause" else if !frame = Transfer.intervals then "Play from start" else "Play");
      set "transfer-phase"
        (if !frame < Transfer.departure then "Parking orbit"
         else if !frame < Transfer.arrival then "Transfer coast"
         else if circularize then "Arrival orbit" else "Coasting past arrival");
      List.iter (fun (id, index) ->
        set (id ^ "-time") (days (Transfer.time plan index));
        attribute (get id) "aria-pressed" (string_of_bool (!frame = index))) moments;
      let current = Transfer.read track ~frame:!frame in
      set "transfer-radius" (Option.fold ~none:"—" ~some:(fun (m : Transfer.reading) -> radius m.radius) current);
      let eccentricity = Option.bind current (fun m -> m.Transfer.eccentricity) in
      set "transfer-eccentricity" (Option.fold ~none:"—" ~some:(Printf.sprintf "%.5g") eccentricity);
      let arrival_error = Option.map (fun (m : Transfer.reading) -> Materials.kilometers (m.radius -. plan.radius))
          (Transfer.read track ~frame:Transfer.arrival) in
      set "transfer-arrival-error" (Option.fold ~none:"—" ~some:(Printf.sprintf "%+.1f km") arrival_error);
      render_share ();
      Transfer_plot.draw plan track ~frame:!frame) !active
  in
  let seek index =
    playing := false;
    frame := index;
    render ()
  in
  let calculate (setup : Transfer.setup) =
    Option.iter (fun run -> run.cancel ()) !active;
    selection := setup;
    frame := 0;
    playing := false;
    sharing := false;
    failed := false;
    set_select "transfer-target" (Transfer.target_key setup.target);
    arrival##.checked := Js.bool setup.circularize;
    let plan = Transfer.plan setup in
    let { Scenario.duration; intervals; _ } = plan.timeline in
    let track = Replay.create ~maneuvers:plan.maneuvers ~duration ~intervals ~recipes:[] plan.initial in
    let cancel = Driver.start ~collision:Physics.Merge ~maneuvers:plan.maneuvers ~timeline:plan.timeline
      ~initial:plan.initial.bodies ~track
      ~receive:(fun start data impacts maneuvers ->
        if Replay.append ~maneuvers track ~start ~impacts data then (
          if Replay.complete track then frame := Option.value setup.frame ~default:Transfer.arrival;
          render ()))
      ~failed:(fun () -> failed := true; render ())
    in
    active := Some { plan; track; cancel };
    render ()
  in
  let change target circularize =
    let keep = if Option.fold ~none:false ~some:(fun run -> Replay.complete run.track) !active
      then Some !frame else (!selection).frame in
    calculate { Transfer.target = target; circularize; frame = keep }
  in
  hide "sandbox" true;
  hide "transfer" false;
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "transfer-nav") "aria-current" "page";
  attribute (get "transfer-playhead") "max" (string_of_int Transfer.intervals);
  List.iter (fun (id, index) -> click id (fun () -> seek index)) moments;
  on (select "transfer-target") Dom_html.Event.change (fun _ ->
    Option.iter (fun target -> change target (!selection).circularize)
      (Transfer.target_of_key (get_select "transfer-target")));
  on arrival Dom_html.Event.change (fun _ -> change (!selection).target (Js.to_bool arrival##.checked));
  let slider = input "transfer-playhead" in
  on slider Dom_html.Event.input (fun _ -> Option.iter seek (int_of_string_opt (Js.to_string slider##.value)));
  click "transfer-play" (fun () ->
    if !frame = Transfer.intervals then frame := 0;
    playing := not !playing;
    render ());
  click "transfer-retry" (fun () -> calculate !selection);
  click "transfer-share" (fun () ->
    playing := false;
    sharing := not !sharing;
    set "transfer-share-status" "";
    render ());
  click "transfer-copy" (Share_link.copy ~input_id:"transfer-url" ~panel_id:"transfer-share-box" ~status_id:"transfer-share-status");
  on Dom_html.window Dom_html.Event.resize (fun _ -> render ());
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () ->
    if !playing then (
      frame := min Transfer.intervals (!frame + 3);
      if !frame = Transfer.intervals then playing := false;
      render ()))) (Js.number_of_float 33.));
  calculate setup
