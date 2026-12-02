open Js_of_ocaml
open Orbit

type curves =
  | Forecast of float option
  | Comparison of { relaxation_ratio : float; target_remaining : float option }

type t =
  { id : string
  ; mutable size : (float * float) option
  ; mutable last : (float * float * float * int * string * curves) option
  }

let primary = { id = "tidal-forecast-canvas"; size = None; last = None }
let comparison = { id = "tidal-lock-comparison-canvas"; size = None; last = None }
let canvas plot = Dom_html.getElementById_coerce plot.id Dom_html.CoerceTo.canvas |> Option.get
let n = Js.number_of_float
let left = 40.
let right width = width -. 10.

let observe_size plot refresh =
  Plot.observe_dimensions (canvas plot) (fun dimensions ->
    plot.size <- Some dimensions;
    refresh ())

let end_time = Tides.relaxation_times_at_step Tides.preview_steps
let segments = 100
let progress point = float_of_int point /. float_of_int segments
let samples = Array.init (segments + 1) (fun point -> Tides.forecast_fractions (end_time *. progress point))

let draw plot ~step ~end_label curves =
  let width, height = match plot.size with Some dimensions -> dimensions | None -> Plot.dimensions (canvas plot) in
  let ratio = Js.float_of_number Dom_html.window##.devicePixelRatio in
  let key = Some (width, height, ratio, step, end_label, curves) in
  if width > 80. && height > 50. && plot.last <> key then
    Plot.draw_on plot.id (fun ctx width height ->
      plot.last <- key;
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
      let trace color pattern fraction =
        ctx##.strokeStyle := Js.string color;
        ctx##.lineWidth := n 1.7;
        Plot.set_dash ctx pattern;
        ctx##beginPath;
        ctx##moveTo (n (x 0.)) (n (y (fraction 0)));
        for index = 1 to segments do
          ctx##lineTo (n (x (progress index))) (n (y (fraction index)))
        done;
        ctx##stroke
      in
      trace "#79f2c1" [||] (fun index -> samples.(index).Tides.spin_remaining);
      (match curves with
       | Forecast _ ->
         trace "#ffd27f" [| 5.; 3. |] (fun index -> samples.(index).Tides.power_remaining);
         trace "#b4a5ff" [| 2.; 3. |] (fun index -> samples.(index).Tides.heat_fraction)
       | Comparison { relaxation_ratio; _ } ->
         trace "#74c9ff" [| 5.; 3. |] (fun index ->
           if index = 0 then 1. else exp (-.end_time *. progress index *. relaxation_ratio)));
      ctx##.lineWidth := n 1.;
      let cursor = x (float_of_int step /. float_of_int Tides.preview_steps) in
      Plot.set_dash ctx [||];
      ctx##.strokeStyle := Js.string "#c7d5e2";
      Plot.line ctx cursor top cursor bottom;
      let mark x1 y1 x2 y2 =
        ctx##.strokeStyle := Js.string "#ffad9d";
        Plot.set_dash ctx [| 4.; 3. |];
        Plot.line ctx x1 y1 x2 y2;
        Plot.set_dash ctx [||]
      in
      match curves with
      | Forecast target -> Option.iter (fun time ->
          let column = x (time /. end_time) in
          mark column top column bottom) target
      | Comparison { target_remaining; _ } -> Option.iter (fun fraction ->
          let row = y fraction in
          mark left row (right width) row) target_remaining)

let step_at plot (event : Dom_html.mouseEvent Js.t) =
  let bounds = (canvas plot)##getBoundingClientRect in
  let width = Js.float_of_number bounds##.right -. Js.float_of_number bounds##.left in
  if width <= 80. then None
  else
    let column = Js.float_of_number event##.clientX -. Js.float_of_number bounds##.left in
    let progress = max 0. (min 1. ((column -. left) /. (right width -. left))) in
    Some (int_of_float (Float.round (float_of_int Tides.preview_steps *. progress)))
