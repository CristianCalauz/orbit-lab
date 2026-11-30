open Js_of_ocaml
open Orbit

let last = ref None
let n = Js.number_of_float

let draw (shape : Orbit_shape.t) angle =
  let key = Some (shape, angle) in
  if !last <> key then (
    last := key;
    let canvas =
      Dom_html.getElementById_coerce "orbit-preview-canvas" Dom_html.CoerceTo.canvas |> Option.get
    in
    let ctx = canvas##getContext Dom_html._2d_ in
    let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
    let phase = angle *. Float.pi /. 180. in
    let cosine = cos phase and sine = sin phase in
    let minor = sqrt ((1. -. shape.eccentricity) *. (1. +. shape.eccentricity)) in
    let half_width = Float.hypot cosine (minor *. sine) in
    let half_height = Float.hypot sine (minor *. cosine) in
    let scale = min ((width /. 2. -. 24.) /. half_width) ((height /. 2. -. 19.) /. half_height) in
    let point x y =
      (width /. 2. +. (scale *. ((x *. cosine) -. (y *. sine))),
       height /. 2. -. (scale *. ((x *. sine) +. (y *. cosine))))
    in
    let edge anomaly = point (cos anomaly) (minor *. sin anomaly) in
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    ctx##.lineWidth := n 1.5;
    ctx##.strokeStyle := Js.string "#6c9fb3";
    ctx##beginPath;
    let start_x, start_y = edge 0. in
    ctx##moveTo (n start_x) (n start_y);
    for step = 1 to 120 do
      let x, y = edge (2. *. Float.pi *. float_of_int step /. 120.) in
      ctx##lineTo (n x) (n y)
    done;
    ctx##stroke;
    let disc color (x, y) radius =
      ctx##.fillStyle := Js.string color;
      Plot.circle ctx x y radius;
      ctx##fill
    in
    disc "#ffd27f" (point shape.eccentricity 0.) 4.8;
    disc "#79f2c1" (start_x, start_y) 4.;
    let direction = if shape.direction = Clockwise then -1. else 1. in
    let x, y = edge (direction *. 0.62) in
    let before_x, before_y = edge (direction *. 0.56) in
    let norm = Float.hypot (x -. before_x) (y -. before_y) in
    let dx = (x -. before_x) /. norm and dy = (y -. before_y) /. norm in
    ctx##.strokeStyle := Js.string "#79f2c1";
    ctx##beginPath;
    ctx##moveTo (n (x -. 8. *. dx +. 4. *. dy)) (n (y -. 8. *. dy -. 4. *. dx));
    ctx##lineTo (n x) (n y);
    ctx##lineTo (n (x -. 8. *. dx -. 4. *. dy)) (n (y -. 8. *. dy +. 4. *. dx));
    ctx##stroke)
