open Js_of_ocaml
open Orbit

type comparison_target =
  { fraction : float
  ; primary_time_fraction : float option
  ; second_time_fraction : float option
  }

type interval_curve =
  { differences : float option array
  ; peaks : Tides.heat_interval_peaks
  ; model_peaks : Tides.heat_interval_model_peaks
  ; largest_gap : float
  }

type duration_curve =
  { samples : Tides.heat_duration_sample array
  ; best_lengths : Tides.heat_duration_peaks
  ; model_best_lengths : Tides.heat_interval_model_peaks
  ; maximum : float
  }

type curves =
  | Forecast of float option
  | Comparison of { relaxation_ratio : float; target : comparison_target option }
  | Heating_power of
      { relaxation_ratio : float
      ; primary_fraction : float
      ; comparison_fraction : float
      ; peak_watts : float
      ; crossing_fraction : float option
      }
  | Accumulated_heat of
      { relaxation_ratio : float
      ; limit_joules : float
      ; peak_fraction : float option
      ; target : comparison_target option
      ; interval_fraction : (float * float) option
      }
  | Interval_difference of
      { curve : interval_curve
      ; start_fraction : float option
      ; balance_fraction : float option
      }
  | Duration_leads of duration_curve

type t =
  { id : string
  ; left : float
  ; mutable size : (float * float) option
  ; mutable last : (float * float * float * int * int * string * curves) option
  }

let create ?(left = 40.) id = { id; left; size = None; last = None }
let primary = create "tidal-forecast-canvas"
let comparison = create "tidal-lock-comparison-canvas"
let heating_power = create ~left:65. "tidal-lock-power-canvas"
let accumulated_heat = create ~left:65. "tidal-lock-heat-canvas"
let interval_difference = create ~left:72. "tidal-lock-heat-interval-canvas"
let duration_leads = create ~left:65. "tidal-lock-heat-duration-canvas"
let canvas plot = Dom_html.getElementById_coerce plot.id Dom_html.CoerceTo.canvas |> Option.get
let n = Js.number_of_float
let right width = width -. 10.
let primary_color = "#79f2c1"
let comparison_color = "#74c9ff"

let observe_size plot refresh =
  Plot.observe_dimensions (canvas plot) (fun dimensions ->
    plot.size <- Some dimensions;
    refresh ())

let segments = 100
let progress point = float_of_int point /. float_of_int segments
let duration_progress step = float_of_int step /. float_of_int Tides.heat_duration_steps
let samples_by_span = Hashtbl.create 5
let samples_for span =
  match Hashtbl.find_opt samples_by_span span with
  | Some samples -> samples
  | None ->
    let duration = float_of_int span in
    let samples = Array.init (segments + 1) (fun point -> Tides.forecast_fractions (duration *. progress point)) in
    Hashtbl.add samples_by_span span samples;
    samples

let exponential end_time rate index =
  if index = 0 then 1. else exp (-.end_time *. progress index *. rate)

let interval_curve_cache = ref None

let interval_curve ~span primary comparison interval =
  let key = span, primary, comparison, Tides.heat_interval_duration interval in
  match !interval_curve_cache with
  | Some (cached, curve) when key = cached -> curve
  | _ ->
    let samples = Tides.heat_interval_sweep ~span ~primary ~comparison interval in
    let peaks = Tides.heat_interval_sweep_peaks samples in
    let model_peaks = Tides.heat_interval_model_peaks ~span ~primary ~comparison interval in
    let differences = Array.map (fun sample ->
      Option.bind sample.Tides.measurement (fun (_, result) -> result.Tides.comparison_minus_primary_joules)) samples in
    let magnitude = Option.fold ~none:0. ~some:(fun peak -> abs_float peak.Tides.gap_joules) in
    let largest_gap = max (magnitude peaks.primary_peak) (magnitude peaks.comparison_peak) in
    let curve = { differences; peaks; model_peaks; largest_gap } in
    interval_curve_cache := Some (key, curve);
    curve

let lead_magnitude = Option.fold ~none:0. ~some:(fun (_, gap) -> abs_float gap)
let duration_curve_cache = ref None

let duration_curve ~span primary comparison =
  let key = span, primary, comparison in
  match !duration_curve_cache with
  | Some (cached, curve) when key = cached -> curve
  | _ ->
    let curve = Tides.heat_duration_sweep ~span ~primary ~comparison |> Option.map (fun samples ->
      let best_lengths = Tides.heat_duration_sweep_peaks samples in
      let model_best_lengths = Tides.heat_duration_model_peaks ~span ~primary ~comparison in
      let magnitude = Option.fold ~none:0. ~some:(fun peak -> peak.Tides.lead_joules) in
      let maximum = max (magnitude best_lengths.primary_duration_peak) (magnitude best_lengths.comparison_duration_peak) in
      { samples; best_lengths; model_best_lengths; maximum }) in
    duration_curve_cache := Some (key, curve);
    curve

let draw plot ~span ~step ~end_label curves =
  let width, height = match plot.size with Some dimensions -> dimensions | None -> Plot.dimensions (canvas plot) in
  let ratio = Js.float_of_number Dom_html.window##.devicePixelRatio in
  let key = Some (width, height, ratio, span, step, end_label, curves) in
  if width > 80. && height > 50. && plot.last <> key then
    Plot.draw_on plot.id (fun ctx width height ->
      plot.last <- key;
      let end_time = float_of_int span in
      let samples = samples_for span in
      let left = plot.left in
      let top = 11. and bottom = height -. 25. in
      let x progress = left +. ((right width -. left) *. progress) in
      let y fraction = bottom -. ((bottom -. top) *. fraction) in
      let gap_row curve gap =
        let fraction = if curve.largest_gap = 0. then 0.5 else 0.5 +. 0.5 *. (gap /. curve.largest_gap) in
        y fraction in
      let sample_x step = x (float_of_int step /. float_of_int Tides.preview_steps) in
      (match curves with
       | Accumulated_heat { interval_fraction = Some (start, finish); _ } ->
         ctx##.fillStyle := Js.string "#24394f";
         ctx##fillRect (n (x start)) (n top) (n (x finish -. x start)) (n (bottom -. top))
       | _ -> ());
      ctx##.font := Js.string Plot.label_font;
      ctx##.fillStyle := Js.string "#a6b6c6";
      ctx##.strokeStyle := Js.string "#283647";
      ctx##.lineWidth := n 1.;
      ctx##.textAlign := Js.string "right";
      let grid =
        match curves with
        | Duration_leads { maximum = 0.; _ } -> [ 0., "0" ]
        | Heating_power { peak_watts = maximum; _ } | Accumulated_heat { limit_joules = maximum; _ }
        | Duration_leads { maximum; _ } ->
          [ 0., "0"; 0.5, Printf.sprintf "%.2g" (0.5 *. maximum); 1., Printf.sprintf "%.2g" maximum ]
        | Interval_difference { curve = { largest_gap = 0.; _ }; _ } -> [ 0.5, "0" ]
        | Interval_difference { curve = { largest_gap; _ }; _ } ->
          [ 0., Printf.sprintf "%.2g" (-.largest_gap); 0.5, "0"; 1., Printf.sprintf "%+.2g" largest_gap ]
        | Forecast _ | Comparison _ -> [ 0., "0%"; 0.5, "50%"; 1., "100%" ] in
      List.iter (fun (fraction, label) ->
        let row = y fraction in
        Plot.line ctx left row (right width) row;
        ctx##fillText (Js.string label) (n (left -. 5.)) (n (row +. 4.)))
        grid;
      ctx##fillText (Js.string end_label) (n (right width)) (n (height -. 6.));
      ctx##.textAlign := Js.string "left";
      ctx##fillText (Js.string "0") (n left) (n (height -. 6.));
      let trace ?(count = segments) color pattern fraction =
        ctx##.strokeStyle := Js.string color;
        ctx##.lineWidth := n 1.7;
        Plot.set_dash ctx pattern;
        ctx##beginPath;
        ctx##moveTo (n (x 0.)) (n (y (fraction 0)));
        for index = 1 to count do
          ctx##lineTo (n (x (float_of_int index /. float_of_int count))) (n (y (fraction index)))
        done;
        ctx##stroke
      in
      let spin index = samples.(index).Tides.spin_remaining in
      let power index = samples.(index).Tides.power_remaining in
      let heat index = samples.(index).Tides.heat_fraction in
      (match curves with
       | Forecast _ ->
         trace primary_color [||] spin;
         trace "#ffd27f" [| 5.; 3. |] power;
         trace "#b4a5ff" [| 2.; 3. |] heat
       | Comparison { relaxation_ratio; _ } ->
         trace primary_color [||] spin;
         trace comparison_color [| 5.; 3. |] (exponential end_time relaxation_ratio)
       | Heating_power { relaxation_ratio; primary_fraction; comparison_fraction; _ } ->
         trace primary_color [||] (fun index -> primary_fraction *. power index);
         trace comparison_color [| 5.; 3. |] (fun index ->
           comparison_fraction *. exponential end_time (2. *. relaxation_ratio) index)
       | Accumulated_heat { relaxation_ratio; _ } ->
         trace primary_color [||] heat;
         trace comparison_color [| 5.; 3. |] (fun index ->
           if index = 0 then 0. else -.expm1 (-2. *. end_time *. progress index *. relaxation_ratio))
       | Duration_leads { samples; maximum; _ } ->
         let lead select index =
           if maximum = 0. then 0. else lead_magnitude (select samples.(index).Tides.model_peaks) /. maximum in
         trace ~count:Tides.heat_duration_steps primary_color [||] (lead (fun peaks -> peaks.Tides.primary_maximum));
         trace ~count:Tides.heat_duration_steps comparison_color [| 5.; 3. |]
           (lead (fun peaks -> peaks.Tides.comparison_maximum))
       | Interval_difference { curve; _ } ->
         ctx##.strokeStyle := Js.string "#ffd27f";
         ctx##.lineWidth := n 1.7;
         Plot.set_dash ctx [||];
         Plot.stroke_path ctx ~first:0 ~last:Tides.preview_steps (fun index ->
           Option.map (fun gap -> sample_x index, gap_row curve gap) curve.differences.(index)));
      ctx##.lineWidth := n 1.;
      let cursor_fraction = match curves with
        | Interval_difference { start_fraction; _ } -> start_fraction
        | Duration_leads _ -> Some (duration_progress step)
        | _ -> Some (float_of_int step /. float_of_int Tides.preview_steps) in
      Plot.set_dash ctx [||];
      ctx##.strokeStyle := Js.string "#c7d5e2";
      Option.iter (fun fraction -> let column = x fraction in Plot.line ctx column top column bottom) cursor_fraction;
      let mark color x1 y1 x2 y2 =
        ctx##.strokeStyle := Js.string color;
        Plot.set_dash ctx [| 4.; 3. |];
        Plot.line ctx x1 y1 x2 y2;
        Plot.set_dash ctx [||]
      in
      let mark_column fraction =
        let column = x fraction in
        mark "#ffad9d" column top column bottom
      in
      let mark_target color target =
        let row = y target.fraction in
        mark color left row (right width) row;
        let dot color radius fraction =
          ctx##.fillStyle := Js.string color;
          Plot.circle ctx (x fraction) row radius;
          ctx##fill in
        Option.iter (dot primary_color 4.) target.primary_time_fraction;
        Option.iter (dot comparison_color 2.5) target.second_time_fraction
      in
      match curves with
      | Forecast target -> Option.iter (fun time -> mark_column (time /. end_time)) target
      | Heating_power { crossing_fraction; _ } -> Option.iter mark_column crossing_fraction
      | Accumulated_heat { peak_fraction; target; _ } ->
        Option.iter mark_column peak_fraction;
        Option.iter (mark_target "#b4a5ff") target
      | Interval_difference { curve; balance_fraction; _ } ->
        Option.iter (fun fraction ->
          let column = x fraction in
          mark "#b4a5ff" column top column bottom;
          ctx##.fillStyle := Js.string "#b4a5ff";
          Plot.circle ctx column (y 0.5) 3.5;
          ctx##fill) balance_fraction;
        let peak color (point : Tides.heat_interval_peak) =
          ctx##.fillStyle := Js.string color;
          Plot.circle ctx (sample_x point.step) (gap_row curve point.gap_joules) 3.5;
          ctx##fill in
        Option.iter (peak primary_color) curve.peaks.primary_peak;
        Option.iter (peak comparison_color) curve.peaks.comparison_peak
      | Comparison { target; _ } -> Option.iter (mark_target "#ffad9d") target
      | Duration_leads { best_lengths; maximum; _ } ->
        let dot color (peak : Tides.heat_duration_peak) =
          ctx##.fillStyle := Js.string color;
          Plot.circle ctx (x (duration_progress peak.duration_step)) (y (peak.lead_joules /. maximum)) 3.5;
          ctx##fill in
        Option.iter (dot primary_color) best_lengths.primary_duration_peak;
        Option.iter (dot comparison_color) best_lengths.comparison_duration_peak)

let step_at ?(steps = Tides.preview_steps) plot (event : Dom_html.mouseEvent Js.t) =
  let bounds = (canvas plot)##getBoundingClientRect in
  let width = Js.float_of_number bounds##.right -. Js.float_of_number bounds##.left in
  if width <= 80. then None
  else
    let column = Js.float_of_number event##.clientX -. Js.float_of_number bounds##.left in
    let progress = max 0. (min 1. ((column -. plot.left) /. (right width -. plot.left))) in
    Some (int_of_float (Float.round (float_of_int steps *. progress)))
