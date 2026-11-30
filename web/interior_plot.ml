open Js_of_ocaml
open Orbit

let last_view = ref None
let n = Js.number_of_float

let draw ~layers ~dipole =
  let view = Some (layers, dipole) in
  if !last_view <> view then (
    last_view := view;
    let canvas = Dom_html.getElementById_coerce "interior-canvas" Dom_html.CoerceTo.canvas |> Option.get in
    let ctx = canvas##getContext Dom_html._2d_ in
    let width = float_of_int canvas##.width and height = float_of_int canvas##.height in
    let cx = width /. 2. and cy = height /. 2. in
    let radius = if dipole then 39. else 57. in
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
    if dipole then (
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
      List.iter (fun scale -> trace 1. scale; trace (-1.) scale) [ 1.45; 2.1; 2.8 ]))
