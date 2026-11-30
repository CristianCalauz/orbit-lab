open Js_of_ocaml
open Orbit
open Physics

let last = ref None
let n = Js.number_of_float

let draw orbit ~proposed =
  let key = Some (orbit, proposed) in
  if !last <> key then (
    last := key;
    let canvas =
      Dom_html.getElementById_coerce "orbit-estimate-canvas" Dom_html.CoerceTo.canvas |> Option.get
    in
    let ctx = canvas##getContext Dom_html._2d_ in
    let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
    let points = Orbit_estimate.curve orbit in
    let preview = Option.fold ~none:[||] ~some:Orbit_estimate.curve proposed in
    let include_point (left, right, bottom, top) { x; y } =
      min left x, max right x, min bottom y, max top y
    in
    let left, right, bottom, top =
      let current = Array.fold_left include_point (include_point (0., 0., 0., 0.) orbit.position) points in
      Array.fold_left include_point current preview
    in
    let scale = min ((width -. 42.) /. (right -. left)) ((height -. 40.) /. (top -. bottom)) in
    let center_x = left +. ((right -. left) /. 2.) and center_y = bottom +. ((top -. bottom) /. 2.) in
    let screen { x; y } = width /. 2. +. (scale *. (x -. center_x)), height /. 2. -. (scale *. (y -. center_y)) in
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    ctx##.lineWidth := n 1.65;
    let trace color pattern points =
      ctx##.strokeStyle := Js.string color;
      Plot.set_dash ctx pattern;
      ctx##beginPath;
      Array.iteri (fun index point ->
        let x, y = screen point in
        if index = 0 then ctx##moveTo (n x) (n y) else ctx##lineTo (n x) (n y)) points;
      ctx##stroke
    in
    trace "#6c9fb3" [||] points;
    trace "#c7b9ff" [| 5.; 3. |] preview;
    let disc color point radius =
      let x, y = screen point in
      ctx##.fillStyle := Js.string color;
      Plot.circle ctx x y radius;
      ctx##fill
    in
    disc "#ffd27f" { x = 0.; y = 0. } 4.8;
    disc "#79f2c1" orbit.position 4.)
