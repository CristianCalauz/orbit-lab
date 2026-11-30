open Js_of_ocaml
open Orbit
open Physics

let colors =
  [| "#ffd27f"; "#79f2c1"; "#b4a5ff"; "#ff9d9d"; "#82c2ff"; "#f5a5db"; "#e4ee87" |]

let color id = colors.(id mod Array.length colors)
let body_color body = if is_tracer body then "#82c2ff" else color body.id
let label_font = "500 12px 'Cascadia Mono', Consolas, monospace"
let element = "orbit-canvas"
let n = Js.number_of_float

type viewport =
  { width : float
  ; height : float
  ; scale : float
  ; center : vector
  ; followed : int option
  }

let canvas () =
  Option.bind
    (Js.Opt.to_option (Dom_html.document##getElementById (Js.string element)))
    (fun element -> Js.Opt.to_option (Dom_html.CoerceTo.canvas element))

let viewport (canvas : Dom_html.canvasElement Js.t) model bodies =
  let width = float_of_int canvas##.clientWidth in
  let height = float_of_int canvas##.clientHeight in
  let scale = min width height *. 0.37 *. model.Session.zoom /. Session.radial_extent model in
  let target =
    Option.bind model.Session.followed (fun id -> Array.find_opt (fun body -> body.id = id) bodies)
  in
  let center =
    match target with Some body -> body.position | None -> { x = 0.; y = 0. }
  in
  { width; height; scale; center; followed = Option.map (fun body -> body.id) target }

let screen_relative view position =
  (view.width *. 0.5 +. (position.x *. view.scale), view.height *. 0.5 -. (position.y *. view.scale))

let screen view position = screen_relative view (subtract position view.center)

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

let stroke_path ctx ~first ~last position =
  ctx##beginPath;
  let connected = ref false in
  for frame = first to last do
    match position frame with
    | None -> connected := false
    | Some (x, y) ->
      if !connected then ctx##lineTo (n x) (n y) else ctx##moveTo (n x) (n y);
      connected := true
  done;
  ctx##stroke

let grid ctx view =
  let cx, cy = screen view view.center in
  ctx##.strokeStyle := Js.string "#233241";
  ctx##.lineWidth := n 1.;
  let target = 48. /. view.scale in
  let magnitude = 10. ** floor (log10 target) in
  let multipliers = [ 1.; 2.; 2.5; 5.; 10. ] in
  let multiplier = List.find_opt (fun value -> value *. magnitude >= target) multipliers |> Option.value ~default:10. in
  let interval = multiplier *. magnitude in
  let unit = interval *. view.scale in
  let rings = min 30 (int_of_float (Float.hypot cx cy /. unit) + 1) in
  for i = 1 to rings do
    circle ctx cx cy (float_of_int i *. unit);
    ctx##stroke
  done;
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

let trail ctx view (replay : Session.replay) body selected =
  let position frame =
    let at body = Replay.position replay.track ~frame ~body in
    match at body.id, view.followed with
    | None, _ -> None
    | Some point, None -> Some (screen view point)
    | Some point, Some target ->
      Option.map (fun origin -> screen_relative view (subtract point origin)) (at target)
  in
  let first = max 0 (replay.index - 300) in
  ctx##.strokeStyle := Js.string (body_color body);
  ctx##.globalAlpha := n (if selected then 0.67 else 0.33);
  ctx##.lineWidth := n (if selected then 1.65 else 1.2);
  stroke_path ctx ~first ~last:replay.index position;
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

let marker ctx view ~time ~selected ~show_label body =
  let x, y = screen view body.position in
  let r = radius view body in
  let tint = Js.string (body_color body) in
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
      if body.spin <> 0. then (
        let angle = body.phase +. (body.spin *. time) in
        let offset = 0.61 *. r in
        ctx##.fillStyle := Js.string "#122338";
        circle ctx (x +. (offset *. cos angle)) (y -. (offset *. sin angle)) (max 1.3 (r *. 0.16));
        ctx##fill);
      if show_label then (
        ctx##.fillStyle := Js.string (if selected then "#ecfff6" else "#b8cad9");
        ctx##.font := Js.string label_font;
        ctx##.textAlign := Js.string (if x > view.width -. 110. then "right" else "left");
        let label_x = if x > view.width -. 110. then x -. r -. 11. else x +. r +. 11. in
        ctx##fillText (Js.string body.name) (n label_x) (n (y +. 4.));
        ctx##.textAlign := Js.string "left"))

let last_draw = ref None

let draw model =
  Option.iter
    (fun (canvas : Dom_html.canvasElement Js.t) ->
      let pixel_ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
      let sample = Session.current model in
      let view = viewport canvas model sample.bodies in
      let previous = !last_draw in
      let same =
        match previous with
        | Some (old_canvas, old_sample, old_view, old_ratio, old_selected, old_trails) ->
          canvas == old_canvas && sample == old_sample && view = old_view && pixel_ratio = old_ratio
          && model.Session.selected = old_selected && model.Session.trails = old_trails
        | None -> false
      in
      if not same && view.scale > 0. then (
        last_draw := Some (canvas, sample, view, pixel_ratio, model.selected, model.trails);
        let width = int_of_float (view.width *. pixel_ratio) in
        let height = int_of_float (view.height *. pixel_ratio) in
        if width <> canvas##.width then canvas##.width := width;
        if height <> canvas##.height then canvas##.height := height;
        let ctx = canvas##getContext Dom_html._2d_ in
        ctx##setTransform (n pixel_ratio) (n 0.) (n 0.) (n pixel_ratio) (n 0.) (n 0.);
        ctx##clearRect (n 0.) (n 0.) (n view.width) (n view.height);
        grid ctx view;
        let crowded = Array.length sample.bodies > 100 in
        let notable body = not (is_tracer body) && (not crowded || body.mass >= 1e-8) in
        (match model.mode with
         | Replay replay when model.trails ->
           Array.iter
             (fun body ->
               let selected = body.id = model.selected in
               if notable body || selected then trail ctx view replay body selected)
             sample.bodies
         | Setup | Replay _ -> ());
        tracer_points ctx view ~selected:model.selected sample.bodies;
        Array.iter
          (fun body ->
            let selected = body.id = model.selected in
            if selected || not (is_tracer body) then
              marker ctx view ~time:sample.time ~selected ~show_label:(selected || notable body) body)
          sample.bodies))
    (canvas ())

let pick model (event : Dom_html.mouseEvent Js.t) =
  match canvas () with
  | None -> None
  | Some canvas ->
    let bodies = (Session.current model).bodies in
    let view = viewport canvas model bodies in
    let bounds = canvas##getBoundingClientRect in
    let x = Js.float_of_number event##.clientX -. Js.float_of_number bounds##.left in
    let y = Js.float_of_number event##.clientY -. Js.float_of_number bounds##.top in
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
      None bodies
    |> Option.map fst
