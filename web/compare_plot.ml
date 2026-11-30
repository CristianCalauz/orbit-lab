open Js_of_ocaml
open Orbit

let chart () = Dom_html.getElementById_coerce "compare-canvas" Dom_html.CoerceTo.canvas |> Option.get
let n = Js.number_of_float
let green = "#79f2c1"
let amber = "#ffd27f"

let dash ctx pattern =
  let lengths = Js.array (Array.map n pattern) in
  ignore (Js.Unsafe.meth_call ctx "setLineDash" [| Js.Unsafe.inject lengths |])

let path ctx view track ~until ~color ~pattern ~opacity =
  ctx##.strokeStyle := Js.string color;
  ctx##.globalAlpha := n opacity;
  ctx##.lineWidth := n 2.;
  dash ctx pattern;
  ctx##beginPath;
  let connected = ref false in
  for frame = 0 to until do
    match Comparison.relative track ~frame ~body:Comparison.earth with
    | None -> connected := false
    | Some point ->
      let x, y = Plot.screen view point in
      if !connected then ctx##lineTo (n x) (n y) else ctx##moveTo (n x) (n y);
      connected := true
  done;
  ctx##stroke;
  dash ctx [||];
  ctx##.globalAlpha := n 1.

let draw ~reference ~variant ~extent ~frame =
  let canvas = chart () in
  let width = float_of_int canvas##.clientWidth and height = float_of_int canvas##.clientHeight in
  if width > 0. && height > 0. then (
    let pixel_ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
    let size value = int_of_float (value *. pixel_ratio) in
    if canvas##.width <> size width then canvas##.width := size width;
    if canvas##.height <> size height then canvas##.height := size height;
    let center : Physics.vector = { x = 0.; y = 0. } in
    let view : Plot.viewport = { width; height; scale = 0.41 *. min width height /. extent; center; followed = None } in
    let ctx = canvas##getContext Dom_html._2d_ in
    ctx##setTransform (n pixel_ratio) (n 0.) (n 0.) (n pixel_ratio) (n 0.) (n 0.);
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    Plot.grid ctx view;
    let until = min (Replay.available reference) (Replay.available variant) in
    let paths until opacity =
      path ctx view reference ~until ~color:green ~pattern:[||] ~opacity;
      path ctx view variant ~until ~color:amber ~pattern:[| 6.; 5. |] ~opacity
    in
    paths until 0.26;
    paths frame 0.92;
    let fill color x y radius =
      ctx##.fillStyle := Js.string color;
      Plot.circle ctx x y radius;
      ctx##fill
    in
    let x, y = Plot.screen view center in
    fill "#f1d192" x y 6.;
    let marker track body draw =
      Option.iter (fun position -> let x, y = Plot.screen view position in draw x y)
        (Comparison.relative track ~frame ~body)
    in
    marker reference Comparison.earth (fun x y -> fill green x y 4.);
    marker variant Comparison.earth (fun x y ->
      ctx##.strokeStyle := Js.string amber;
      ctx##.lineWidth := n 2.;
      Plot.circle ctx x y 6.5;
      ctx##stroke);
    marker variant Comparison.outer (fun x y ->
      fill "#e1be83" x y 3.;
      ctx##.fillStyle := Js.string "#e2c89f";
      ctx##.font := Js.string Plot.label_font;
      let inset = if x > width -. 110. then -8. else 8. in
      ctx##.textAlign := Js.string (if inset < 0. then "right" else "left");
      ctx##fillText (Js.string "Outer planet") (n (x +. inset)) (n (y -. 7.));
      ctx##.textAlign := Js.string "left"))
