open Js_of_ocaml
open Orbit

type latitude_sweep = { radius_ratio : float; equator : float; pole : float; magnitude : float }

let last_view = ref None
let last_profile = ref None
let last_latitude_profile = ref None
let last_inclination_marker = ref None
let n = Js.number_of_float
let probe_radius = 30.
let canvas () = Dom_html.getElementById_coerce "interior-canvas" Dom_html.CoerceTo.canvas |> Option.get

(* The meridional dipole field lines obey r = L sin²(theta). Their shape
   is fixed in the cutaway, and the opposite side mirrors these offsets. *)
let dipole_curves = lazy (
  List.map (fun scale ->
    let extent = probe_radius *. scale in
    let start = asin (sqrt (probe_radius /. extent)) in
    Array.init 61 (fun step ->
      let theta = start +. (Float.pi -. (2. *. start)) *. float_of_int step /. 60. in
      let sine = sin theta in
      let r = extent *. sine *. sine in
      r *. sine, r *. cos theta))
    [ 1.45; 2.1; 2.8; 3.6 ])

let probe_at canvas ~client_x ~client_y =
  let rect = canvas##getBoundingClientRect in
  let width = Js.float_of_number rect##.width and height = Js.float_of_number rect##.height in
  if width <= 0. || height <= 0. then None
  else
    let x = ((client_x -. Js.float_of_number rect##.left) /. width -. 0.5) *. float_of_int canvas##.width in
    let y = (0.5 -. (client_y -. Js.float_of_number rect##.top) /. height) *. float_of_int canvas##.height in
    if x = 0. && y = 0. then None
    else
      let radius_ratio = Float.hypot x y /. probe_radius in
      let latitude_degrees = atan2 y (abs_float x) *. 180. /. Float.pi in
      Some (radius_ratio, latitude_degrees, x < 0.)

let draw ~layers ~probe ~left ~direction =
  let view = Some (layers, probe, left, direction) in
  if !last_view <> view then (
    last_view := view;
    let canvas = canvas () in
    let height = if Option.is_some probe then 264 else 160 in
    if canvas##.height <> height then canvas##.height := height;
    let ctx = canvas##getContext Dom_html._2d_ in
    let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
    let cx = width /. 2. and cy = height /. 2. in
    let radius = if Option.is_some probe then probe_radius else 57. in
    let disc size color edge =
      ctx##beginPath;
      ctx##arc (n cx) (n cy) (n size) (n 0.) (n (2. *. Float.pi)) Js._false;
      ctx##.fillStyle := Js.string color;
      ctx##.strokeStyle := Js.string edge;
      ctx##fill;
      ctx##stroke
    in
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    ctx##.lineWidth := n 1.3;
    disc radius (if Option.is_some layers then "#427f81" else "#253b50") "#8ebcc9";
    Option.iter
      (fun layers -> disc (radius *. Materials.core_radius_fraction layers) "#e3ad64" "#f9d08e")
      layers;
    Option.iter (fun (ratio, latitude_degrees) ->
      ctx##.strokeStyle := Js.string "#31485b";
      ctx##beginPath;
      ctx##moveTo (n cx) (n (cy -. 4. *. radius));
      ctx##lineTo (n cx) (n (cy -. radius));
      ctx##moveTo (n cx) (n (cy +. radius));
      ctx##lineTo (n cx) (n (cy +. 4. *. radius));
      ctx##stroke;
      let trace side offsets =
        ctx##beginPath;
        let x, y = offsets.(0) in
        ctx##moveTo (n (cx +. side *. x)) (n (cy -. y));
        for step = 1 to Array.length offsets - 1 do
          let x, y = offsets.(step) in
          ctx##lineTo (n (cx +. side *. x)) (n (cy -. y))
        done;
        ctx##stroke
      in
      ctx##.strokeStyle := Js.string "#93d0ff";
      List.iter (fun offsets -> trace 1. offsets; trace (-1.) offsets) (Lazy.force dipole_curves);
      let angle = latitude_degrees *. Float.pi /. 180. in
      let side = if left then -1. else 1. in
      let dx = side *. radius *. cos angle and dy = -.radius *. sin angle in
      let x = cx +. dx *. ratio and y = cy +. dy *. ratio in
      ctx##.strokeStyle := Js.string "#79f2c1";
      ctx##.globalAlpha := n 0.5;
      ctx##beginPath;
      ctx##moveTo (n (cx +. dx)) (n (cy +. dy));
      ctx##lineTo (n x) (n y);
      ctx##stroke;
      ctx##.globalAlpha := n 1.;
      ctx##.fillStyle := Js.string "#79f2c1";
      ctx##.strokeStyle := Js.string "#0d1722";
      ctx##beginPath;
      ctx##arc (n x) (n y) (n 4.) (n 0.) (n (2. *. Float.pi)) Js._false;
      ctx##fill;
      ctx##stroke;
      Option.iter (fun (dx, up) ->
        let dx = side *. dx and dy = -.up in
        let tip_x = x +. 10. *. dx and tip_y = y +. 10. *. dy in
        let head_x = tip_x -. 5. *. dx and head_y = tip_y -. 5. *. dy in
        ctx##.strokeStyle := Js.string "#edf2f7";
        ctx##.lineWidth := n 1.75;
        ctx##beginPath;
        ctx##moveTo (n (x -. 10. *. dx)) (n (y -. 10. *. dy));
        ctx##lineTo (n tip_x) (n tip_y);
        ctx##moveTo (n (head_x -. 3. *. dy)) (n (head_y +. 3. *. dx));
        ctx##lineTo (n tip_x) (n tip_y);
        ctx##lineTo (n (head_x +. 3. *. dy)) (n (head_y -. 3. *. dx));
        ctx##stroke) direction) probe)

let draw_field_chart ~canvas_id ~x_ticks ~y_ticks ~points ~marker ~reference =
  let canvas = Dom_html.getElementById_coerce canvas_id Dom_html.CoerceTo.canvas |> Option.get in
  let ctx = canvas##getContext Dom_html._2d_ in
  let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
  let left = 86. and top = 14. in
  let right = width -. 17. and bottom = height -. 25. in
  let x fraction = left +. (right -. left) *. fraction in
  let y fraction = top +. (bottom -. top) *. fraction in
  let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
  ctx##clearRect (n 0.) (n 0.) (n width) (n height);
  ctx##.font := Js.string Plot.label_font;
  ctx##.fillStyle := Js.string "#afc0ce";
  ctx##.strokeStyle := Js.string "#31485b";
  ctx##.lineWidth := n 1.;
  ctx##.textAlign := Js.string "right";
  List.iter (fun (fraction, caption) ->
    let row = y fraction in
    Plot.line ctx left row right row;
    label caption (left -. 8.) (row +. 4.))
    y_ticks;
  ctx##.textAlign := Js.string "center";
  List.iter (fun (fraction, caption) ->
    let column = x fraction in
    Plot.line ctx column top column bottom;
    label caption column (height -. 6.))
    x_ticks;
  let draw_curve color points =
    ctx##.strokeStyle := Js.string color;
    ctx##.lineWidth := n 2.;
    Plot.stroke_points ctx (fun add ->
      List.iter (fun (column, row) -> add (Some (x column, y row))) points)
  in
  let draw_marker color (probe_x, probe_y) =
    ctx##.fillStyle := Js.string color;
    ctx##.strokeStyle := Js.string "#0d1722";
    ctx##.lineWidth := n 1.3;
    Plot.circle ctx (x probe_x) (y probe_y) 4.5;
    ctx##fill;
    ctx##stroke
  in
  Option.iter (fun (points, marker) ->
    Plot.set_dash ctx [| 4.; 3. |];
    draw_curve "#ffd27f" points;
    Plot.set_dash ctx [||];
    draw_marker "#ffd27f" marker)
    reference;
  draw_curve "#93d0ff" points;
  Option.iter (draw_marker "#79f2c1") marker

let strength_labels ticks =
  List.map (fun (fraction, value) -> fraction, Printf.sprintf "%.4g" value) ticks

let draw_profile ~radius_ratio ~surface ~middle ~outer =
  let view = Some (radius_ratio, surface, middle, outer) in
  if !last_profile <> view then (
    last_profile := view;
    let x ratio = (ratio -. 1.) /. 3. in
    (* Dipole strength falls as r^-3, so its logarithmic scale is proportional to log radius. *)
    let y ratio = log ratio /. log 4. in
    let point ratio = x ratio, y ratio in
    let x_ticks = List.map (fun tick -> x (float_of_int tick), string_of_int tick) [ 1; 2; 3; 4 ] in
    let strength_ticks = [ y 1., surface; y 2., middle; y 4., outer ] in
    let points = List.init 61 (fun step -> point (1. +. float_of_int step /. 20.)) in
    draw_field_chart ~canvas_id:"field-profile-canvas" ~x_ticks ~y_ticks:(strength_labels strength_ticks)
      ~points ~marker:(Some (point radius_ratio)) ~reference:None)

let latitude_x latitude = (latitude +. 90.) /. 180.
let latitude_ticks = [ 0., "90°S"; 0.25, "45°S"; 0.5, "0°"; 0.75, "45°N"; 1., "90°N" ]
let sampled_latitudes = List.init 61 (fun step -> float_of_int (step * 3 - 90))

let current_curve = ref None
let pinned_curve = ref None

let latitude_strengths cache field radius_ratio =
  match !cache with
  | Some (saved_field, saved_radius, points) when saved_field = field && saved_radius = radius_ratio -> points
  | _ ->
    let points = List.filter_map (fun latitude_degrees ->
      Magnetism.strength_at ~radius_ratio ~latitude_degrees field
      |> Option.map (fun strength -> latitude_degrees, strength))
      sampled_latitudes
    in
    cache := Some (field, radius_ratio, points);
    points

let latitude_sweep ~radius_ratio ~magnitude field =
  let equator = Magnetism.equatorial_at ~radius_ratio field in
  let pole = Magnetism.strength_at ~radius_ratio ~latitude_degrees:90. field in
  match equator, pole, magnitude with
  | Some equator, Some pole, Some magnitude when pole > equator ->
    Some { radius_ratio; equator; pole; magnitude }
  | _ -> None

let draw_latitude_profile ~field ~latitude_degrees ~current ~reference =
  let view = Some (field, latitude_degrees, current, reference) in
  if !last_latitude_profile <> view then (
    last_latitude_profile := view;
    match List.filter_map Fun.id [ current; reference ] with
    | [] -> ()
    | first :: rest ->
      let low, high = List.fold_left (fun (low, high) sweep ->
        min low sweep.equator, max high sweep.pole)
        (first.equator, first.pole) rest
      in
      let y strength = (high -. strength) /. (high -. low) in
      let point latitude strength = latitude_x latitude, y strength in
      let midpoint = low +. (high -. low) /. 2. in
      let strength_ticks =
        if midpoint > low && midpoint < high then [ 0., high; y midpoint, midpoint; 1., low ]
        else [ 0., high; 1., low ]
      in
      let curve cache sweep =
        let points = latitude_strengths cache field sweep.radius_ratio
          |> List.map (fun (latitude, strength) -> point latitude strength)
        in
        points, point latitude_degrees sweep.magnitude
      in
      let points, marker =
        match Option.map (curve current_curve) current with
        | Some (points, marker) -> points, Some marker
        | None -> [], None
      in
      draw_field_chart ~canvas_id:"field-latitude-canvas" ~x_ticks:latitude_ticks
        ~y_ticks:(strength_labels strength_ticks) ~points ~marker ~reference:(Option.map (curve pinned_curve) reference))

let inclination_point latitude angle = latitude_x latitude, (90. -. angle) /. 180.

let inclination_points = lazy (
  List.filter_map (fun latitude_degrees ->
    Magnetism.inclination_at ~latitude_degrees |> Option.map (inclination_point latitude_degrees))
    sampled_latitudes)

let draw_inclination_profile ~latitude_degrees ~inclination =
  let marker = Option.map (inclination_point latitude_degrees) inclination in
  if !last_inclination_marker <> Some marker then (
    last_inclination_marker := Some marker;
    draw_field_chart ~canvas_id:"field-inclination-canvas" ~x_ticks:latitude_ticks
      ~y_ticks:[ 0., "+90°"; 0.5, "0°"; 1., "−90°" ] ~points:(Lazy.force inclination_points) ~marker ~reference:None)
