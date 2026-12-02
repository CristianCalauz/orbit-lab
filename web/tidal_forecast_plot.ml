open Js_of_ocaml
open Orbit

let id = "tidal-forecast-canvas"
let canvas () = Dom_html.getElementById_coerce id Dom_html.CoerceTo.canvas |> Option.get
let n = Js.number_of_float
let size = ref None
let last = ref None
let left = 40.
let right width = width -. 10.

let observe_size refresh =
  Plot.observe_dimensions (canvas ()) (fun dimensions ->
    size := Some dimensions;
    refresh ())

let end_time = Tides.relaxation_times_at_step Tides.preview_steps
let samples = Array.init 101 (fun point -> Tides.forecast_fractions (end_time *. float_of_int point /. 100.))

let draw ~step ~target ~end_label =
  let width, height = match !size with Some dimensions -> dimensions | None -> Plot.dimensions (canvas ()) in
  let ratio = Js.float_of_number Dom_html.window##.devicePixelRatio in
  let key = Some (width, height, ratio, step, target, end_label) in
  if width > 80. && height > 50. && !last <> key then (
    last := key;
    Plot.draw_on id (fun ctx width height ->
      let top = 11. and bottom = height -. 25. in
      let x progress = left +. ((right width -. left) *. progress) in
      let y fraction = bottom -. ((bottom -. top) *. fraction) in
      ctx##.font := Js.string Plot.label_font;
      ctx##.fillStyle := Js.string "#a6b6c6";
      ctx##.strokeStyle := Js.string "#283647";
      ctx##.lineWidth := n 1.;
      ctx##.textAlign := Js.string "right";
      List.iter (fun (fraction, label) ->
        let row = y fraction in
        Plot.line ctx left row (right width) row;
        ctx##fillText (Js.string label) (n (left -. 5.)) (n (row +. 4.)))
        [ 0., "0%"; 0.5, "50%"; 1., "100%" ];
      ctx##fillText (Js.string end_label) (n (right width)) (n (height -. 6.));
      ctx##.textAlign := Js.string "left";
      ctx##fillText (Js.string "0") (n left) (n (height -. 6.));
      let trace color pattern project =
        ctx##.strokeStyle := Js.string color;
        ctx##.lineWidth := n 1.7;
        Plot.set_dash ctx pattern;
        ctx##beginPath;
        Array.iteri (fun index reading ->
          let column = n (x (float_of_int index /. 100.)) and row = n (y (project reading)) in
          if index = 0 then ctx##moveTo column row else ctx##lineTo column row) samples;
        ctx##stroke
      in
      trace "#79f2c1" [||] (fun reading -> reading.Tides.spin_remaining);
      trace "#ffd27f" [| 5.; 3. |] (fun reading -> reading.Tides.power_remaining);
      trace "#b4a5ff" [| 2.; 3. |] (fun reading -> reading.Tides.heat_fraction);
      ctx##.lineWidth := n 1.;
      let cursor = x (float_of_int step /. float_of_int Tides.preview_steps) in
      Plot.set_dash ctx [||];
      ctx##.strokeStyle := Js.string "#c7d5e2";
      Plot.line ctx cursor top cursor bottom;
      Option.iter (fun time ->
        let marker = x (time /. end_time) in
        ctx##.strokeStyle := Js.string "#ffad9d";
        Plot.set_dash ctx [| 4.; 3. |];
        Plot.line ctx marker top marker bottom;
        Plot.set_dash ctx [||]) target))

let step_at (event : Dom_html.mouseEvent Js.t) =
  let bounds = (canvas ())##getBoundingClientRect in
  let width = Js.float_of_number bounds##.right -. Js.float_of_number bounds##.left in
  if width <= 80. then None
  else
    let column = Js.float_of_number event##.clientX -. Js.float_of_number bounds##.left in
    let progress = max 0. (min 1. ((column -. left) /. (right width -. left))) in
    Some (int_of_float (Float.round (float_of_int Tides.preview_steps *. progress)))
