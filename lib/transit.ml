open Physics

type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type brightness = Uniform | Limb_darkening
type setup =
  { radius : radius; tilt : tilt; brightness : brightness; fit_overlay : bool; frame : int option }

let star_radius = 0.00465
let radius_key = function Small -> "0.6" | Jupiter -> "1" | Large -> "1.4"
let radius_of_key = function "0.6" -> Some Small | "1" -> Some Jupiter | "1.4" -> Some Large | _ -> None
let radius_factor = function Small -> 0.6 | Jupiter -> 1. | Large -> 1.4
let planet_radius radius = radius_factor radius *. 71_492. /. Materials.kilometers 1.
let tilt_key = function Edge_on -> "0" | Two -> "2" | Five_half -> "5.5" | Eight -> "8"
let tilt_of_key = function "0" -> Some Edge_on | "2" -> Some Two | "5.5" -> Some Five_half | "8" -> Some Eight | _ -> None
let degrees = function Edge_on -> 0. | Two -> 2. | Five_half -> 5.5 | Eight -> 8.
let brightness_key = function Uniform -> "uniform" | Limb_darkening -> "limb"
let brightness_of_key = function "uniform" -> Some Uniform | "limb" -> Some Limb_darkening | _ -> None
let coefficient = function Uniform -> 0. | Limb_darkening -> 0.6
let mu radius = sqrt (max 0. (1. -. (radius *. radius)))
let intensity brightness radius =
  let u = coefficient brightness in
  1. -. (u *. (1. -. mu radius))

let intervals = 480
let midpoint = intervals / 2
let window_hours = 12.
let hours frame = window_hours *. float_of_int (frame - midpoint) /. float_of_int intervals
let default = { radius = Jupiter; tilt = Edge_on; brightness = Uniform; fit_overlay = false; frame = None }

let query setup =
  let base = "?transit=light-curve-v1&radius=" ^ radius_key setup.radius ^ "&tilt=" ^ tilt_key setup.tilt in
  let base =
    match setup.brightness with Uniform -> base | mode -> base ^ "&brightness=" ^ brightness_key mode
  in
  let base = if setup.fit_overlay then base ^ "&fit=on" else base in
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
         ; brightness = Option.value (read "brightness" brightness_of_key) ~default:default.brightness
         ; fit_overlay = List.assoc_opt "fit" fields = Some "on"
         ; frame
         }

let acos_unit value = acos (max (-1.) (min 1. value))

let covered_fraction ~planet_ratio:r ~separation:d =
  let maximum = min 1. (r *. r) in
  if d >= 1. +. r || r <= 0. then 0.
  else if d <= abs_float (1. -. r) then maximum
  else
    let d2 = d *. d and r2 = r *. r in
    let stellar_segment = acos_unit ((d2 +. 1. -. r2) /. (2. *. d)) in
    let planet_segment = r2 *. acos_unit ((d2 +. r2 -. 1.) /. (2. *. d *. r)) in
    let triangle = 0.5 *. sqrt (max 0. ((1. +. r -. d) *. (d +. 1. -. r) *. (d +. r -. 1.) *. (d +. 1. +. r))) in
    max 0. (min maximum ((stellar_segment +. planet_segment -. triangle) /. Float.pi))

(* The integral of mu over the blocked region, divided by pi. The fully covered
   central disc is analytic. In the partial band, sin² maps the endpoints to
   zero Jacobian so the annular arc and stellar limb are smooth for Simpson's rule. *)
let blocked_mu ~planet_ratio:r ~separation:d =
  let full_radius = min 1. (max 0. (r -. d)) in
  let edge_mu = mu full_radius in
  let full = (2. /. 3.) *. (1. -. (edge_mu *. edge_mu *. edge_mu)) in
  let low = abs_float (d -. r) and high = min 1. (d +. r) in
  if high <= low then full
  else
    let span = high -. low in
    let step = Float.pi /. 128. in
    let sum = ref 0. in
    for i = 1 to 63 do
      let t = float_of_int i *. step in
      let sine = sin t in
      let radius = low +. (span *. sine *. sine) in
      let cosine = ((radius *. radius) +. (d *. d) -. (r *. r)) /. (2. *. radius *. d) in
      let angle = acos_unit cosine in
      let term = mu radius *. radius *. angle *. span *. sin (2. *. t) in
      let weight = if i mod 2 = 0 then 2. else 4. in
      sum := !sum +. (weight *. term)
    done;
    full +. (2. *. step *. !sum /. (3. *. Float.pi))

let dimming brightness ~planet_ratio ~separation area =
  match brightness with
  | Uniform -> area
  | Limb_darkening when area = 0. || area = 1. -> area
  | Limb_darkening ->
    let u = coefficient brightness in
    let weighted = (1. -. u) *. area +. u *. blocked_mu ~planet_ratio ~separation in
    max 0. (min 1. (weighted /. (1. -. u /. 3.)))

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

type reading = { sky : vector; flux : float; uniform_flux : float }
type moments = { ingress : int; deepest : int; egress : int; duration_hours : float }
type kind = Full | Grazing | Miss
type result =
  { samples : reading array; moments : moments option; depth : float; uniform_depth : float; kind : kind }

let sample_orbit trajectory ~tilt ~brightness ~ratio =
  let inclination = sin (degrees tilt *. Float.pi /. 180.) in
  Array.map (fun position ->
    let sky = { x = position.y; y = position.x *. inclination } in
    let separation = norm sky /. star_radius in
    let covered = if position.x > 0. then covered_fraction ~planet_ratio:ratio ~separation else 0. in
    let blocked = dimming brightness ~planet_ratio:ratio ~separation covered in
    { sky; flux = 1. -. blocked; uniform_flux = 1. -. covered }) trajectory

let observe trajectory setup =
  let ratio = planet_radius setup.radius /. star_radius in
  let samples = sample_orbit trajectory ~tilt:setup.tilt ~brightness:setup.brightness ~ratio in
  let first = ref None and last = ref 0 and deepest = ref midpoint in
  Array.iteri (fun frame sample ->
    if sample.uniform_flux < 1. then (
      if Option.is_none !first then first := Some frame;
      last := frame;
      let best = samples.(!deepest).flux in
      if sample.flux < best || (sample.flux = best && abs (frame - midpoint) < abs (!deepest - midpoint))
      then deepest := frame)) samples;
  match !first with
  | None -> { samples; moments = None; depth = 0.; uniform_depth = 0.; kind = Miss }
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
    let uniform_depth = 1. -. samples.(!deepest).uniform_flux in
    let kind = if norm samples.(!deepest).sky <= star_radius *. (1. -. ratio) then Full else Grazing in
    { samples; moments = Some { ingress; deepest = !deepest; egress; duration_hours = finish -. start }
    ; depth; uniform_depth; kind }

type fit = { brightness : brightness; jupiter_radii : float }
type fits = { uniform : fit; limb_darkened : fit }

let fit_radius observation =
  Option.map (fun moments ->
    let separation = norm observation.samples.(moments.deepest).sky /. star_radius in
    let estimate brightness =
      let rec bisect low high remaining =
        let ratio = (low +. high) /. 2. in
        if remaining = 0 then ratio
        else
          let area = covered_fraction ~planet_ratio:ratio ~separation in
          let depth = dimming brightness ~planet_ratio:ratio ~separation area in
          if depth < observation.depth then bisect ratio high (remaining - 1)
          else bisect low ratio (remaining - 1)
      in
      (* Increasing the planet radius adds blocked light. At 1 + separation
         it covers the whole star and brackets any nonzero observed depth. *)
      let radius = bisect 0. (1. +. separation) 48 in
      { brightness; jupiter_radii = radius *. star_radius /. planet_radius Jupiter }
    in
    { uniform = estimate Uniform; limb_darkened = estimate Limb_darkening }) observation.moments

let fitted_flux trajectory ~tilt fit =
  let ratio = fit.jupiter_radii *. planet_radius Jupiter /. star_radius in
  sample_orbit trajectory ~tilt ~brightness:fit.brightness ~ratio |> Array.map (fun reading -> reading.flux)
