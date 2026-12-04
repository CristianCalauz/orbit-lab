open Js_of_ocaml
open Orbit
open Physics

let colors =
  [| "#ffd27f"; "#79f2c1"; "#b4a5ff"; "#ff9d9d"; "#82c2ff"; "#f5a5db"; "#e4ee87" |]

let color id = colors.(id mod Array.length colors)
let body_color ~experiment body =
  if not (is_tracer body) then color body.id
  else match experiment with
    | Session.Lagrange when body.id = Lagrange.l1_probe_id -> "#ff9d9d"
    | Session.Flyby when body.id = Flyby.probe_id Ahead -> "#ff9d9d"
    | Session.Lagrange | Session.Flyby -> "#79e6ef"
    | Session.Sandbox -> "#82c2ff"
let label_font = "500 12px 'Cascadia Mono', Consolas, monospace"
let element = "orbit-canvas"
let n = Js.number_of_float

type viewport =
  { width : float
  ; height : float
  ; scale : float
  ; center : vector
  ; followed : int option
  ; rotation : Camera.frame option
  }

let canvas () =
  Option.bind
    (Js.Opt.to_option (Dom_html.document##getElementById (Js.string element)))
    (fun element -> Js.Opt.to_option (Dom_html.CoerceTo.canvas element))

let draw_on id draw =
  let canvas = Dom_html.getElementById_coerce id Dom_html.CoerceTo.canvas |> Option.get in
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

let dimensions (canvas : Dom_html.canvasElement Js.t) =
  float_of_int canvas##.clientWidth, float_of_int canvas##.clientHeight

let observe_dimensions canvas resized =
  if ResizeObserver.is_supported () then
    ignore (ResizeObserver.observe ~node:canvas ~f:(fun _ _ -> resized (dimensions canvas)) ())

let viewport (width, height) model (sample : sample) =
  let target =
    Option.bind model.Session.followed (fun id -> Array.find_opt (fun body -> body.id = id) sample.bodies)
  in
  let rotation = Option.bind model.rotation (fun pair -> Camera.frame_at pair (Session.body_position sample)) in
  let extent = Session.radial_extent ~rotating:(Option.is_some rotation) model in
  let scale = min width height *. 0.37 *. model.zoom /. extent in
  let center =
    match rotation, target with
    | Some frame, _ -> frame.origin
    | None, Some body -> body.position
    | None, None -> { x = 0.; y = 0. }
  in
  { width; height; scale; center; followed = Option.map (fun body -> body.id) target; rotation }

let screen_relative view position =
  (view.width *. 0.5 +. (position.x *. view.scale), view.height *. 0.5 -. (position.y *. view.scale))

let screen view position =
  screen_relative view
    (match view.rotation with Some frame -> Camera.local frame position | None -> subtract position view.center)

let radius view body =
  if is_tracer body then 1.8
  else
    let minimum = if body.mass > 0.1 then 9. else 4.5 in
    max minimum (min 28. (body.radius *. view.scale))

let circle ctx x y radius =
  ctx##beginPath;
  ctx##arc (n x) (n y) (n radius) (n 0.) (n (2. *. Float.pi)) Js._false

let line ctx from_x from_y to_x to_y =
  ctx##beginPath;
  ctx##moveTo (n from_x) (n from_y);
  ctx##lineTo (n to_x) (n to_y);
  ctx##stroke

let set_dash ctx pattern =
  let lengths = Js.array (Array.map n pattern) in
  ignore (Js.Unsafe.meth_call ctx "setLineDash" [| Js.Unsafe.inject lengths |])

let stroke_points ctx visit =
  ctx##beginPath;
  let connected = ref false in
  visit (function
    | None -> connected := false
    | Some (x, y) ->
      if !connected then ctx##lineTo (n x) (n y) else ctx##moveTo (n x) (n y);
      connected := true);
  ctx##stroke

let stroke_path ctx ~first ~last position =
  stroke_points ctx (fun draw ->
    for frame = first to last do
      draw (position frame)
    done)

let grid ?(rings = true) ctx view =
  let cx = view.width *. 0.5 and cy = view.height *. 0.5 in
  ctx##.strokeStyle := Js.string "#233241";
  ctx##.lineWidth := n 1.;
  let target = 48. /. view.scale in
  let magnitude = 10. ** floor (log10 target) in
  let multipliers = [ 1.; 2.; 2.5; 5.; 10. ] in
  let multiplier = List.find_opt (fun value -> value *. magnitude >= target) multipliers |> Option.value ~default:10. in
  let interval = multiplier *. magnitude in
  let unit = interval *. view.scale in
  if rings then (
    let count = min 30 (int_of_float (Float.hypot cx cy /. unit) + 1) in
    for i = 1 to count do
      circle ctx cx cy (float_of_int i *. unit);
      ctx##stroke
    done);
  line ctx cx 0. cx view.height;
  line ctx 0. cy view.width cy;
  ctx##.strokeStyle := Js.string "#5d758c";
  line ctx (cx -. 5.) cy (cx +. 5.) cy;
  line ctx cx (cy -. 5.) cx (cy +. 5.);
  let y = view.height -. 19. in
  line ctx 18. y (18. +. unit) y;
  line ctx 18. (y -. 4.) 18. (y +. 4.);
  line ctx (18. +. unit) (y -. 4.) (18. +. unit) (y +. 4.);
  ctx##.fillStyle := Js.string "#92a4b4";
  ctx##.font := Js.string label_font;
  let label =
    if interval < 0.01 then Printf.sprintf "%.0f km" (Materials.kilometers interval)
    else Printf.sprintf "%g AU" interval
  in
  ctx##fillText (Js.string label) (n 18.) (n (y -. 8.))

let grid_key = ref None

let draw_grid view ~rings ~pixel_ratio ~width ~height =
  let key = view.width, view.height, view.scale, pixel_ratio, rings in
  if !grid_key <> Some key then (
    let layer = Dom_html.getElementById_coerce "orbit-grid" Dom_html.CoerceTo.canvas |> Option.get in
    if layer##.width <> width then layer##.width := width;
    if layer##.height <> height then layer##.height := height;
    let ctx = layer##getContext Dom_html._2d_ in
    ctx##setTransform (n pixel_ratio) (n 0.) (n 0.) (n pixel_ratio) (n 0.) (n 0.);
    ctx##clearRect (n 0.) (n 0.) (n view.width) (n view.height);
    grid ~rings ctx view;
    grid_key := Some key)

let trail_projection view track rotation ~first ~last =
  let length = last - first + 1 in
  match rotation, view.rotation, view.followed with
  | Some pair, Some _, _ ->
    let frames = Array.init length (fun index ->
      Camera.frame_at pair (fun body -> Replay.position track ~frame:(first + index) ~body)) in
    fun frame point -> Option.map (fun basis -> screen_relative view (Camera.local basis point)) frames.(frame - first)
  | _, _, Some target ->
    let origins = Array.make length None in
    Replay.iter_positions track ~body:target ~first ~last
      (fun frame point -> origins.(frame - first) <- Some point);
    fun frame point -> Option.map (fun origin -> screen_relative view (subtract point origin)) origins.(frame - first)
  | _ -> fun _ point -> Some (screen view point)

let trail ctx track ~first ~last ~project ~experiment body selected =
  ctx##.strokeStyle := Js.string (body_color ~experiment body);
  ctx##.globalAlpha := n (if selected || (experiment <> Session.Sandbox && is_tracer body) then 0.8 else 0.33);
  ctx##.lineWidth := n (if selected then 1.65 else 1.2);
  stroke_points ctx (fun draw ->
    Replay.iter_positions track ~body:body.id ~first ~last (fun frame point -> draw (project frame point)));
  ctx##.globalAlpha := n 1.

let tracer_points ctx view ~selected bodies =
  ctx##.fillStyle := Js.string "#82c2ff";
  ctx##.globalAlpha := n 0.68;
  ctx##beginPath;
  Array.iter
    (fun body ->
      if is_tracer body && body.id <> selected then (
        let x, y = screen view body.position in
        if x >= -2. && x <= view.width +. 2. && y >= -2. && y <= view.height +. 2. then (
          ctx##moveTo (n (x +. 1.8)) (n y);
          ctx##arc (n x) (n y) (n 1.8) (n 0.) (n (2. *. Float.pi)) Js._false)))
    bodies;
  ctx##fill;
  ctx##.globalAlpha := n 1.

let marker ctx view ~time ~experiment ~selected ~show_label body =
  let x, y = screen view body.position in
  let r = if experiment <> Session.Sandbox && is_tracer body then 3. else radius view body in
  let tint = Js.string (body_color ~experiment body) in
  if x >= -30. && x <= view.width +. 30. && y >= -30. && y <= view.height +. 30. then (
      ctx##.strokeStyle := tint;
      ctx##.lineWidth := n 1.;
      ctx##.globalAlpha := n (if selected then 0.9 else 0.24);
      circle ctx x y (r +. 6.);
      ctx##stroke;
      ctx##.globalAlpha := n 1.;
      ctx##.fillStyle := tint;
      ctx##.shadowColor := tint;
      ctx##.shadowBlur := n (if selected then 15. else if show_label then 9. else 0.);
      circle ctx x y r;
      ctx##fill;
      ctx##.shadowBlur := n 0.;
      if not (is_tracer body) && (body.spin <> 0. || body.phase <> 0. || selected) then (
        let frame_angle = Option.fold ~none:0. ~some:(fun (frame : Camera.frame) -> atan2 frame.axis.y frame.axis.x) view.rotation in
        let angle = orientation_at ~time body -. frame_angle in
        let offset = 0.61 *. r in
        ctx##.fillStyle := Js.string "#122338";
        circle ctx (x +. (offset *. cos angle)) (y -. (offset *. sin angle)) (max 1.3 (r *. 0.16));
        ctx##fill);
      if show_label then (
        ctx##.fillStyle := Js.string (if selected then "#ecfff6" else "#b8cad9");
        ctx##.font := Js.string label_font;
        let near_edge = x > view.width -. 110. in
        let alignment, label_x, label_y =
          if near_edge && experiment = Session.Lagrange && Option.is_some view.rotation && body.id = Lagrange.secondary_id then
            "center", x, y +. r +. 16.
          else if near_edge then "right", x -. r -. 11., y +. 4.
          else "left", x +. r +. 11., y +. 4.
        in
        ctx##.textAlign := Js.string alignment;
        ctx##fillText (Js.string body.name) (n label_x) (n label_y);
        ctx##.textAlign := Js.string "left"))

let equilibrium_points ctx view ~reverse =
  ctx##.strokeStyle := Js.string "#a4b5c6";
  ctx##.fillStyle := Js.string "#cfdae5";
  ctx##.font := Js.string label_font;
  ctx##.lineWidth := n 1.;
  ctx##.textAlign := Js.string "center";
  List.iter (fun (label, point) ->
    let point = if reverse then scale (-1.) point else point in
    let x, y = screen_relative view point in
    circle ctx x y 7.;
    ctx##stroke;
    ctx##fillText (Js.string label) (n x) (n (y -. 12.)))
    [ "L1", Lagrange.l1; "L4", Lagrange.l4 ];
  ctx##.textAlign := Js.string "left"

let flyby_guides ctx view bodies =
  let find id = Array.find_opt (fun body -> body.id = id) bodies in
  match find Flyby.giant_id, find Flyby.sun_id with
  | Some giant, Some sun ->
    let x, y = screen view giant.position in
    ctx##.strokeStyle := Js.string "#60788c";
    ctx##.lineWidth := n 1.;
    set_dash ctx [| 4.; 5. |];
    circle ctx x y (Flyby.checkpoint_distance *. view.scale);
    ctx##stroke;
    set_dash ctx [||];
    let motion = subtract giant.velocity sun.velocity in
    let speed = norm motion in
    if speed > 0. then (
      let direction = scale (1. /. speed) motion in
      let cross = { x = -.direction.y; y = direction.x } in
      let at along across =
        screen view (add giant.position (add (scale along direction) (scale across cross)))
      in
      let start_x, start_y = at 0.006 0. in
      let tip_x, tip_y = at 0.034 0. in
      line ctx start_x start_y tip_x tip_y;
      List.iter (fun side ->
        let bx, by = at 0.028 side in
        line ctx bx by tip_x tip_y) [ -0.004; 0.004 ])
  | _ -> ()

let last_solar_paths = ref None

let solar_paths model =
  let bodies = model.Session.initial.bodies in
  match !last_solar_paths with
  | Some (old, paths) when old == bodies -> paths
  | _ ->
    let paths =
      match Session.sun model.preset bodies with
      | None -> []
      | Some reference ->
        Array.to_list bodies |> List.filter_map (fun body ->
          match Orbit_estimate.estimate ~reference body with
          | Some orbit when not (is_tracer body) && Option.is_some orbit.apoapsis ->
            Some (body.id, orbit, Orbit_estimate.curve orbit)
          | _ -> None)
    in
    last_solar_paths := Some (bodies, paths);
    paths

let solar_guides ctx view model (sample : sample) sun =
  let at point = screen view (add sun.position point) in
  List.iter (fun (id, (orbit : Orbit_estimate.t), points) ->
    if Array.exists (fun body -> body.id = id) sample.bodies then (
      let selected = model.Session.selected = id in
      ctx##.strokeStyle := Js.string (if selected then "#75ccaf" else "#637e96");
      ctx##.lineWidth := n (if selected then 1.45 else 1.);
      set_dash ctx [| 4.; 5. |];
      stroke_points ctx (fun draw -> Array.iter (fun point -> draw (Some (at point))) points);
      set_dash ctx [||];
      match orbit.periapsis, orbit.apoapsis, orbit.eccentricity with
      | Some near, Some far, Some eccentricity when selected && eccentricity >= 0.001 && near *. view.scale > 36. ->
        ctx##.font := Js.string label_font;
        ctx##.fillStyle := Js.string "#b5dfd4";
        ctx##.textAlign := Js.string "center";
        List.iter (fun (label, offset) ->
          let x, y = at (scale offset orbit.axis) in
          if x >= 35. && x <= view.width -. 35. && y >= 17. && y <= view.height -. 8. then (
            circle ctx x y 3.4;
            ctx##stroke;
            ctx##fillText (Js.string label) (n x) (n (y -. 9.))))
          [ "Perihelion", near; "Aphelion", -.far ];
        ctx##.textAlign := Js.string "left"
      | _ -> ()))
    (solar_paths model)

let last_draw = ref None
let observed_size = ref None

let draw model =
  Option.iter
    (fun (canvas : Dom_html.canvasElement Js.t) ->
      let pixel_ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
      let sample = Session.current model in
      let experiment = Session.experiment model in
      let sun = Session.sun model.preset sample.bodies in
      let probes = experiment <> Session.Sandbox in
      let size = match !observed_size with
        | Some (observed, size) when canvas == observed -> size
        | _ -> dimensions canvas in
      let view = viewport size model sample in
      let previous = !last_draw in
      let same =
        match previous with
        | Some (old_canvas, old_sample, old_view, old_ratio, old_selected, old_trails, old_experiment) ->
          canvas == old_canvas && sample == old_sample && view = old_view && pixel_ratio = old_ratio
          && model.Session.selected = old_selected && model.Session.trails = old_trails && experiment = old_experiment
        | None -> false
      in
      if not same && view.scale > 0. then (
        last_draw := Some (canvas, sample, view, pixel_ratio, model.selected, model.trails, experiment);
        let width = int_of_float (view.width *. pixel_ratio) in
        let height = int_of_float (view.height *. pixel_ratio) in
        draw_grid view ~rings:(Option.is_none sun) ~pixel_ratio ~width ~height;
        if width <> canvas##.width then canvas##.width := width;
        if height <> canvas##.height then canvas##.height := height;
        let ctx = canvas##getContext Dom_html._2d_ in
        ctx##setTransform (n pixel_ratio) (n 0.) (n 0.) (n pixel_ratio) (n 0.) (n 0.);
        ctx##clearRect (n 0.) (n 0.) (n view.width) (n view.height);
        (match experiment, model.rotation, view.rotation with
         | Session.Lagrange, Some pair, Some _ -> equilibrium_points ctx view ~reverse:(pair.primary = Lagrange.secondary_id)
         | Session.Flyby, _, _ -> flyby_guides ctx view sample.bodies
         | _ -> ());
        Option.iter (solar_guides ctx view model sample) sun;
        let crowded = Array.length sample.bodies > 100 in
        let notable body = not (is_tracer body) && (not crowded || body.mass >= 1e-8) in
        (match model.mode with
         | Replay replay when model.trails ->
           let last = replay.index in
           let first = if experiment = Session.Flyby then 0 else max 0 (last - 300) in
           let project = trail_projection view replay.track model.rotation ~first ~last in
           Array.iter
             (fun body ->
               let selected = body.id = model.selected in
               if (probes || notable body || selected) && (view.followed <> Some body.id || Option.is_some view.rotation) then
                 trail ctx replay.track ~first ~last ~project ~experiment body selected)
             sample.bodies
         | Setup | Replay _ -> ());
        if not probes then tracer_points ctx view ~selected:model.selected sample.bodies;
        Array.iter
          (fun body ->
            let selected = body.id = model.selected in
            if probes || selected || not (is_tracer body) then
              let overview_inner =
                model.preset = Scenario.Solar_system && model.zoom < 3.
                && body.id >= 1 && body.id <= 4 in
              let show_label = not overview_inner && ((selected && not probes) || notable body) in
              marker ctx view ~time:sample.time ~experiment ~selected ~show_label body)
          sample.bodies))
    (canvas ())

let observe_size ~model =
  Option.iter (fun canvas ->
    observe_dimensions canvas (fun size ->
      observed_size := Some (canvas, size);
      draw (model ())))
    (canvas ())

let click_view model (event : Dom_html.mouseEvent Js.t) =
  Option.map (fun canvas ->
    let sample = Session.current model in
    let view = viewport (dimensions canvas) model sample in
    let bounds = canvas##getBoundingClientRect in
    let x = Js.float_of_number event##.clientX -. Js.float_of_number bounds##.left in
    let y = Js.float_of_number event##.clientY -. Js.float_of_number bounds##.top in
    sample, view, x, y) (canvas ())

let orbit_position model ~parent event =
  Option.bind (click_view model event) (fun (sample, view, x, y) ->
    if view.scale <= 0. then None
    else Option.bind (Session.body_position sample parent) (fun position ->
      let parent_x, parent_y = screen view position in
      let dx = x -. parent_x and dy = parent_y -. y in
      let distance = Float.hypot dx dy /. view.scale in
      if distance <= 0. || not (Float.is_finite distance) then None
      else
        let rotation = Option.fold ~none:0. ~some:(fun (frame : Camera.frame) -> atan2 frame.axis.y frame.axis.x) view.rotation in
        let degrees = mod_float ((atan2 dy dx +. rotation) *. (180. /. Float.pi)) 360. in
        Some (distance, if degrees < 0. then degrees +. 360. else degrees)))

let pick model event =
  Option.bind (click_view model event) (fun (sample, view, x, y) ->
    Array.fold_left
      (fun candidate body ->
        let bx, by = screen view body.position in
        let distance = Float.hypot (x -. bx) (y -. by) in
        let hit_radius = if is_tracer body then 7. else max 14. (radius view body +. 5.) in
        if distance > hit_radius then candidate
        else
          match candidate with
          | Some (_, best_distance) when best_distance <= distance -> candidate
          | _ -> Some (body.id, distance))
      None sample.bodies
    |> Option.map fst)
