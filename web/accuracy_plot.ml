open Js_of_ocaml
open Orbit

let n = Js.number_of_float
let coarse_color = "#ffd27f"
let coarse_pattern = [| 7.; 4. |]
let fine_color = "#79f2c1"
let reference_color = "#b3c8de"
let sweep_color = "#82c2ff"
let rk4_color = "#fa97be"
let rk4_pattern = [| 6.; 4. |]

let path ctx ~last color pattern point =
  ctx##.strokeStyle := Js.string color;
  ctx##.lineWidth := n 2.;
  Plot.set_dash ctx pattern;
  Plot.stroke_path ctx ~first:0 ~last point;
  Plot.set_dash ctx [||]

let marker ctx color radius (x, y) =
  ctx##.fillStyle := Js.string color;
  Plot.circle ctx x y radius;
  ctx##fill

let distance_tick value =
  if value >= 1e9 then Printf.sprintf "%.3gB" (value /. 1e9)
  else if value >= 1e6 then Printf.sprintf "%.3gM" (value /. 1e6)
  else if value >= 1000. then Printf.sprintf "%.3gk" (value /. 1000.)
  else Printf.sprintf "%.0f" value

let last_frame (result : Accuracy.result) = function
  | Some (returned : Accuracy.retrace) -> Array.length returned.coarse_return.samples - 1
  | None -> Array.length result.reference - 1

let orbit (result : Accuracy.result) ~retrace ~frame =
  Plot.draw_on "accuracy-orbit" (fun ctx width height ->
    let last = last_frame result retrace in
    let coarse_position, fine_position, reference_frame = match retrace with
      | None ->
        (fun index -> result.coarse.readings.(index).position),
        (fun index -> result.fine.readings.(index).position), frame
      | Some (retrace : Accuracy.retrace) ->
        (fun index -> retrace.coarse_return.samples.(index).returned_position),
        (fun index -> retrace.fine_return.samples.(index).returned_position), last - frame in
    let bound (min_x, max_x, min_y, max_y) (point : Physics.vector) =
      min min_x point.x, max max_x point.x, min min_y point.y, max max_y point.y in
    let limits = Array.fold_left bound (0., 0., 0., 0.) result.reference in
    let extend limits position =
      let bounds = ref limits in
      for index = 0 to last do bounds := bound !bounds (position index) done;
      !bounds in
    let min_x, max_x, min_y, max_y = extend (extend limits coarse_position) fine_position in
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
    let coarse index = screen (coarse_position index) in
    let fine index = screen (fine_position index) in
    let exact index = screen result.reference.(index) in
    path ctx ~last fine_color [||] (fun index -> Some (fine index));
    path ctx ~last coarse_color coarse_pattern (fun index -> Some (coarse index));
    path ctx ~last:Accuracy.intervals_per_orbit reference_color [| 2.; 4. |] (fun index -> Some (exact index));
    marker ctx "#fff1b8" 5. (star_x, star_y);
    marker ctx reference_color 6. (exact reference_frame);
    marker ctx coarse_color 4.5 (coarse frame);
    marker ctx fine_color 3. (fine frame))

let error_chart (result : Accuracy.result) ~metric ~return_view ~retrace ~frame =
  Plot.draw_on "accuracy-error" (fun ctx width height ->
    let last = last_frame result retrace in
    let coarse, fine, peak, signed, left, tick = match retrace with
      | Some (retrace : Accuracy.retrace) when return_view = Accuracy.Error_growth ->
        Accuracy.return_growth retrace.coarse_return, Accuracy.return_growth retrace.fine_return,
        max retrace.coarse_return.growth_peak_magnitude retrace.fine_return.growth_peak_magnitude,
        true, 76., (fun value -> if value < 1. then Printf.sprintf "%.2g" value else distance_tick value)
      | Some (retrace : Accuracy.retrace) ->
        let sample (run : Accuracy.return_run) index = run.samples.(index).position_error in
        let peak (run : Accuracy.return_run) = sample run run.return_peak_frame in
        let tick au =
          let meters = 1000. *. Materials.kilometers au in
          if meters < 1. then Printf.sprintf "%.2g" meters else distance_tick meters in
        (fun index -> Some (sample retrace.coarse_return index)),
        (fun index -> Some (sample retrace.fine_return index)),
        max (peak retrace.coarse_return) (peak retrace.fine_return), false, 76., tick
      | None ->
        let sample (run : Accuracy.run) index = Accuracy.error_value metric run.readings.(index) in
        let magnitude run = Option.value (Accuracy.peak_magnitude metric run) ~default:0. in
        let left, tick = match metric with
          | Accuracy.Eccentricity -> 76., Printf.sprintf "%.2g"
          | Accuracy.Energy_change | Accuracy.Angular_momentum_change -> 76., Printf.sprintf "%.2g%%"
          | _ -> 62., (fun value -> distance_tick (Materials.kilometers value)) in
        sample result.coarse, sample result.fine, max (magnitude result.coarse) (magnitude result.fine),
        (metric <> Accuracy.Distance && metric <> Accuracy.Kepler_phase), left, tick in
    let ceiling = if peak = 0. then 1e-12 else 1.05 *. peak in
    let floor = if signed then -.ceiling else 0. in
    let right_margin = if last = Accuracy.intervals_per_orbit then 22. else 31. in
    let right = width -. right_margin and top = 16. and bottom = height -. 33. in
    let x index = left +. (right -. left) *. float_of_int index /. float_of_int last in
    let y error = bottom -. (bottom -. top) *. (error -. floor) /. (ceiling -. floor) in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    List.iter (fun error ->
      let py = y error in
      ctx##.strokeStyle := Js.string (if signed && error = 0. then "#65798e" else "#2b3a49");
      Plot.line ctx left py right py;
      let sign = if error < 0. then "−" else if signed && error > 0. then "+" else "" in
      label (sign ^ tick (abs_float error)) (left -. 8.) (py +. 4.))
      (if signed then [ floor; 0.; ceiling ] else [ 0.; ceiling *. 0.5; ceiling ]);
    ctx##.textAlign := Js.string "center";
    let sections = min last (if last <= Accuracy.intervals_per_orbit then 2 else 4) in
    List.iter (fun index ->
      let px = x index in
      Plot.line ctx px top px bottom;
      label (Printf.sprintf "%.0f d" (Accuracy.elapsed_days index)) px (height -. 10.))
      (List.init (sections + 1) (fun section -> section * last / sections));
    let series sample index = Option.map (fun value -> x index, y value) (sample index) in
    path ctx ~last fine_color [||] (series fine);
    path ctx ~last coarse_color coarse_pattern (series coarse);
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string reference_color;
    Plot.set_dash ctx [| 3.; 3. |];
    Plot.line ctx (x frame) top (x frame) bottom;
    Plot.set_dash ctx [||];
    Option.iter (marker ctx coarse_color 4.) (series coarse frame);
    Option.iter (marker ctx fine_color 3.5) (series fine frame))

let phase_colors = [| "#82c2ff"; "#ffd27f"; "#79f2c1"; "#fa97be"; "#c4a6ff"; "#ff9d82"; "#75dfdf"; "#ccdf8a" |]
let phase_color orbit = phase_colors.(orbit)

let phase_chart id cycles ~signed ~magnitude ~current =
  Plot.draw_on id (fun ctx width height ->
    let peak = if magnitude = 0. then 1e-12 else 1.05 *. magnitude in
    let left = 72. and right = width -. 22. and top = 15. and bottom = height -. 32. in
    let x angle = left +. (right -. left) *. angle /. 360. in
    let min_value = if signed then -.peak else 0. in
    let y value = bottom -. (bottom -. top) *. (value -. min_value) /. (peak -. min_value) in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.lineWidth := n 1.;
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    List.iter (fun rate ->
      let py = y rate in
      ctx##.strokeStyle := Js.string (if rate = 0. then "#65798e" else "#2b3a49");
      Plot.line ctx left py right py;
      let sign = if rate < 0. then "−" else if signed && rate > 0. then "+" else "" in
      let value = abs_float rate in
      label (sign ^ (if value < 1. then Printf.sprintf "%.2g" value else distance_tick value)) (left -. 8.) (py +. 4.))
      (if signed then [ -.peak; 0.; peak ] else [ 0.; peak *. 0.5; peak ]);
    ctx##.textAlign := Js.string "center";
    ctx##.strokeStyle := Js.string "#2b3a49";
    for quadrant = 0 to 4 do
      let angle = quadrant * 90 in
      let px = x (float_of_int angle) in
      Plot.line ctx px top px bottom;
      label (Printf.sprintf "%d°" angle) px (height -. 10.)
    done;
    let point (sample : Accuracy.phase_sample) = x sample.angle, y sample.value in
    List.iter (fun (_, sample) ->
      let px, _ = point sample in
      ctx##.strokeStyle := Js.string reference_color;
      Plot.set_dash ctx [| 3.; 3. |];
      Plot.line ctx px top px bottom;
      Plot.set_dash ctx [||]) current;
    Array.iteri (fun orbit (cycle : Accuracy.phase_cycle) ->
      let last = Array.length cycle.points - 1 in
      let color = phase_color orbit in
      if last = 0 then marker ctx color 3.5 (point cycle.points.(0))
      else path ctx ~last color [||] (fun index -> Some (point cycle.points.(index)))) cycles;
    List.iter (fun (orbit, sample) ->
      marker ctx reference_color 5.5 (point sample);
      marker ctx (phase_color orbit) 4. (point sample)) current)

let turnaround_chart samples ~turnaround =
  Plot.draw_on "accuracy-turnaround-chart" (fun ctx width height ->
    let final_position (sample : Accuracy.return_sample) = 1000. *. Materials.kilometers sample.position_error in
    let peak = Array.fold_left (fun peak (sample : Accuracy.turnaround_sample) ->
      max peak (max (final_position sample.coarse_end) (final_position sample.fine_end))) 0. samples in
    let last = Array.length samples - 1 in
    let end_frame = samples.(last).turn_frame in
    let ceiling = if peak = 0. then 1e-12 else 1.08 *. peak in
    let left = 67. and right = width -. 18. and top = 15. and bottom = height -. 32. in
    let x frame = left +. (right -. left) *. float_of_int frame /. float_of_int end_frame in
    let y error = bottom -. (bottom -. top) *. error /. ceiling in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    List.iter (fun error ->
      let py = y error in
      Plot.line ctx left py right py;
      let tick = if error > 0. && error < 1. then Printf.sprintf "%.2g" error else distance_tick error in
      label tick (left -. 8.) (py +. 4.)) [ 0.; ceiling *. 0.5; ceiling ];
    ctx##.textAlign := Js.string "center";
    for quarter = 0 to 4 do
      let frame = quarter * end_frame / 4 in
      let px = x frame in
      Plot.line ctx px top px bottom;
      let orbits = float_of_int frame /. float_of_int Accuracy.intervals_per_orbit in
      label (Printf.sprintf "%.2g" orbits) px (height -. 10.)
    done;
    ctx##.strokeStyle := Js.string reference_color;
    Plot.set_dash ctx [| 3.; 3. |];
    Plot.line ctx (x turnaround) top (x turnaround) bottom;
    Plot.set_dash ctx [||];
    let series color pattern select =
      let point (sample : Accuracy.turnaround_sample) =
        x sample.turn_frame, y (final_position (select sample)) in
      path ctx ~last color pattern (fun index -> Some (point samples.(index)));
      Array.iter (fun (sample : Accuracy.turnaround_sample) ->
        marker ctx color (if sample.turn_frame = turnaround then 5.5 else 3.) (point sample)) samples in
    series fine_color [||] (fun sample -> sample.fine_end);
    series coarse_color coarse_pattern (fun sample -> sample.coarse_end))

let eccentricity_chart samples ~component ~active =
  Plot.draw_on "accuracy-eccentricity-chart" (fun ctx width height ->
    let signed = component <> Accuracy.Total in
    let knee = 1000. in
    let scale value =
      let units = abs_float value /. knee in
      Float.copy_sign (if units <= 1. then units else 1. +. log10 units) value in
    let unscale layer = if layer <= 1. then knee *. layer else knee *. (10. ** (layer -. 1.)) in
    let scaled peaks = scale (Accuracy.component_peak component peaks).value in
    let peak = Array.fold_left (fun peak (sample : Accuracy.kepler_eccentricity_sample) ->
      max peak (max (abs_float (scaled sample.leapfrog_peaks)) (abs_float (scaled sample.rk4_peaks)))) 0. samples in
    let ceiling = if peak = 0. then 1. else 1.08 *. peak in
    let floor = if signed then -.ceiling else 0. in
    let left = 68. and right = width -. 18. and top = 16. and bottom = height -. 33. in
    let last = Array.length samples - 1 in
    let max_eccentricity = Accuracy.eccentricity samples.(last).shape in
    let x shape = left +. (right -. left) *. Accuracy.eccentricity shape /. max_eccentricity in
    let y value = bottom -. (bottom -. top) *. (value -. floor) /. (ceiling -. floor) in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.lineWidth := n 1.;
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    let layers = int_of_float (Float.floor ceiling) in
    let spacing = max 1 ((layers + 2) / 3) in
    let levels = if layers = 0 then [ ceiling *. 0.5; ceiling ]
      else List.init (layers / spacing) (fun index -> float_of_int ((index + 1) * spacing)) in
    let ticks = if signed then List.rev_map Float.neg levels @ (0. :: levels) else 0. :: levels in
    List.iter (fun layer ->
      let py = y layer in
      ctx##.strokeStyle := Js.string (if layer = 0. then "#65798e" else "#2b3a49");
      Plot.line ctx left py right py;
      let sign = if layer < 0. then "−" else if signed && layer > 0. then "+" else "" in
      label (sign ^ distance_tick (unscale (abs_float layer))) (left -. 8.) (py +. 4.)) ticks;
    ctx##.textAlign := Js.string "center";
    ctx##.strokeStyle := Js.string "#2b3a49";
    Array.iter (fun (sample : Accuracy.kepler_eccentricity_sample) ->
      let px = x sample.shape in
      Plot.line ctx px top px bottom;
      label (Accuracy.shape_key sample.shape) px (height -. 10.)) samples;
    ctx##.strokeStyle := Js.string reference_color;
    Plot.set_dash ctx [| 3.; 3. |];
    Plot.line ctx (x active) top (x active) bottom;
    Plot.set_dash ctx [||];
    let series color pattern peaks =
      let point (sample : Accuracy.kepler_eccentricity_sample) = x sample.shape, y (scaled (peaks sample)) in
      path ctx ~last color pattern (fun index -> Some (point samples.(index)));
      Array.iter (fun (sample : Accuracy.kepler_eccentricity_sample) ->
        marker ctx color (if sample.shape = active then 5.5 else 3.5) (point sample)) samples in
    series sweep_color [||] (fun sample -> sample.leapfrog_peaks);
    series rk4_color rk4_pattern (fun sample -> sample.rk4_peaks))

let tolerance_chart (leapfrog, rk4) ~horizon ~limit =
  Plot.draw_on "accuracy-tolerance-chart" (fun ctx width height ->
    let thresholds = Array.to_list leapfrog @ Array.to_list rk4
      |> List.filter_map (fun (point : Accuracy.tolerance_breakpoint) ->
        if point.tolerance_km > 0. then Some (log10 point.tolerance_km) else None) in
    let minimum = List.fold_left min infinity thresholds in
    let maximum = List.fold_left max neg_infinity thresholds in
    let padding = max 0.15 (0.08 *. (maximum -. minimum)) in
    let low = if thresholds = [] then -1. else minimum -. padding in
    let high = if thresholds = [] then 1. else maximum +. padding in
    let base = 120 * Accuracy.orbits horizon in
    let bottom_work = log10 (float_of_int base) -. 0.07 in
    let top_work = log10 (float_of_int (32 * base)) +. 0.07 in
    let left = 62. and right = width -. 26. and top = 16. and bottom = height -. 33. in
    let x logarithm = left +. (right -. left) *. (logarithm -. low) /. (high -. low) in
    let y work = bottom -. (bottom -. top) *. (log10 (float_of_int work) -. bottom_work) /. (top_work -. bottom_work) in
    let x_tolerance value = if value > 0. then x (max low (min high (log10 value))) else left in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    for power = 0 to 5 do
      let work = base lsl power in
      let py = y work in
      Plot.line ctx left py right py;
      label (string_of_int work) (left -. 8.) (py +. 4.)
    done;
    ctx##.textAlign := Js.string "center";
    let first = int_of_float (ceil low) and last = int_of_float (floor high) in
    let gap = max 1 ((last - first + 1) / (if width < 360. then 2 else 4) + 1) in
    let decades = if first <= last then
        List.init ((last - first) / gap + 1) (fun index -> float_of_int (first + index * gap))
      else [ (low +. high) *. 0.5 ] in
    List.iter (fun decade ->
      let px = x decade and km = 10. ** decade in
      Plot.line ctx px top px bottom;
      label (if km < 1. then Printf.sprintf "%.2g" km else distance_tick km) px (height -. 10.)) decades;
    ctx##.strokeStyle := Js.string reference_color;
    Plot.set_dash ctx [| 3.; 3. |];
    let active = x_tolerance limit in
    Plot.line ctx active top active bottom;
    Plot.set_dash ctx [||];
    if log10 limit < low then (
      ctx##.textAlign := Js.string "left";
      label "Below range" (left +. 6.) (top +. 14.))
    else if log10 limit > high then (
      ctx##.textAlign := Js.string "right";
      label "Above range" (right -. 6.) (top +. 14.));
    let series color dash points =
      let length = Array.length points in
      let plot (point : Accuracy.tolerance_breakpoint) = x_tolerance point.tolerance_km, y point.run.evaluations in
      let step index =
        let point = index / 2 in
        let _, py = plot points.(point) in
        if index mod 2 = 0 then Some (plot points.(point))
        else Some ((if point + 1 = length then right else fst (plot points.(point + 1))), py) in
      path ctx ~last:(2 * length - 1) color dash step;
      Array.iter (fun point -> marker ctx color 3.5 (plot point)) points in
    series sweep_color [||] leapfrog;
    series rk4_color rk4_pattern rk4)

let draw_horizon_bars id samples ~active =
  Plot.draw_on id (fun ctx width height ->
    let left = 42. and right = width -. 16. and top = 21. and bottom = height -. 33. in
    let count = Array.length samples in
    let group = (right -. left) /. float_of_int count in
    let center index = left +. (float_of_int index +. 0.5) *. group in
    let y orbits = bottom -. (bottom -. top) *. float_of_int orbits /. 8. in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    Array.iteri (fun index (shape, _, _) ->
      if shape = active then (
        ctx##.fillStyle := Js.string "#182a38";
        ctx##fillRect (n (center index -. group *. 0.47)) (n (top -. 8.)) (n (group *. 0.94)) (n (bottom -. top +. 15.)))) samples;
    ctx##.font := Js.string Plot.label_font;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.lineWidth := n 1.;
    ctx##.textAlign := Js.string "right";
    List.iter (fun orbits ->
      let py = y orbits in
      Plot.line ctx left py right py;
      label (string_of_int orbits) (left -. 8.) (py +. 4.)) [ 0; 1; 4; 8 ];
    ctx##.textAlign := Js.string "center";
    let bar_width = min 23. (group *. 0.3) in
    let bar color center = function
      | Some horizon ->
        let py = y (Accuracy.orbits horizon) in
        ctx##.fillStyle := Js.string color;
        ctx##fillRect (n (center -. bar_width *. 0.5)) (n py) (n bar_width) (n (bottom -. py))
      | None ->
        ctx##.strokeStyle := Js.string color;
        ctx##.lineWidth := n 2.;
        Plot.line ctx (center -. 4.) bottom (center +. 4.) bottom in
    Array.iteri (fun index (shape, leapfrog, rk4) ->
      let x = center index in
      bar sweep_color (x -. bar_width *. 0.65) leapfrog;
      bar rk4_color (x +. bar_width *. 0.65) rk4;
      ctx##.fillStyle := Js.string reference_color;
      label (Accuracy.shape_key shape) x (height -. 10.)) samples)

let horizon_sweep_chart samples ~active =
  let horizon = Option.map (fun (fit : Accuracy.longest_horizon_fit) -> fit.fit_horizon) in
  let rows = Array.map (fun (row : Accuracy.eccentricity_horizon_sample) ->
    row.shape, horizon row.leapfrog_longest, horizon row.rk4_longest) samples in
  draw_horizon_bars "accuracy-horizon-sweep-chart" rows ~active

let share_horizon_sweep_chart samples ~active =
  let horizon = Option.map (fun (fit : Accuracy.longest_share_fit) -> fit.fit_length) in
  let rows = Array.map (fun (row : Accuracy.eccentricity_share_horizon_sample) ->
    row.shape, horizon row.leapfrog_longest_share, horizon row.rk4_longest_share) samples in
  draw_horizon_bars "accuracy-share-horizon-sweep-chart" rows ~active

let exposure_track ctx ~x ~last color y (exposure : Accuracy.tolerance_exposure) =
  ctx##.strokeStyle := Js.string color;
  ctx##.globalAlpha := n 0.55;
  ctx##.lineWidth := n 1.;
  Plot.line ctx (x 0) y (x last) y;
  ctx##.globalAlpha := n 1.;
  List.iter (fun (excursion : Accuracy.tolerance_excursion) ->
    let start = x excursion.crossing.frame in
    let finish = x (excursion.crossing.frame + excursion.interval_count) in
    ctx##.lineWidth := n 5.;
    Plot.line ctx start y finish y;
    marker ctx color 2.5 (start, y)) exposure.excursions;
  ctx##.lineWidth := n 2.;
  List.iter (fun (excursion : Accuracy.tolerance_excursion) ->
    Option.iter (fun (sample : Accuracy.phase_sample) ->
      marker ctx "#0d1620" 2.5 (x sample.frame, y);
      ctx##stroke) excursion.recovery) exposure.excursions

let replay_crossing_chart id (primary, comparison) ~disagreements ~last ~frame =
  Plot.draw_on id (fun ctx width height ->
    let left = 28. and right = width -. 28. and top = 10. and bottom = height -. 24. in
    let x index = left +. (right -. left) *. float_of_int index /. float_of_int last in
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "center";
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.lineWidth := n 1.;
    let sections = if last = Accuracy.intervals_per_orbit then 2 else 4 in
    for index = 0 to sections do
      let sample = index * last / sections in
      let tick = x sample in
      Plot.line ctx tick top tick bottom;
      ctx##fillText (Js.string (Printf.sprintf "%.0f d" (Accuracy.elapsed_days sample))) (n tick) (n (height -. 7.))
    done;
    let band = (bottom -. top) /. 2. in
    let primary_y = top +. 0.5 *. band and comparison_y = top +. 1.5 *. band in
    let highlight y =
      ctx##.fillStyle := Js.string "rgba(196, 166, 255, 0.45)";
      List.iter (fun (window : Accuracy.tolerance_disagreement) ->
        let start = x window.start_frame in
        ctx##fillRect (n start) (n (y -. 9.)) (n (x window.end_frame -. start)) (n 18.)) in
    Option.iter (fun (primary, comparison) ->
      highlight primary_y primary;
      highlight comparison_y comparison) disagreements;
    exposure_track ctx ~x ~last fine_color primary_y primary;
    exposure_track ctx ~x ~last sweep_color comparison_y comparison;
    path ctx ~last:1 "#efb477" [| 4.; 4. |]
      (fun index -> Some (x frame, if index = 0 then top else bottom)))

let crossing_chart samples ~active =
  Plot.draw_on "accuracy-crossing-chart" (fun ctx width height ->
    let left = 34. and right = width -. 18. and top = 12. and bottom = height -. 32. in
    let longest = float_of_int (Accuracy.intervals Accuracy.Eight_orbits) in
    let x frame = left +. (right -. left) *. float_of_int frame /. longest in
    let spacing = (bottom -. top) /. float_of_int (Array.length samples) in
    Array.iteri (fun index (horizon, _, _) ->
      if horizon = active then (
        ctx##.fillStyle := Js.string "#182a38";
        ctx##fillRect (n 0.) (n (top +. float_of_int index *. spacing)) (n width) (n spacing))) samples;
    ctx##.font := Js.string Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.textAlign := Js.string "center";
    for orbit = 0 to 8 do
      let tick = x (orbit * Accuracy.intervals_per_orbit) in
      Plot.line ctx tick top tick bottom;
      ctx##fillText (Js.string (string_of_int orbit)) (n tick) (n (height -. 10.))
    done;
    ctx##.textAlign := Js.string "right";
    Array.iteri (fun index (horizon, leapfrog, rk4) ->
      let center = top +. (float_of_int index +. 0.5) *. spacing in
      ctx##.fillStyle := Js.string reference_color;
      ctx##fillText (Js.string (string_of_int (Accuracy.orbits horizon))) (n (left -. 10.)) (n (center +. 4.));
      let line color y = Option.iter (exposure_track ctx ~x ~last:(Accuracy.intervals horizon) color y) in
      line sweep_color (center -. 8.) leapfrog;
      line rk4_color (center +. 8.) rk4) samples)

let draw_share_bars id samples ~active ~maximum =
  Plot.draw_on id (fun ctx width height ->
    let left = 43. and right = width -. 22. and top = 13. and bottom = height -. 33. in
    let x percent = left +. (right -. left) *. percent /. 100. in
    let band = (bottom -. top) /. float_of_int (Array.length samples) in
    let row_top index = top +. float_of_int index *. band in
    Array.iteri (fun index (label, _, _) ->
      if label = active then (
        ctx##.fillStyle := Js.string "#182a38";
        ctx##fillRect (n 0.) (n (row_top index)) (n width) (n band))) samples;
    ctx##.font := Js.string Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.textAlign := Js.string "center";
    List.iter (fun percent ->
      let tick = x (float_of_int percent) in
      Plot.line ctx tick top tick bottom;
      ctx##fillText (Js.string (Printf.sprintf "%d%%" percent)) (n tick) (n (height -. 10.))) [ 0; 25; 50; 75; 100 ];
    ctx##.textAlign := Js.string "right";
    Array.iteri (fun index (label, leapfrog, rk4) ->
      let center = row_top index +. band *. 0.5 in
      ctx##.fillStyle := Js.string reference_color;
      ctx##fillText (Js.string label) (n (left -. 10.)) (n (center +. 4.));
      let bar color y = function
        | None ->
          ctx##.strokeStyle := Js.string reference_color;
          ctx##.lineWidth := n 1.5;
          Plot.line ctx (left -. 3.) y (left +. 3.) y
        | Some percent when percent = 0. -> marker ctx color 3. (left, y)
        | Some percent ->
          let width = x percent -. left in
          ctx##.fillStyle := Js.string color;
          ctx##fillRect (n left) (n (y -. 4.)) (n (max 1. width)) (n 8.) in
      bar sweep_color (center -. 7.) leapfrog;
      bar rk4_color (center +. 7.) rk4) samples;
    Option.iter (fun percent ->
      let px = x percent in
      ctx##.lineWidth := n 1.5;
      ctx##.strokeStyle := Js.string "#efb477";
      Plot.set_dash ctx [| 4.; 4. |];
      Plot.line ctx px top px bottom;
      Plot.set_dash ctx [||]) maximum)

let exposure_sweep_chart samples ~active ~horizon =
  let share (result : Accuracy.exposure_fit) = Option.map (Accuracy.exposure_percent ~horizon) result.exposure in
  let rows = Array.map (fun (row : Accuracy.eccentricity_exposure_sample) ->
    Accuracy.shape_key row.shape, share row.leapfrog_exposure, share row.rk4_exposure) samples in
  draw_share_bars "accuracy-exposure-chart" rows ~active:(Accuracy.shape_key active) ~maximum:None

let share_horizon_chart samples ~active ~maximum =
  let share horizon (fit : Accuracy.share_horizon_fit) =
    match fit.share_outcome with
    | Above_share_work_cap -> None
    | _ -> Some (Accuracy.exposure_percent ~horizon fit.share_choice.work_exposure) in
  let rows = Array.map (fun (row : Accuracy.share_horizon_sample) ->
    let horizon = row.share_length in
    string_of_int (Accuracy.orbits horizon), share horizon row.leapfrog_share_horizon, share horizon row.rk4_share_horizon) samples in
  draw_share_bars "accuracy-share-horizon-chart" rows ~active:(string_of_int (Accuracy.orbits active)) ~maximum:(Some maximum)

let draw_work_curves id curves ~horizon ~force_budget ~target ~by_target =
  Plot.draw_on id (fun ctx width height ->
    let leapfrog, rk4 = if by_target then Accuracy.share_work_thresholds curves else curves in
    let base = Accuracy.force_evaluations Accuracy.Rk4 horizon 120 / 4 in
    let left = 50. and right = width -. 26. and top = 17. and bottom = height -. 33. in
    let log_work work = log (work /. float_of_int base) /. log 2. in
    let work_fraction logarithm = (logarithm +. 0.15) /. 5.3 in
    let share_fraction percent = percent /. 100. in
    let x fraction = left +. (right -. left) *. fraction in
    let y fraction = bottom -. (bottom -. top) *. fraction in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    let tick horizontal fraction value =
      if horizontal then (
        let px = x fraction in
        ctx##.textAlign := Js.string "center";
        Plot.line ctx px top px bottom;
        label value px (height -. 10.))
      else (
        let py = y fraction in
        ctx##.textAlign := Js.string "right";
        Plot.line ctx left py right py;
        label value (left -. 7.) (py +. 4.)) in
    ctx##.font := Js.string Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    List.iter (fun percent ->
      tick by_target (share_fraction (float_of_int percent)) (Printf.sprintf "%d%%" percent)) [ 0; 25; 50; 75; 100 ];
    for power = 0 to 5 do
      tick (not by_target) (work_fraction (float_of_int power)) (distance_tick (float_of_int (base lsl power)))
    done;
    let limit_line vertical color fraction =
      ctx##.strokeStyle := Js.string color;
      Plot.set_dash ctx [| 3.; 3. |];
      (if vertical then let px = x fraction in Plot.line ctx px top px bottom
       else let py = y fraction in Plot.line ctx left py right py);
      Plot.set_dash ctx [||] in
    Option.iter (fun percent -> limit_line by_target "#c4a6ff" (share_fraction percent)) target;
    Option.iter (fun cap ->
      let fraction = work_fraction (log_work (Int64.to_float cap)) in
      if fraction >= 0. && fraction <= 1. then limit_line (not by_target) "#efb477" fraction) force_budget;
    let series color dash points =
      let length = Array.length points in
      let plot (point : Accuracy.exposure_breakpoint) =
        let work = work_fraction (log_work (float_of_int point.work_run.evaluations)) in
        let share = share_fraction (Accuracy.exposure_percent ~horizon point.work_exposure) in
        if by_target then x share, y work else x work, y share in
      let step index =
        let point = index / 2 in
        let px, py = plot points.(point) in
        if index mod 2 = 0 then Some (px, py)
        else Some ((if point + 1 = length then right else fst (plot points.(point + 1))), py) in
      path ctx ~last:(2 * length - 1) color dash step;
      Array.iter (fun point -> marker ctx color 3.5 (plot point)) points in
    series sweep_color [||] leapfrog;
    series rk4_color [| 6.; 4. |] rk4)

let force_exposure_chart curves ~horizon ~force_budget =
  draw_work_curves "accuracy-force-exposure-chart" curves ~horizon ~force_budget ~target:None ~by_target:false

let share_cap_curve_chart curves ~horizon ~force_budget ~target ~by_target =
  draw_work_curves "accuracy-share-cap-curve-chart" curves ~horizon ~force_budget ~target ~by_target

let share_cost_cap_curve steps ~comparison ~cases ~force_budget =
  Plot.draw_on "accuracy-share-cost-cap-curve-chart" (fun ctx width height ->
    let left = 40. and right = width -. 24. and top = 16. and bottom = height -. 31. in
    let last_cap steps =
      if Array.length steps = 0 then 0 else (steps.(Array.length steps - 1) : Accuracy.share_cost_cap_step).cap_evaluations in
    let largest_cap = max (last_cap steps) (Option.fold ~none:0 ~some:last_cap comparison) in
    let spacing = float_of_int largest_cap /. 4. in
    let unit = 10. ** floor (log10 spacing) in
    let work_tick = max 1. (ceil (spacing /. unit) *. unit) in
    let count_tick = max 1 ((cases + 3) / 4) in
    let max_work = 4. *. work_tick in
    let x work = left +. (right -. left) *. work /. max_work in
    let y count = bottom -. (bottom -. top) *. float_of_int count /. float_of_int (4 * count_tick) in
    let label value px py = ctx##fillText (Js.string value) (n px) (n py) in
    ctx##.font := Js.string Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    for index = 0 to 4 do
      let work = float_of_int index *. work_tick and count = index * count_tick in
      let px = x work and py = y count in
      Plot.line ctx px top px bottom;
      Plot.line ctx left py right py;
      ctx##.textAlign := Js.string "center";
      label (distance_tick work) px (height -. 10.);
      ctx##.textAlign := Js.string "right";
      label (string_of_int count) (left -. 8.) (py +. 4.)
    done;
    let draw_steps color dash steps =
      let previous = ref 0 in
      let points = Array.to_list steps |> List.concat_map (fun (step : Accuracy.share_cost_cap_step) ->
        let work = float_of_int step.cap_evaluations and total = step.leapfrog_within + step.rk4_within in
        let count = !previous in
        previous := total;
        [ x work, y count; x work, y total ]) in
      let points = Array.of_list ((left, bottom) :: points @ [ right, y !previous ]) in
      path ctx ~last:(Array.length points - 1) color dash (fun index -> Some points.(index)) in
    draw_steps fine_color [||] steps;
    Option.iter (draw_steps sweep_color [| 6.; 4. |]) comparison;
    Option.iter (fun cap ->
      let work = Int64.to_float cap in
      if work <= max_work then (
        let px = x work in
        path ctx ~last:1 "#efb477" [| 4.; 4. |] (fun index -> Some (px, if index = 0 then top else bottom));
        let mark color points =
          let count = Accuracy.share_cost_cap_total_at ~force_cap:cap points in
          marker ctx color 4. (px, y count) in
        mark "#efb477" steps;
        Option.iter (mark sweep_color) comparison)) force_budget)

type work_bar = Measured of float | Missing | Filtered

let measured_bar = function Some value -> Measured value | None -> Missing

let draw_work_bars id samples ~active ~fallback_maximum ~force_budget ~tick_label =
  Plot.draw_on id (fun ctx width height ->
    let left = 43. and right = width -. 27. and top = 13. and bottom = height -. 33. in
    let value = function Measured work -> work | Missing | Filtered -> 0. in
    let maximum = Array.fold_left (fun work (_, leapfrog, rk4) ->
      max work (max (value leapfrog) (value rk4))) 0. samples in
    let maximum = if maximum = 0. then fallback_maximum else maximum in
    let spacing = maximum /. 4. in
    let unit = 10. ** floor (log10 spacing) in
    let tick_step = max 1. (ceil (spacing /. unit) *. unit) in
    let x work = left +. (right -. left) *. work /. (4. *. tick_step) in
    let band = (bottom -. top) /. float_of_int (Array.length samples) in
    let row_top index = top +. float_of_int index *. band in
    Array.iteri (fun index (label, _, _) ->
      if label = active then (
        ctx##.fillStyle := Js.string "#182a38";
        ctx##fillRect (n 0.) (n (row_top index)) (n width) (n band))) samples;
    ctx##.font := Js.string Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.textAlign := Js.string "center";
    for index = 0 to 4 do
      let work = tick_step *. float_of_int index in
      let px = x work in
      Plot.line ctx px top px bottom;
      ctx##fillText (Js.string (tick_label work)) (n px) (n (height -. 10.))
    done;
    ctx##.textAlign := Js.string "right";
    Array.iteri (fun index (label, leapfrog, rk4) ->
      let center = row_top index +. band *. 0.5 in
      ctx##.fillStyle := Js.string reference_color;
      ctx##fillText (Js.string label) (n (left -. 10.)) (n (center +. 4.));
      let bar color y = function
        | Measured 0. -> marker ctx color 3. (left, y)
        | Measured work ->
          let width = x work -. left in
          ctx##.fillStyle := Js.string color;
          ctx##fillRect (n left) (n (y -. 4.)) (n width) (n 8.)
        | Missing ->
          ctx##.strokeStyle := Js.string reference_color;
          ctx##.lineWidth := n 1.5;
          Plot.line ctx (left -. 3.) y (left +. 3.) y
        | Filtered -> () in
      bar sweep_color (center -. 7.) leapfrog;
      bar rk4_color (center +. 7.) rk4) samples;
    Option.iter (fun cap ->
      let work = Int64.to_float cap in
      if work <= 4. *. tick_step then (
        let px = x work in
        ctx##.lineWidth := n 1.5;
        ctx##.strokeStyle := Js.string "#efb477";
        Plot.set_dash ctx [| 4.; 4. |];
        Plot.line ctx px top px bottom;
        Plot.set_dash ctx [||])) force_budget)

let draw_required_work_bars id samples ~active ~fallback_maximum ~force_budget =
  let rows = Array.map (fun (label, leapfrog, rk4) ->
    label, measured_bar (Option.map float_of_int leapfrog), measured_bar (Option.map float_of_int rk4)) samples in
  draw_work_bars id rows ~active ~fallback_maximum:(float_of_int fallback_maximum) ~force_budget ~tick_label:distance_tick

let required_work (fit : Accuracy.share_fit) =
  if fit.meets_share then Some fit.chosen.work_run.evaluations else None

let share_target_chart samples ~active ~horizon =
  let rows = Array.map (fun (row : Accuracy.eccentricity_share_sample) ->
    Accuracy.shape_key row.shape, required_work row.leapfrog_share, required_work row.rk4_share) samples in
  draw_required_work_bars "accuracy-share-target-chart" rows ~active:(Accuracy.shape_key active)
    ~fallback_maximum:(Accuracy.force_evaluations Accuracy.Rk4 horizon 960) ~force_budget:None

let share_horizon_requirements_chart samples ~active ~force_budget =
  let label horizon = string_of_int (Accuracy.orbits horizon) in
  let rows = Array.map (fun (row : Accuracy.share_horizon_requirement) ->
    label row.required_length, required_work row.leapfrog_required, required_work row.rk4_required) samples in
  draw_required_work_bars "accuracy-share-requirements-chart" rows ~active:(label active)
    ~fallback_maximum:(Accuracy.force_evaluations Accuracy.Rk4 Accuracy.Eight_orbits 960) ~force_budget

let share_eccentricity_requirements_chart samples ~active ~horizon ~force_budget =
  let rows = Array.map (fun (shape, (row : Accuracy.share_horizon_requirement)) ->
    Accuracy.shape_key shape, required_work row.leapfrog_required, required_work row.rk4_required) samples in
  draw_required_work_bars "accuracy-eccentricity-requirements-chart" rows ~active:(Accuracy.shape_key active)
    ~fallback_maximum:(Accuracy.force_evaluations Accuracy.Rk4 horizon 960) ~force_budget

let share_cost_sweep_chart samples ~active ~rank_by =
  let measure = match rank_by with
    | Accuracy.Added_evaluations -> fun (cost : Accuracy.share_work_comparison) -> Option.map float_of_int cost.additional_evaluations
    | Accuracy.Percentage_increase -> fun cost -> Option.map Accuracy.share_cost_percent (Accuracy.share_cost_increase cost) in
  let bar = function Some cost -> measured_bar (measure cost) | None -> Filtered in
  let rows = Array.map (fun (label, leapfrog, rk4) -> label, bar leapfrog, bar rk4) samples in
  let fallback_maximum, tick_label = match rank_by with
    | Accuracy.Added_evaluations -> 4., distance_tick
    | Accuracy.Percentage_increase -> 100., Printf.sprintf "%.0f%%" in
  draw_work_bars "accuracy-share-cost-sweep-chart" rows ~active ~fallback_maximum ~force_budget:None ~tick_label

let share_horizon_curve_chart (leapfrog, rk4) ~target =
  Plot.draw_on "accuracy-share-horizon-curve-chart" (fun ctx width height ->
    let left = 42. and right = width -. 22. and top = 21. and bottom = height -. 33. in
    let x percent = left +. (right -. left) *. percent /. 100. in
    let y horizon = bottom -. (bottom -. top) *. float_of_int horizon /. 8. in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.font := Js.string Plot.label_font;
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.textAlign := Js.string "right";
    List.iter (fun count ->
      let py = y count in
      Plot.line ctx left py right py;
      label (string_of_int count) (left -. 8.) (py +. 4.)) [ 0; 1; 4; 8 ];
    ctx##.textAlign := Js.string "center";
    List.iter (fun percent ->
      let px = x (float_of_int percent) in
      Plot.line ctx px top px bottom;
      label (Printf.sprintf "%d%%" percent) px (height -. 10.)) [ 0; 25; 50; 75; 100 ];
    Option.iter (fun percent ->
      let px = x percent in
      ctx##.strokeStyle := Js.string "#efb477";
      Plot.set_dash ctx [| 4.; 4. |];
      Plot.line ctx px top px bottom;
      Plot.set_dash ctx [||]) target;
    let series color dash points =
      let length = Array.length points in
      let plot (point : Accuracy.share_horizon_breakpoint) =
        x point.minimum_percent, y (Accuracy.orbits point.qualified.fit_length) in
      let step index =
        let point = index / 2 in
        let px, py = plot points.(point) in
        if index mod 2 = 0 then Some (px, py)
        else Some ((if point + 1 = length then right else fst (plot points.(point + 1))), py) in
      if length > 0 then path ctx ~last:(2 * length - 1) color dash step;
      Array.iter (fun point -> marker ctx color 3.5 (plot point)) points in
    series sweep_color [||] leapfrog;
    series rk4_color [| 6.; 4. |] rk4)

let convergence samples ~other_samples ~solver ~horizon ~axis ~objective ~selected_steps ~budget_km ~force_budget =
  Plot.draw_on "accuracy-convergence" (fun ctx width height ->
    let last = Array.length samples - 1 in
    let position = objective = Accuracy.Position_error in
    let log_peak (sample : Accuracy.convergence_sample) =
      log10 (if position then Materials.kilometers sample.objective_peak else sample.objective_peak) in
    let measured = Array.map log_peak samples and other = Array.map log_peak other_samples in
    let order = float_of_int (Accuracy.solver_order solver) in
    let guide index = measured.(last) +. (float_of_int (last - index) *. order *. log10 2.) in
    let low = floor (Array.fold_left min (Array.fold_left min (guide last) measured) other) in
    let upper = if position then guide 0 else measured.(0) in
    let high = ceil (Array.fold_left max (Array.fold_left max upper measured) other) in
    let color, other_color, other_solver = match solver with
      | Accuracy.Leapfrog -> sweep_color, rk4_color, Accuracy.Rk4
      | Accuracy.Rk4 -> rk4_color, sweep_color, Accuracy.Leapfrog in
    let x_value method_ steps = match axis with
      | Accuracy.Steps_per_orbit -> steps
      | Accuracy.Force_evaluations -> Accuracy.force_evaluations method_ horizon steps in
    let steps = Array.to_list samples |> List.map (fun (sample : Accuracy.convergence_sample) -> sample.steps) in
    let ticks = match axis with
      | Accuracy.Steps_per_orbit -> steps
      | Accuracy.Force_evaluations ->
        List.concat_map (fun steps -> [ steps * Accuracy.orbits horizon; x_value Accuracy.Rk4 steps ]) steps
        |> List.sort_uniq Int.compare in
    let log_count count = log10 (float_of_int count) in
    let first_tick = log_count (List.hd ticks) in
    let last_tick = List.fold_left max 0 ticks |> log_count in
    let right_margin = if axis = Accuracy.Force_evaluations then 29. else 22. in
    let left = 62. and right = width -. right_margin and top = 16. and bottom = height -. 33. in
    let x count = left +. (right -. left) *. (log_count count -. first_tick) /. (last_tick -. first_tick) in
    let sample_x method_ index = x (x_value method_ samples.(index).steps) in
    let y log_error = bottom -. (bottom -. top) *. (log_error -. low) /. (high -. low) in
    let label value x y = ctx##fillText (Js.string value) (n x) (n y) in
    ctx##.lineWidth := n 1.;
    ctx##.strokeStyle := Js.string "#2b3a49";
    ctx##.fillStyle := Js.string reference_color;
    ctx##.font := Js.string Plot.label_font;
    ctx##.textAlign := Js.string "right";
    for tick = int_of_float low to int_of_float high do
      let power = float_of_int tick in
      let py = y power in
      Plot.line ctx left py right py;
      let value = 10. ** power in
      let tick = if not position then Printf.sprintf "%.2g%%" value
        else if value < 1. then Printf.sprintf "%.3g" value else distance_tick value in
      label tick (left -. 8.) (py +. 4.)
    done;
    ctx##.textAlign := Js.string "center";
    List.iter (fun tick ->
      let px = x tick in
      Plot.line ctx px top px bottom;
      label (string_of_int tick) px (height -. 10.)) ticks;
    Option.iter (fun budget ->
      let log_budget = log10 budget in
      let color = Js.string "#c4a6ff" in
      if log_budget >= low && log_budget <= high then (
        ctx##.strokeStyle := color;
        Plot.set_dash ctx [| 7.; 4. |];
        Plot.line ctx left (y log_budget) right (y log_budget);
        Plot.set_dash ctx [||])
      else (
        ctx##.fillStyle := color;
        ctx##.textAlign := Js.string "left";
        if log_budget < low then label "Budget below chart" (left +. 7.) (bottom -. 8.)
        else label "Budget above chart" (left +. 7.) (top +. 15.))) budget_km;
    Option.iter (fun budget ->
      let work = Int64.to_float budget in
      let log_work = log10 work in
      if axis = Accuracy.Force_evaluations && log_work >= first_tick && log_work <= last_tick then (
        ctx##.strokeStyle := Js.string "#efb477";
        Plot.set_dash ctx [| 7.; 4. |];
        let px = x (Int64.to_int budget) in
        Plot.line ctx px top px bottom;
        Plot.set_dash ctx [||])) force_budget;
    let point index = sample_x solver index, y measured.(index) in
    let other_point index = sample_x other_solver index, y other.(index) in
    let pattern = function Accuracy.Leapfrog -> [||] | Accuracy.Rk4 -> rk4_pattern in
    if position then
      path ctx ~last reference_color [| 2.; 4. |] (fun index -> Some (sample_x solver index, y (guide index)));
    path ctx ~last other_color (pattern other_solver) (fun index -> Some (other_point index));
    path ctx ~last color (pattern solver) (fun index -> Some (point index));
    Array.iteri (fun index (sample : Accuracy.convergence_sample) ->
      marker ctx other_color 3.5 (other_point index);
      let color, radius =
        if sample.steps = selected_steps then coarse_color, 5.5
        else if sample.steps = 2 * selected_steps then fine_color, 5.5
        else color, 4. in
      marker ctx color radius (point index)) samples)
