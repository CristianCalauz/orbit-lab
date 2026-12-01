open Js_of_ocaml
open Orbit

let last_view = ref None
let last_profile = ref None
let n = Js.number_of_float
let probe_radius = 30.
let canvas () = Dom_html.getElementById_coerce "interior-canvas" Dom_html.CoerceTo.canvas |> Option.get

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
      (* The meridional dipole field lines obey r = L sin²(theta). *)
      let trace side scale =
        let extent = radius *. scale in
        let start = asin (sqrt (radius /. extent)) in
        ctx##beginPath;
        for step = 0 to 60 do
          let theta = start +. (Float.pi -. (2. *. start)) *. float_of_int step /. 60. in
          let sine = sin theta in
          let r = extent *. sine *. sine in
          let x = n (cx +. (side *. r *. sine)) and y = n (cy -. (r *. cos theta)) in
          if step = 0 then ctx##moveTo x y else ctx##lineTo x y
        done;
        ctx##stroke
      in
      ctx##.strokeStyle := Js.string "#93d0ff";
      List.iter (fun scale -> trace 1. scale; trace (-1.) scale) [ 1.45; 2.1; 2.8; 3.6 ];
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

let draw_profile ~radius_ratio ~surface ~middle ~outer =
  let view = Some (radius_ratio, surface, middle, outer) in
  if !last_profile <> view then (
    last_profile := view;
    let canvas =
      Dom_html.getElementById_coerce "field-profile-canvas" Dom_html.CoerceTo.canvas |> Option.get
    in
    let ctx = canvas##getContext Dom_html._2d_ in
    let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
    let left = 86. and top = 14. in
    let right = width -. 17. and bottom = height -. 25. in
    let x ratio = left +. (right -. left) *. (ratio -. 1.) /. 3. in
    (* On the logarithmic strength axis, the dipole's r^-3 falloff makes
       the vertical position proportional to log radius at fixed latitude. *)
    let y ratio = top +. (bottom -. top) *. log ratio /. log 4. in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    ctx##.font := Js.string Plot.label_font;
    ctx##.fillStyle := Js.string "#afc0ce";
    ctx##.strokeStyle := Js.string "#31485b";
    ctx##.lineWidth := n 1.;
    ctx##.textAlign := Js.string "right";
    List.iter (fun (ratio, value) ->
      let row = y ratio in
      Plot.line ctx left row right row;
      label (Printf.sprintf "%.4g" value) (left -. 8.) (row +. 4.))
      [ 1., surface; 2., middle; 4., outer ];
    ctx##.textAlign := Js.string "center";
    for tick = 1 to 4 do
      let column = x (float_of_int tick) in
      Plot.line ctx column top column bottom;
      label (string_of_int tick) column (height -. 6.)
    done;
    ctx##.strokeStyle := Js.string "#93d0ff";
    ctx##.lineWidth := n 2.;
    ctx##beginPath;
    ctx##moveTo (n left) (n top);
    for step = 1 to 60 do
      let ratio = 1. +. float_of_int step /. 20. in
      ctx##lineTo (n (x ratio)) (n (y ratio))
    done;
    ctx##stroke;
    ctx##.fillStyle := Js.string "#79f2c1";
    ctx##.strokeStyle := Js.string "#0d1722";
    ctx##.lineWidth := n 1.3;
    Plot.circle ctx (x radius_ratio) (y radius_ratio) 4.5;
    ctx##fill;
    ctx##stroke)
