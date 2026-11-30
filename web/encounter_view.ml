open Js_of_ocaml
open Orbit
open Browser

let distance value = Printf.sprintf "%.6g AU" value

let row ~seek model track series (pass : Telemetry.encounter) =
  let item = Dom_html.createLi document in
  let detail = Dom_html.createDiv document in
  let heading = document##createElement (string "strong") in
  let window = Dom_html.createP document in
  let speed = Dom_html.createP document in
  let button = Dom_html.createButton document in
  let at frame = time model (Replay.time_at track frame) in
  let range =
    if pass.first_frame = pass.last_frame then at pass.first_frame
    else at pass.first_frame ^ " to " ^ at pass.last_frame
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
  text heading (distance pass.closest.value);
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

let create ~seek =
  let panel = get "telemetry-encounters" in
  let list = get "telemetry-encounter-list" in
  let field = input "telemetry-encounter-distance" in
  let cache = ref None in
  let threshold () =
    let value = Js.to_string field##.value in
    match float_of_string_opt value with
    | Some value when Float.is_finite value && value > 0. -> Some value
    | _ -> None
  in
  fun model source ->
    hide "telemetry-encounters" (Option.is_none source);
    match source with
    | Some (track, series) when Js.to_bool (panel##hasAttribute (string "open")) ->
      let frames = Telemetry.available series in
      let limit = threshold () in
      (match !cache with
       | Some (previous, ready, within, overlay) when previous == series && ready = frames && within = limit -> overlay
       | _ ->
         let passes = Option.fold ~none:[] ~some:(fun within -> Telemetry.encounters series ~within) limit in
         let status =
           match limit, List.length passes with
           | None, _ -> "Enter a distance greater than zero."
           | Some _, 0 when Telemetry.bounds series = None ->
             if Replay.complete track then "These bodies share no saved frames." else "Waiting for the first shared frame."
           | Some _, 0 -> "No saved passes within this distance."
           | Some _, 1 -> "1 pass in the saved frames"
           | Some _, count -> Printf.sprintf "%d passes in the saved frames" count
         in
         attribute field "aria-invalid" (string_of_bool (Option.is_none limit));
         set "telemetry-encounter-status" status;
         hide "telemetry-encounter-list" (passes = []);
         text list "";
         List.iter (fun pass -> add list (row ~seek model track series pass)) passes;
         let overlay = Option.map (fun within -> within, passes) limit in
         cache := Some (series, frames, limit, overlay);
         overlay)
    | _ ->
      cache := None;
      None
