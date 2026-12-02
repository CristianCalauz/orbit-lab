open Js_of_ocaml
open Orbit

type view =
  { width : float
  ; height : float
  ; left : float
  ; ratio : float
  ; intervals : int
  ; time_span : float
  ; time_unit : string
  ; low : float
  ; high : float
  }

let top = 14.
let right view = view.width -. 16.
let bottom view = view.height -. 29.
let n = Js.number_of_float
let canvas id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.canvas |> Option.get
let cache = ref None
let reset () = cache := None
let observed_size = ref None

let observe_size refresh =
  Plot.observe_dimensions (canvas "telemetry-cursor") (fun size ->
    observed_size := Some size;
    refresh ())

let x view frame =
  view.left +. ((right view -. view.left) *. float_of_int frame /. float_of_int view.intervals)

let y view value =
  top +. ((bottom view -. top) *. (view.high -. value) /. (view.high -. view.low))

let dashed_column ctx view column =
  let dash = ref top in
  while !dash < bottom view do
    Plot.line ctx column !dash column (min (bottom view) (!dash +. 4.));
    dash := !dash +. 8.
  done

let prepare canvas view =
  let width = int_of_float (view.width *. view.ratio) and height = int_of_float (view.height *. view.ratio) in
  if canvas##.width <> width then canvas##.width := width;
  if canvas##.height <> height then canvas##.height := height;
  let ctx = canvas##getContext Dom_html._2d_ in
  ctx##setTransform (n view.ratio) (n 0.) (n 0.) (n view.ratio) (n 0.) (n 0.);
  ctx##clearRect (n 0.) (n 0.) (n view.width) (n view.height);
  ctx

let label ctx value x y =
  ctx##fillText (Js.string value) (n x) (n y)

let axis_labels low high =
  let step = (high -. low) /. 3. in
  let magnitude = max (abs_float low) (abs_float high) in
  let digits = max 3 (min 7 (2 + int_of_float (log10 (max 1. (magnitude /. step))))) in
  Array.init 4 (fun tick ->
    let value = low +. (float_of_int tick *. step) in
    value, Printf.sprintf "%.*g" digits value)

let encounter_bands ctx view (threshold, passes) =
  ctx##.fillStyle := Js.string "#75aeff26";
  List.iter (fun (pass : Telemetry.encounter) ->
    let left = max view.left (x view pass.first_frame -. 1.) in
    let right = min (right view) (x view pass.last_frame +. 1.) in
    ctx##fillRect (n left) (n top) (n (right -. left)) (n (bottom view -. top))) passes;
  Option.iter (fun threshold ->
    if threshold >= view.low && threshold <= view.high then (
      let row = y view threshold in
      ctx##.strokeStyle := Js.string "#75aeff";
      ctx##.lineWidth := n 1.;
      let column = ref view.left in
      while !column < right view do
        Plot.line ctx !column row (min (right view) (!column +. 5.)) row;
        column := !column +. 9.
      done))
    threshold

let background ctx view labels series impacts encounters maneuvers =
  Option.iter (encounter_bands ctx view) encounters;
  ctx##.font := Js.string Plot.label_font;
  ctx##.fillStyle := Js.string "#a6b6c6";
  ctx##.strokeStyle := Js.string "#283647";
  ctx##.lineWidth := n 1.;
  ctx##.textAlign := Js.string "right";
  Array.iter (fun (value, caption) ->
    let row = y view value in
    Plot.line ctx view.left row (right view) row;
    label ctx caption (view.left -. 8.) (row +. 4.)) labels;
  let divisions = if view.width >= 480. then 4 else 2 in
  for tick = 0 to divisions do
    let fraction = float_of_int tick /. float_of_int divisions in
    let column = view.left +. ((right view -. view.left) *. fraction) in
    Plot.line ctx column top column (bottom view);
    ctx##.textAlign := Js.string (if tick = 0 then "left" else if tick = divisions then "right" else "center");
    label ctx (Printf.sprintf "%.3g %s" (view.time_span *. fraction) view.time_unit) column (view.height -. 9.)
  done;
  ctx##.strokeStyle := Js.string "#b99360";
  let last_frame = ref (-1) in
  List.iter (fun (event : Replay.event) ->
    if event.frame <> !last_frame then (
      last_frame := event.frame;
      dashed_column ctx view (x view event.frame))) impacts;
  ctx##.strokeStyle := Js.string "#f2a9cc";
  List.iter (fun frame -> dashed_column ctx view (x view frame)) maneuvers;
  ctx##.strokeStyle := Js.string "#79f2c1";
  ctx##.lineWidth := n 1.75;
  ctx##beginPath;
  let connected = ref false in
  for frame = 0 to Telemetry.available series do
    match Telemetry.value series ~frame with
    | None -> connected := false
    | Some value ->
      let column = n (x view frame) and row = n (y view value) in
      if !connected then ctx##lineTo column row else ctx##moveTo column row;
      connected := true
  done;
  ctx##stroke

let bounds ~include_zero (points : Telemetry.bounds) =
  let low = points.lowest.value and high = points.highest.value in
  let low = if include_zero then min 0. low else low in
  let high = if include_zero then max 0. high else high in
  let midpoint = low +. ((high -. low) /. 2.) in
  let half = max 1e-12 (max ((high -. low) *. 0.56) (max (abs_float low) (abs_float high) *. 0.0005)) in
  let half = if low = 0. && high = 0. then 0.001 else half in
  (if include_zero then midpoint -. half else max 0. (midpoint -. half)), midpoint +. half

let draw ~timeline:(timeline : Scenario.timeline) ~time_unit:(scale, unit) ~include_zero ~impacts ~points ~series ~frame ~pinned ~encounters ~maneuvers =
  let trace = canvas "telemetry-trace" and cursor = canvas "telemetry-cursor" in
  let width, height = match !observed_size with Some size -> size | None -> Plot.dimensions cursor in
  let low, high = bounds ~include_zero points in
  let labels = axis_labels low high in
  let max_chars = Array.fold_left (fun count (_, caption) -> max count (String.length caption)) 0 labels in
  let left = max 62. (13. +. (7.5 *. float_of_int max_chars)) in
  if width > left +. 16. && height > top +. 29. then (
    let ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
    let view = { width; height; left; ratio; intervals = timeline.intervals; time_span = timeline.duration *. scale; time_unit = unit; low; high } in
    let ready = Telemetry.available series in
    let unchanged =
      match !cache with
      | Some (previous, frames, viewport, overlay, marker) ->
        previous == series && frames = ready && viewport = view && overlay == encounters && marker = maneuvers
      | None -> false
    in
    if not unchanged then (
      cache := Some (series, ready, view, encounters, maneuvers);
      background (prepare trace view) view labels series impacts encounters maneuvers);
    let ctx = prepare cursor view in
    let column = x view frame in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#aebed0";
    Plot.line ctx column top column (bottom view);
    Option.iter (fun frame ->
      let column = x view frame in
      ctx##.strokeStyle := Js.string "#b9a7ff";
      dashed_column ctx view column;
      Option.iter (fun value ->
        Plot.circle ctx column (y view value) 6.5;
        ctx##stroke) (Telemetry.value series ~frame)) pinned;
    Option.iter (fun value ->
      ctx##.fillStyle := Js.string "#79f2c1";
      Plot.circle ctx column (y view value) 4.;
      ctx##fill) (Telemetry.value series ~frame))

let frame_at (event : Dom_html.mouseEvent Js.t) =
  match !cache with
  | None -> None
  | Some (_, ready, view, _, _) ->
    let rect = (canvas "telemetry-cursor")##getBoundingClientRect in
    let column = Js.float_of_number event##.clientX -. Js.float_of_number rect##.left in
    let progress = max 0. (min 1. ((column -. view.left) /. (right view -. view.left))) in
    Some (min ready (int_of_float (Float.round (progress *. float_of_int view.intervals))))
