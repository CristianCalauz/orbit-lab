open Js_of_ocaml
open Orbit

let n = Js.number_of_float
let original_color = "#ffd27f"
let modified_color = "#79f2c1"
let canvas id = Dom_html.getElementById_coerce id Dom_html.CoerceTo.canvas |> Option.get
let cache = ref None
let reset () = cache := None

let prepare canvas (view : Plot.viewport) ratio =
  let width = int_of_float (view.width *. ratio) and height = int_of_float (view.height *. ratio) in
  if canvas##.width <> width then canvas##.width := width;
  if canvas##.height <> height then canvas##.height := height;
  let ctx = canvas##getContext Dom_html._2d_ in
  ctx##setTransform (n ratio) (n 0.) (n 0.) (n ratio) (n 0.) (n 0.);
  ctx##clearRect (n 0.) (n 0.) (n view.width) (n view.height);
  ctx

let draw comparison ~frame =
  let cursor = canvas "maneuver-comparison-cursor" in
  let width = float_of_int cursor##.clientWidth and height = float_of_int cursor##.clientHeight in
  match Maneuver_comparison.bounds comparison with
  | Some { minimum; maximum } when width > 54. && height > 54. ->
    let dx = maximum.x -. minimum.x and dy = maximum.y -. minimum.y in
    let scale = min ((width -. 52.) /. max 1e-6 dx) ((height -. 52.) /. max 1e-6 dy) in
    let center : Physics.vector = { x = minimum.x +. (dx /. 2.); y = minimum.y +. (dy /. 2.) } in
    let view : Plot.viewport = { width; height; center; scale; followed = None; rotation = None } in
    let ratio = min 2. (max 1. (Js.float_of_number Dom_html.window##.devicePixelRatio)) in
    let last = Maneuver_comparison.available comparison in
    let unchanged =
      match !cache with
      | Some (previous, previous_last, previous_view, previous_ratio) ->
        previous == comparison && previous_last = last && previous_view = view && previous_ratio = ratio
      | None -> false
    in
    if not unchanged then (
      cache := Some (comparison, last, view, ratio);
      let ctx = prepare (canvas "maneuver-comparison-traces") view ratio in
      Plot.grid ctx view;
      let trace color pattern get_point =
        ctx##.strokeStyle := Js.string color;
        ctx##.lineWidth := n 1.7;
        Plot.set_dash ctx pattern;
        Plot.stroke_path ctx ~first:0 ~last (fun frame ->
          Option.map (Plot.screen view) (get_point (Maneuver_comparison.positions comparison ~frame)))
      in
      trace modified_color [||] (fun (pair : Maneuver_comparison.positions) -> pair.modified);
      trace original_color [| 5.; 4. |] (fun (pair : Maneuver_comparison.positions) -> pair.original);
      Plot.set_dash ctx [||]);
    let ctx = prepare cursor view ratio in
    let pair = Maneuver_comparison.positions comparison ~frame in
    let original = Option.map (Plot.screen view) pair.original in
    let modified = Option.map (Plot.screen view) pair.modified in
    ctx##.lineWidth := n 1.3;
    (match original, modified with
     | Some (ax, ay), Some (bx, by) ->
       ctx##.strokeStyle := Js.string "#a7b6c6";
       Plot.line ctx ax ay bx by
     | _ -> ());
    Option.iter (fun (x, y) ->
      ctx##.strokeStyle := Js.string original_color;
      Plot.circle ctx x y 6.5;
      ctx##stroke) original;
    Option.iter (fun (x, y) ->
      ctx##.fillStyle := Js.string modified_color;
      Plot.circle ctx x y 4.3;
      ctx##fill) modified
  | _ -> ()
