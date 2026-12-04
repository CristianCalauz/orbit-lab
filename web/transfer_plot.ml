open Js_of_ocaml
open Orbit

let n = Js.number_of_float

let draw (plan : Transfer.plan) track ~draw_forecast ~frame =
  let canvas = Dom_html.getElementById_coerce "transfer-canvas" Dom_html.CoerceTo.canvas |> Option.get in
  let width = float_of_int canvas##.clientWidth and height = float_of_int canvas##.clientHeight in
  if width > 0. && height > 0. then (
    let ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
    let pixels x = int_of_float (x *. ratio) in
    if canvas##.width <> pixels width then canvas##.width := pixels width;
    if canvas##.height <> pixels height then canvas##.height := pixels height;
    let origin : Physics.vector = { x = 0.; y = 0. } in
    let apoapsis = Option.bind plan.forecast (fun orbit -> orbit.apoapsis) in
    let extent = max (max Transfer.parking_radius plan.radius) (Option.value apoapsis ~default:0.) in
    let view : Plot.viewport =
      { width; height; scale = 0.41 *. min width height /. extent; center = origin; followed = None; rotation = None }
    in
    let ctx = canvas##getContext Dom_html._2d_ in
    ctx##setTransform (n ratio) (n 0.) (n 0.) (n ratio) (n 0.) (n 0.);
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    Plot.grid ctx view;
    let cx, cy = Plot.screen view origin in
    let orbit color pattern radius =
      ctx##.strokeStyle := Js.string color;
      ctx##.lineWidth := n 1.25;
      Plot.set_dash ctx pattern;
      Plot.circle ctx cx cy (radius *. view.scale);
      ctx##stroke
    in
    orbit "#8296ac" [| 5.; 4. |] Transfer.parking_radius;
    orbit "#b9a7ff" [| 2.; 5. |] plan.radius;
    if draw_forecast then Option.iter (fun forecast ->
      let points = Orbit_estimate.curve forecast in
      ctx##.strokeStyle := Js.string "#ffd27f";
      ctx##.lineWidth := n 1.5;
      Plot.set_dash ctx [| 6.; 3.; 2.; 3. |];
      Plot.stroke_path ctx ~first:0 ~last:(Array.length points - 1)
        (fun index -> Some (Plot.screen view points.(index)))) plan.forecast;
    Plot.set_dash ctx [||];
    ctx##.strokeStyle := Js.string "#79f2c1";
    ctx##.lineWidth := n 2.;
    Plot.stroke_path ctx ~first:0 ~last:frame (fun frame ->
      Option.map (Plot.screen view) (Transfer.position track ~frame));
    let dot color radius x y =
      ctx##.fillStyle := Js.string color;
      Plot.circle ctx x y radius;
      ctx##fill
    in
    dot "#ffd27f" 5. cx cy;
    let marker frame color =
      Option.iter (fun position ->
        let x, y = Plot.screen view position in
        dot color 4. x y) (Transfer.position track ~frame)
    in
    if frame >= Transfer.departure then marker Transfer.departure "#f2a9cc";
    if frame >= Transfer.arrival && plan.arrival_delta <> 0. then marker Transfer.arrival "#f2a9cc";
    marker frame "#79f2c1")
