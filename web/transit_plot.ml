open Js_of_ocaml
open Orbit

let n = Js.number_of_float
let color = Js.string

let canvas id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.canvas |> Option.get

let draw_on id draw =
  let canvas = canvas id in
  let width = float_of_int canvas##.clientWidth and height = float_of_int canvas##.clientHeight in
  if width > 0. && height > 0. then (
    let ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
    let pixels size = int_of_float (size *. ratio) in
    if canvas##.width <> pixels width then canvas##.width := pixels width;
    if canvas##.height <> pixels height then canvas##.height := pixels height;
    let ctx = canvas##getContext Dom_html._2d_ in
    ctx##setTransform (n ratio) (n 0.) (n 0.) (n ratio) (n 0.) (n 0.);
    ctx##clearRect (n 0.) (n 0.) (n width) (n height);
    draw ctx width height)

let sky radius brightness (result : Transit.result) ~frame =
  draw_on "transit-sky" (fun ctx width height ->
    let scale = min (width /. 0.044) (0.28 *. height /. Transit.star_radius) in
    let view : Plot.viewport =
      { width; height; scale; center = { x = 0.; y = 0. }; followed = None; rotation = None }
    in
    let center_x, center_y = Plot.screen_relative view view.center in
    let star_radius = Transit.star_radius *. scale in
    (match brightness with
     | Transit.Uniform -> ctx##.fillStyle := color "#ffd38e"
     | Transit.Limb_darkening ->
       let disc = ctx##createRadialGradient (n center_x) (n center_y) (n 0.)
           (n center_x) (n center_y) (n star_radius) in
       for index = 0 to 24 do
         let fraction = float_of_int index /. 24. in
         let strength = Transit.intensity brightness fraction in
         let channel base = int_of_float (Float.round (base *. strength)) in
         let tint = Printf.sprintf "rgb(%d,%d,%d)" (channel 255.) (channel 211.) (channel 142.) in
         disc##addColorStop (n fraction) (color tint)
       done;
       ctx##.fillStyle_gradient := disc);
    ctx##.shadowColor := color "#ffc269";
    ctx##.shadowBlur := n 23.;
    Plot.circle ctx center_x center_y star_radius;
    ctx##fill;
    ctx##.shadowBlur := n 0.;
    ctx##.strokeStyle := color "#a39581";
    ctx##.globalAlpha := n 0.6;
    ctx##.lineWidth := n 1.;
    Plot.set_dash ctx [| 4.; 6. |];
    Plot.stroke_path ctx ~first:0 ~last:Transit.intervals (fun index ->
      Some (Plot.screen_relative view result.samples.(index).sky));
    Plot.set_dash ctx [||];
    ctx##.globalAlpha := n 1.;
    let x, y = Plot.screen_relative view result.samples.(frame).sky in
    let planet_radius = Transit.planet_radius radius *. scale in
    ctx##.fillStyle := color "#0b1320";
    ctx##.strokeStyle := color "#93a8bd";
    Plot.circle ctx x y planet_radius;
    ctx##fill;
    ctx##stroke)

let left = 61.
let right width = width -. 18.

let curve (result : Transit.result) ~reference ~frame ~inspect_depth =
  draw_on "transit-curve" (fun ctx width height ->
    let span = right width -. left in
    let top = 15. and bottom = height -. 28. in
    let depth = max result.depth result.uniform_depth in
    let step = if inspect_depth then
        List.find_opt (fun step -> 3. *. step >= depth) [ 0.0005; 0.001; 0.002; 0.005; 0.01 ]
        |> Option.value ~default:(depth /. 3.)
      else 0.01 in
    let decimals = if step < 0.001 then 2 else if step < 0.01 then 1 else 0 in
    let x index = left +. (span *. float_of_int index /. float_of_int Transit.intervals) in
    let y flux = top +. ((1. -. flux) /. (3. *. step) *. (bottom -. top)) in
    ctx##.font := color Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := color "#2c3a47";
    ctx##.fillStyle := color "#a6b8c8";
    ctx##.textAlign := color "right";
    for tick = 0 to 3 do
      let flux = 1. -. float_of_int tick *. step in
      let row = y flux in
      Plot.line ctx left row (right width) row;
      ctx##fillText (color (Printf.sprintf "%.*f%%" decimals (100. *. flux))) (n (left -. 8.)) (n (row +. 4.))
    done;
    ctx##.textAlign := color "center";
    List.iter (fun index ->
      let column = x index in
      Plot.line ctx column top column bottom;
      ctx##fillText (color (Printf.sprintf "%.0f h" (Transit.hours index))) (n column) (n (bottom +. 18.)))
      [ 0; Transit.midpoint / 2; Transit.midpoint; Transit.midpoint + (Transit.midpoint / 2); Transit.intervals ];
    Option.iter (fun flux ->
      ctx##.strokeStyle := color "#b9a7ff";
      ctx##.lineWidth := n 1.4;
      Plot.set_dash ctx [| 5.; 4. |];
      Plot.stroke_path ctx ~first:0 ~last:Transit.intervals
        (fun index -> Some (x index, y flux.(index)));
      Plot.set_dash ctx [||]) reference;
    ctx##.strokeStyle := color "#79f2c1";
    ctx##.lineWidth := n 2.;
    Plot.stroke_path ctx ~first:0 ~last:Transit.intervals (fun index -> Some (x index, y result.samples.(index).flux));
    let cursor = x frame and brightness = y result.samples.(frame).flux in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := color "#e3ba84";
    Plot.line ctx cursor top cursor bottom;
    ctx##.fillStyle := color "#ffd38e";
    Plot.circle ctx cursor brightness 4.;
    ctx##fill)

let select_index id ~left ~last (event : Dom_html.mouseEvent Js.t) =
  let canvas = canvas id in
  let bounds = canvas##getBoundingClientRect in
  let width = float_of_int canvas##.clientWidth in
  let x = Js.float_of_number event##.clientX -. Js.float_of_number bounds##.left in
  let fraction = max 0. (min 1. ((x -. left) /. (right width -. left))) in
  int_of_float (Float.round (fraction *. float_of_int last))

let select_frame = select_index "transit-curve" ~left ~last:Transit.intervals

let sensitivity_left = 49.
let select_trial = select_index "transit-sensitivity" ~left:sensitivity_left ~last:Transit.trial_steps

let sensitivity (errors : Transit.trial_error array) ~trial =
  draw_on "transit-sensitivity" (fun ctx width height ->
    let right = right width and top = 14. and bottom = height -. 25. in
    let span = right -. sensitivity_left in
    let maximum = Array.fold_left (fun bound (error : Transit.trial_error) ->
      max bound (max error.uniform_ppm error.limb_ppm)) 0. errors in
    let ticks = [ 0.; 10.; 100.; 1_000.; 10_000.; 100_000.; 1_000_000. ] in
    let upper = List.find (fun tick -> tick >= max 100. maximum) ticks in
    let scale ppm = log1p (ppm /. 10.) in
    let x index = sensitivity_left +. (span *. float_of_int index /. float_of_int Transit.trial_steps) in
    let y ppm = bottom -. (scale ppm /. scale upper *. (bottom -. top)) in
    ctx##.font := color Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := color "#2c3a47";
    ctx##.fillStyle := color "#a6b8c8";
    ctx##.textAlign := color "right";
    List.iter (fun ppm ->
      if ppm <= upper then (
        let row = y ppm in
        let label = if ppm < 1_000. then Printf.sprintf "%.0f" ppm else Printf.sprintf "%.0fk" (ppm /. 1_000.) in
        Plot.line ctx sensitivity_left row right row;
        ctx##fillText (color label) (n (sensitivity_left -. 8.)) (n (row +. 4.)))) ticks;
    ctx##.textAlign := color "center";
    List.iter (fun index ->
      let column = x index in
      Plot.line ctx column top column bottom;
      ctx##fillText (color (Printf.sprintf "%.0f°" (Transit.trial_degrees index))) (n column) (n (bottom +. 17.)))
      [ 0; Transit.trial_steps / 4; Transit.trial_steps / 2; 3 * Transit.trial_steps / 4; Transit.trial_steps ];
    ctx##.strokeStyle := color "#e3ba84";
    Plot.line ctx (x trial) top (x trial) bottom;
    let series tint dash read =
      ctx##.strokeStyle := color tint;
      ctx##.lineWidth := n 1.8;
      Plot.set_dash ctx dash;
      Plot.stroke_path ctx ~first:0 ~last:Transit.trial_steps (fun i -> Some (x i, y (read errors.(i))));
      Plot.set_dash ctx [||];
      ctx##.fillStyle := color tint;
      Plot.circle ctx (x trial) (y (read errors.(trial))) 3.5;
      ctx##fill
    in
    series "#79f2c1" [||] (fun error -> error.limb_ppm);
    series "#b9a7ff" [| 5.; 4. |] (fun error -> error.uniform_ppm))

let photometry ~focus_timing (result : Photometry.result) =
  let ideal = result.reference_flux in
  let first = if focus_timing then Transit.intervals / 4 else 0 in
  let last = Transit.intervals - first in
  let ppm flux = 1e6 *. (flux -. 1.) in
  let low = ref 0. and high = ref 0. in
  let include_series = Array.iter (fun flux ->
    let value = ppm flux in
    low := min !low value;
    high := max !high value) in
  let fitted pick = Option.map pick result.depths in
  let charts =
    [ "transit-photometry-first", result.first, fitted (fun depths -> depths.first_depth)
    ; "transit-photometry-average", result.average, fitted (fun depths -> depths.average_depth) ]
  in
  include_series ideal;
  List.iter (fun (_, measured, fit) ->
    include_series measured;
    Option.iter (fun (fit : Photometry.depth_fit) -> include_series fit.fitted_flux) fit) charts;
  let target = max 400. (!high -. !low) /. 4. in
  let magnitude = 10. ** floor (log10 target) in
  let step = magnitude *. List.find (fun factor -> magnitude *. factor >= target) [ 1.; 2.; 2.5; 5.; 10. ] in
  let first_tick = min (-1) (int_of_float (floor (!low /. step))) in
  let last_tick = max 1 (int_of_float (ceil (!high /. step))) in
  let plot (id, samples, fit) = draw_on id (fun ctx width height ->
    let right = right width and top = 14. and bottom = height -. 25. in
    let x index = left +. (right -. left) *. float_of_int (index - first) /. float_of_int (last - first) in
    let y value =
      top +. (float_of_int last_tick -. (value /. step)) *. (bottom -. top)
        /. float_of_int (last_tick - first_tick)
    in
    let timing = Option.bind fit (fun (fit : Photometry.depth_fit) -> fit.timing) in
    Option.iter (fun (estimate : Photometry.timing_fit) ->
      ctx##.fillStyle := color "#ffd27f";
      ctx##.globalAlpha := n 0.2;
      List.iter (fun (range : Photometry.timing_range) ->
        let a = x (Transit.midpoint + range.first_offset) in
        let b = x (Transit.midpoint + range.last_offset) in
        let width = max 2. (b -. a) in
        ctx##fillRect (n ((a +. b -. width) /. 2.)) (n top) (n width) (n (bottom -. top))) estimate.ranges;
      ctx##.globalAlpha := n 1.) timing;
    ctx##.font := color Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.fillStyle := color "#a6b8c8";
    ctx##.textAlign := color "right";
    for tick = first_tick to last_tick do
      let value = float_of_int tick *. step in
      let row = y value in
      ctx##.strokeStyle := color (if tick = 0 then "#566b80" else "#2c3a47");
      Plot.line ctx left row right row;
      ctx##fillText (color (Printf.sprintf "%.0f" value)) (n (left -. 8.)) (n (row +. 4.))
    done;
    ctx##.strokeStyle := color "#2c3a47";
    ctx##.textAlign := color "center";
    List.iter (fun index ->
      let column = x index in
      Plot.line ctx column top column bottom;
      ctx##fillText (color (Printf.sprintf "%.0f h" (Transit.hours index))) (n column) (n (bottom +. 17.)))
      [ first; Transit.midpoint; last ];
    Option.iter (fun (estimate : Photometry.timing_fit) ->
      let column = x (Transit.midpoint + estimate.midpoint_offset) in
      ctx##.strokeStyle := color "#8d7957";
      Plot.line ctx column top column bottom) timing;
    ctx##.fillStyle := color "#c8bbff";
    ctx##.globalAlpha := n 0.62;
    for index = first to last do
      ctx##fillRect (n (x index -. 1.)) (n (y (ppm samples.(index)) -. 1.)) (n 2.) (n 2.)
    done;
    ctx##.globalAlpha := n 1.;
    ctx##.strokeStyle := color "#79f2c1";
    ctx##.lineWidth := n 1.7;
    let trace flux =
      Plot.stroke_path ctx ~first ~last (fun index -> Some (x index, y (ppm flux.(index))))
    in
    trace ideal;
    Option.iter (fun (fit : Photometry.depth_fit) ->
      ctx##.strokeStyle := color "#ffd27f";
      Plot.set_dash ctx [| 5.; 4. |];
      trace fit.fitted_flux;
      Plot.set_dash ctx [||]) fit)
  in
  List.iter plot charts
