open Js_of_ocaml
open Orbit

let n = Js.number_of_float
let coarse_color = "#ffd27f"
let fine_color = "#79f2c1"
let reference_color = "#b3c8de"

let path ctx color pattern point =
  ctx##.strokeStyle := Js.string color;
  ctx##.lineWidth := n 2.;
  Plot.set_dash ctx pattern;
  Plot.stroke_path ctx ~first:0 ~last:Accuracy.intervals (fun frame -> Some (point frame));
  Plot.set_dash ctx [||]

let marker ctx color radius (x, y) =
  ctx##.fillStyle := Js.string color;
  Plot.circle ctx x y radius;
  ctx##fill

let orbit (result : Accuracy.result) ~frame =
  Plot.draw_on "accuracy-orbit" (fun ctx width height ->
    let bound (min_x, max_x, min_y, max_y) (point : Physics.vector) =
      min min_x point.x, max max_x point.x, min min_y point.y, max max_y point.y in
    let limits = Array.fold_left bound (0., 0., 0., 0.) result.reference in
    let extend limits (run : Accuracy.run) =
      Array.fold_left (fun bounds (reading : Accuracy.reading) -> bound bounds reading.position)
        limits run.readings in
    let min_x, max_x, min_y, max_y = extend (extend limits result.coarse) result.fine in
    let view : Plot.viewport =
      { width; height; scale = min ((width -. 44.) /. (max_x -. min_x)) ((height -. 44.) /. (max_y -. min_y))
      ; center = { x = (min_x +. max_x) *. 0.5; y = (min_y +. max_y) *. 0.5 }
      ; followed = None; rotation = None } in
    let screen = Plot.screen view in
    let star_x, star_y = screen { x = 0.; y = 0. } in
    ctx##.strokeStyle := Js.string "#233241";
    ctx##.lineWidth := n 1.;
    Plot.line ctx 0. star_y width star_y;
    Plot.line ctx star_x 0. star_x height;
    let coarse index = screen result.coarse.readings.(index).position in
    let fine index = screen result.fine.readings.(index).position in
    let exact index = screen result.reference.(index) in
    path ctx coarse_color [||] coarse;
    path ctx fine_color [||] fine;
    path ctx reference_color [| 3.; 6. |] exact;
    marker ctx "#fff1b8" 5. (star_x, star_y);
    marker ctx reference_color 6. (exact frame);
    marker ctx coarse_color 4.5 (coarse frame);
    marker ctx fine_color 3. (fine frame))

let error_chart (result : Accuracy.result) ~frame =
  Plot.draw_on "accuracy-error" (fun ctx width height ->
    let peak (run : Accuracy.run) = run.readings.(run.peak_frame).error in
    let ceiling = 1.05 *. max (peak result.coarse) (peak result.fine) in
    let left = 62. and right = width -. 22. and top = 16. and bottom = height -. 33. in
    let x index = left +. (right -. left) *. float_of_int index /. float_of_int Accuracy.intervals in
    let y error = bottom -. (bottom -. top) *. error /. ceiling in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    let km distance =
      let value = Materials.kilometers distance in
      if value >= 1e6 then Printf.sprintf "%.2fM" (value /. 1e6)
      else if value >= 1000. then Printf.sprintf "%.1fk" (value /. 1000.)
      else Printf.sprintf "%.0f" value in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    List.iter (fun error ->
      let py = y error in
      Plot.line ctx left py right py;
      label (km error) (left -. 8.) (py +. 4.)) [ 0.; ceiling *. 0.5; ceiling ];
    ctx##.textAlign := Js.string "center";
    List.iter (fun index ->
      let px = x index in
      Plot.line ctx px top px bottom;
      label (Printf.sprintf "%.0f d" (365.25 *. Accuracy.time index)) px (height -. 10.))
      [ 0; Accuracy.intervals / 2; Accuracy.intervals ];
    let series (run : Accuracy.run) index = x index, y run.readings.(index).error in
    path ctx coarse_color [||] (series result.coarse);
    path ctx fine_color [||] (series result.fine);
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string reference_color;
    Plot.set_dash ctx [| 3.; 3. |];
    Plot.line ctx (x frame) top (x frame) bottom;
    Plot.set_dash ctx [||];
    marker ctx coarse_color 4. (series result.coarse frame);
    marker ctx fine_color 3.5 (series result.fine frame))
