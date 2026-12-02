open Js_of_ocaml
open Orbit
open Browser

let distance value = Printf.sprintf "%.6g AU" value

type kind = Distance | Roche

let row ~seek ~kind model track series (pass : Telemetry.encounter) =
  let item = Dom_html.createLi document in
  let detail = Dom_html.createDiv document in
  let heading = document##createElement (string "strong") in
  let window = Dom_html.createP document in
  let speed = Dom_html.createP document in
  let button = Dom_html.createButton document in
  let at frame = time model (Replay.time_at track frame) in
  let boundary frame before =
    match kind with
    | Distance -> at frame
    | Roche ->
      Option.fold ~none:(at frame) ~some:(fun crossing -> "≈" ^ time model crossing)
        (Telemetry.crossing_time series ~before ~threshold:1.)
  in
  let range =
    let entry = boundary pass.first_frame (pass.first_frame - 1) in
    let exit = boundary pass.last_frame pass.last_frame in
    if pass.first_frame = pass.last_frame && entry = exit then entry else entry ^ " to " ^ exit
  in
  let start =
    if pass.first_frame = 0 then "Starts inside"
    else if Telemetry.value series ~frame:(pass.first_frame - 1) = None then "First shared frame"
    else ""
  in
  let finish =
    if pass.last_frame = Telemetry.available series then
      if Replay.complete track then "Ends inside" else "Still inside at latest frame"
    else if Telemetry.value series ~frame:(pass.last_frame + 1) = None then "Pair disappears"
    else ""
  in
  text heading (match kind with
    | Distance -> distance pass.closest.value
    | Roche -> Printf.sprintf "%.4g× Roche distance" pass.closest.value);
  text window (String.concat " · " (List.filter ((<>) "") [ range; start; finish ]));
  text speed (Option.fold ~none:"Relative speed unavailable"
    ~some:(Printf.sprintf "%.6g AU/yr relative speed") pass.relative_speed);
  attribute window "class" "field-note";
  attribute speed "class" "field-note";
  add detail heading;
  add detail window;
  add detail speed;
  attribute button "type" "button";
  attribute button "class" "button small encounter-jump";
  text button ("Jump to " ^ at pass.closest.frame);
  attribute button "aria-label" (Printf.sprintf "Jump to closest approach at %s, frame %d"
    (at pass.closest.frame) pass.closest.frame);
  on button Dom_html.Event.click (fun _ -> seek pass.closest.frame);
  add item detail;
  add item button;
  item

let create ~seek ~kind =
  let panel_id, list_id, status_id, field =
    match kind with
    | Distance -> "telemetry-encounters", "telemetry-encounter-list", "telemetry-encounter-status",
      Some (input "telemetry-encounter-distance")
    | Roche -> "telemetry-roche-passes", "telemetry-roche-list", "telemetry-roche-pass-status", None
  in
  let list = get list_id in
  let cache = ref None in
  let threshold () =
    match field with
    | None -> Some 1.
    | Some field ->
      match float_of_string_opt (Js.to_string field##.value) with
      | Some value when Float.is_finite value && value > 0. -> Some value
      | _ -> None
  in
  fun model source ->
    hide panel_id (Option.is_none source);
    match source with
    | Some (track, read_series) when details_open panel_id ->
      let series = read_series () in
      Telemetry.refresh series;
      let frames = Telemetry.available series in
      let limit = threshold () in
      (match !cache with
       | Some (previous, ready, within, overlay) when previous == series && ready = frames && within = limit -> overlay
       | _ ->
         let passes = Option.fold ~none:[] ~some:(fun within -> Telemetry.encounters series ~within) limit in
         let empty =
           match kind with
           | Distance ->
             if Replay.complete track then "These bodies share no saved frames." else "Waiting for the first shared frame."
           | Roche ->
             if Replay.complete track then
               "A fluid estimate needs shared, non-overlapping frames and a reference at least ten times heavier."
             else "Waiting for shared frames with a fluid Roche estimate."
         in
         let status =
           match limit, List.length passes with
           | None, _ -> "Enter a distance greater than zero."
           | Some _, 0 when Telemetry.bounds series = None -> empty
           | Some _, 0 when kind = Roche -> "No saved passes at or inside the fluid Roche distance."
           | Some _, 0 -> "No saved passes within this distance."
           | Some _, 1 -> "1 pass in the saved frames"
           | Some _, count -> Printf.sprintf "%d passes in the saved frames" count
         in
         Option.iter (fun field -> attribute field "aria-invalid" (string_of_bool (Option.is_none limit))) field;
         set status_id status;
         hide list_id (passes = []);
         text list "";
         List.iter (fun pass -> add list (row ~seek ~kind model track series pass)) passes;
         let overlay = Option.map (fun within -> (if kind = Distance then Some within else None), passes) limit in
         cache := Some (series, frames, limit, overlay);
         overlay)
    | _ ->
      cache := None;
      None
