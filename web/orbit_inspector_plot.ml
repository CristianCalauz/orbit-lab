open Js_of_ocaml
open Orbit
open Physics

let last = ref None
let n = Js.number_of_float

let draw orbit =
  let key = Some orbit in
  if !last <> key then (
    last := key;
    let canvas =
      Dom_html.getElementById_coerce "orbit-estimate-canvas" Dom_html.CoerceTo.canvas |> Option.get
    in
    let ctx = canvas##getContext Dom_html._2d_ in
    let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
    let points = Orbit_estimate.curve orbit in
    let include_point (left, right, bottom, top) { x; y } =
      min left x, max right x, min bottom y, max top y
    in
    let left, right, bottom, top =
      Array.fold_left include_point (include_point (0., 0., 0., 0.) orbit.position) points
    in
    let scale = min ((width -. 42.) /. (right -. left)) ((height -. 40.) /. (top -. bottom)) in
    let center_x = left +. ((right -. left) /. 2.) and center_y = bottom +. ((top -. bottom) /. 2.) in
    let screen { x; y } = width /. 2. +. (scale *. (x -. center_x)), height /. 2. -. (scale *. (y -. center_y)) in
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    ctx##.lineWidth := n 1.65;
    ctx##.strokeStyle := Js.string "#6c9fb3";
    ctx##beginPath;
    Array.iteri (fun index point ->
      let x, y = screen point in
      if index = 0 then ctx##moveTo (n x) (n y) else ctx##lineTo (n x) (n y)) points;
    ctx##stroke;
    let disc color point radius =
      let x, y = screen point in
      ctx##.fillStyle := Js.string color;
      Plot.circle ctx x y radius;
      ctx##fill
    in
    disc "#ffd27f" { x = 0.; y = 0. } 4.8;
    disc "#79f2c1" orbit.position 4.)
