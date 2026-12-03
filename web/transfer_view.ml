open Js_of_ocaml
open Orbit
open Browser

type run = { plan : Transfer.plan; track : Replay.t; cancel : unit -> unit }

let days years = Printf.sprintf "%.1f d" (365.25 *. years)
let radius value = Printf.sprintf "%.5f AU" value
let km_s delta = Maneuver.speed_km_s { x = delta; y = 0. }
let burn delta = (if delta < 0. then "−" else "+") ^ Printf.sprintf "%.3f km/s" (km_s delta)
let eccentricity = Printf.sprintf "%.5g"

let measurement id format value =
  set id (Option.fold ~none:"—" ~some:format value)

let orbit_readings source (orbit : Orbit_estimate.t option) =
  let au = Printf.sprintf "%.5f" in
  measurement ("transfer-" ^ source ^ "-periapsis") au
    (Option.bind orbit (fun orbit -> orbit.periapsis));
  measurement ("transfer-" ^ source ^ "-apoapsis") au
    (Option.bind orbit (fun orbit -> orbit.apoapsis));
  measurement ("transfer-" ^ source ^ "-eccentricity") eccentricity
    (Option.bind orbit (fun orbit -> orbit.eccentricity))

let start (setup : Transfer.setup) =
  let selection = ref setup in
  let frame = ref 0 and playing = ref false and sharing = ref false in
  let active = ref None and failed = ref false in
  let amount = input "transfer-arrival-amount" in
  let show_amount value =
    let text = value ^ "%" in
    set "transfer-arrival-percent" text;
    attribute amount "aria-valuetext" (text ^ " of the circularizing burn")
  in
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
      let arrival_burn = (!selection).arrival_burn in
      let applied = arrival_burn <> Transfer.skip_burn in
      let draw_forecast = arrival_burn <> Transfer.nominal_burn in
      hide "transfer-progress" (ready || !failed);
      hide "transfer-error" (not !failed);
      hide "transfer-retry" (not !failed);
      if not ready then set "transfer-progress" (Printf.sprintf "Calculating trajectory · %d%% ready"
        (100 * Replay.available track / Transfer.intervals));
      List.iter (fun id -> disable id (not ready))
        ([ "transfer-playhead"; "transfer-play"; "transfer-share" ] @ List.map fst moments);
      set "transfer-first-delta" (burn plan.departure_delta);
      set "transfer-second-delta" (if applied then burn plan.arrival_delta else "Off");
      let total = km_s plan.departure_delta +. km_s plan.arrival_delta in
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
         else if applied then "Arrival orbit" else "Coasting past arrival");
      List.iter (fun (id, index) ->
        set (id ^ "-time") (days (Transfer.time plan index));
        attribute (get id) "aria-pressed" (string_of_bool (!frame = index))) moments;
      let current = Transfer.read track ~frame:!frame in
      measurement "transfer-radius" radius (Option.map (fun m -> m.Transfer.radius) current);
      let orbit = Option.bind current (fun m -> m.Transfer.orbit) in
      measurement "transfer-eccentricity" eccentricity (Option.bind orbit (fun orbit -> orbit.eccentricity));
      let arrival = Transfer.read track ~frame:Transfer.arrival in
      orbit_readings "forecast" plan.forecast;
      orbit_readings "replay" (Option.bind arrival (fun m -> m.Transfer.orbit));
      measurement "transfer-arrival-error" (Printf.sprintf "%+.1f km")
        (Option.map (fun (m : Transfer.reading) -> Materials.kilometers (m.radius -. plan.radius)) arrival);
      hide "transfer-forecast-key" (not draw_forecast);
      render_share ();
      Transfer_plot.draw plan track ~draw_forecast ~frame:!frame) !active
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
    let value = string_of_int (Transfer.percent setup.arrival_burn) in
    set_input "transfer-arrival-amount" value;
    show_amount value;
    List.iter (fun (id, burn) -> attribute (get id) "aria-pressed" (string_of_bool (setup.arrival_burn = burn)))
      [ "transfer-skip-burn", Transfer.skip_burn; "transfer-nominal-burn", Transfer.nominal_burn ];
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
  let change target arrival_burn =
    if target <> (!selection).target || arrival_burn <> (!selection).arrival_burn then (
      let keep = if Option.fold ~none:false ~some:(fun run -> Replay.complete run.track) !active
        then Some !frame else (!selection).frame in
      calculate { Transfer.target = target; arrival_burn; frame = keep })
  in
  hide "sandbox" true;
  hide "transfer" false;
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "transfer-nav") "aria-current" "page";
  attribute (get "transfer-playhead") "max" (string_of_int Transfer.intervals);
  attribute amount "max" (string_of_int Transfer.max_burn_percent);
  List.iter (fun (id, index) -> click id (fun () -> seek index)) moments;
  on (select "transfer-target") Dom_html.Event.change (fun _ ->
    Option.iter (fun target -> change target (!selection).arrival_burn)
      (Transfer.target_of_key (get_select "transfer-target")));
  on amount Dom_html.Event.input (fun _ -> show_amount (Js.to_string amount##.value));
  on amount Dom_html.Event.change (fun _ ->
    Option.iter (change (!selection).target)
      (Option.bind (int_of_string_opt (Js.to_string amount##.value)) Transfer.burn_percent));
  click "transfer-skip-burn" (fun () -> change (!selection).target Transfer.skip_burn);
  click "transfer-nominal-burn" (fun () -> change (!selection).target Transfer.nominal_burn);
  let slider = input "transfer-playhead" in
  on slider Dom_html.Event.input (fun _ -> Option.iter seek (int_of_string_opt (Js.to_string slider##.value)));
  click "transfer-play" (fun () ->
    if !frame = Transfer.intervals then frame := 0;
    playing := not !playing;
    render ());
  click "transfer-retry" (fun () ->
    calculate !selection;
    (get "transfer-transport")##focus);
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
