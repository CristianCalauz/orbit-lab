open Physics

type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type setup = { radius : radius; tilt : tilt; frame : int option }

let star_radius = 0.00465
let radius_key = function Small -> "0.6" | Jupiter -> "1" | Large -> "1.4"
let radius_of_key = function "0.6" -> Some Small | "1" -> Some Jupiter | "1.4" -> Some Large | _ -> None
let radius_factor = function Small -> 0.6 | Jupiter -> 1. | Large -> 1.4
let planet_radius radius = radius_factor radius *. 71_492. /. Materials.kilometers 1.
let tilt_key = function Edge_on -> "0" | Two -> "2" | Five_half -> "5.5" | Eight -> "8"
let tilt_of_key = function "0" -> Some Edge_on | "2" -> Some Two | "5.5" -> Some Five_half | "8" -> Some Eight | _ -> None
let degrees = function Edge_on -> 0. | Two -> 2. | Five_half -> 5.5 | Eight -> 8.

let intervals = 480
let midpoint = intervals / 2
let window_hours = 12.
let hours frame = window_hours *. float_of_int (frame - midpoint) /. float_of_int intervals
let default = { radius = Jupiter; tilt = Edge_on; frame = None }

let query setup =
  let base = "?transit=light-curve-v1&radius=" ^ radius_key setup.radius ^ "&tilt=" ^ tilt_key setup.tilt in
  match setup.frame with None -> base | Some frame -> base ^ "&frame=" ^ string_of_int frame

let from_query search =
  let fields = Query.parse search in
  if List.assoc_opt "transit" fields <> Some "light-curve-v1" then None
  else
    let read key parse = Option.bind (List.assoc_opt key fields) parse in
    let frame = read "frame" (fun value ->
      match int_of_string_opt value with
      | Some frame when string_of_int frame = value && frame >= 0 && frame <= intervals -> Some frame
      | _ -> None) in
    Some { radius = Option.value (read "radius" radius_of_key) ~default:default.radius
         ; tilt = Option.value (read "tilt" tilt_of_key) ~default:default.tilt
         ; frame
         }

let covered_fraction ~planet_ratio:r ~separation:d =
  let maximum = min 1. (r *. r) in
  if d >= 1. +. r || r <= 0. then 0.
  else if d <= abs_float (1. -. r) then maximum
  else
    let arc value = acos (max (-1.) (min 1. value)) in
    let d2 = d *. d and r2 = r *. r in
    let stellar_segment = arc ((d2 +. 1. -. r2) /. (2. *. d)) in
    let planet_segment = r2 *. arc ((d2 +. r2 -. 1.) /. (2. *. d *. r)) in
    let triangle = 0.5 *. sqrt (max 0. ((1. +. r -. d) *. (d +. 1. -. r) *. (d +. r -. 1.) *. (d +. 1. +. r))) in
    max 0. (min maximum ((stellar_segment +. planet_segment -. triangle) /. Float.pi))

type trajectory = vector array

let trajectory () =
  let year_hours = 365.25 *. 24. in
  let duration = window_hours /. year_hours in
  let distance = 0.05 and mass = 0.001 in
  let origin = { x = 0.; y = 0. } in
  let star =
    { id = 0; name = "Star"; mass = 1.; radius = star_radius
    ; position = origin; velocity = origin; spin = 0.; phase = 0. }
  in
  let _, tangent = circular_orbit ~around:star ~mass ~distance ~phase:0. in
  let phase = -.duration *. 0.5 *. tangent.y /. distance in
  let position, velocity = circular_orbit ~around:star ~mass ~distance ~phase in
  let planet =
    { id = 1; name = "Planet"; mass; radius = planet_radius Jupiter; position; velocity; spin = 0.; phase = 0. }
  in
  Physics.trajectory ~duration ~intervals ~max_step:(1. /. (240. *. year_hours)) (recenter [| star; planet |])
  |> Array.map (fun sample -> subtract sample.bodies.(1).position sample.bodies.(0).position)

type reading = { sky : vector; flux : float }
type moments = { ingress : int; deepest : int; egress : int; duration_hours : float }
type kind = Full | Grazing | Miss
type result = { samples : reading array; moments : moments option; depth : float; kind : kind }

let observe trajectory setup =
  let inclination = sin (degrees setup.tilt *. Float.pi /. 180.) in
  let ratio = planet_radius setup.radius /. star_radius in
  let samples = Array.map (fun position ->
    let sky = { x = position.y; y = position.x *. inclination } in
    let covered = if position.x > 0. then covered_fraction ~planet_ratio:ratio ~separation:(norm sky /. star_radius) else 0. in
    { sky; flux = 1. -. covered }) trajectory in
  let first = ref None and last = ref 0 and deepest = ref midpoint in
  Array.iteri (fun frame sample ->
    if sample.flux < 1. then (
      if Option.is_none !first then first := Some frame;
      last := frame;
      let best = samples.(!deepest).flux in
      if sample.flux < best || (sample.flux = best && abs (frame - midpoint) < abs (!deepest - midpoint))
      then deepest := frame)) samples;
  match !first with
  | None -> { samples; moments = None; depth = 0.; kind = Miss }
  | Some ingress ->
    let egress = !last in
    let threshold = star_radius *. (1. +. ratio) in
    let contact frame next =
      let before = norm samples.(frame).sky and after = norm samples.(next).sky in
      let fraction = max 0. (min 1. ((threshold -. before) /. (after -. before))) in
      hours frame +. fraction *. (hours next -. hours frame)
    in
    let start = contact (max 0 (ingress - 1)) ingress in
    let finish = contact egress (min intervals (egress + 1)) in
    let depth = 1. -. samples.(!deepest).flux in
    let kind = if norm samples.(!deepest).sky <= star_radius *. (1. -. ratio) then Full else Grazing in
    { samples; moments = Some { ingress; deepest = !deepest; egress; duration_hours = finish -. start }; depth; kind }
