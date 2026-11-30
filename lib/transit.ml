open Physics

type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type brightness = Uniform | Limb_darkening
type fit_method = Deepest | Whole_curve | Radius_and_angle
type setup =
  { radius : radius; tilt : tilt; brightness : brightness
  ; fit_method : fit_method; fit_overlay : bool; trial : int option
  ; photometry : Photometry.setup option; frame : int option }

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
let fit_method_key = function Deepest -> "depth" | Whole_curve -> "curve" | Radius_and_angle -> "geometry"
let fit_method_of_key = function
  | "depth" -> Some Deepest
  | "curve" -> Some Whole_curve
  | "geometry" -> Some Radius_and_angle
  | _ -> None
let coefficient = function Uniform -> 0. | Limb_darkening -> 0.6
let mu radius = sqrt (max 0. (1. -. (radius *. radius)))
let intensity brightness radius =
  let u = coefficient brightness in
  1. -. (u *. (1. -. mu radius))

let intervals = 480
let midpoint = intervals / 2
let trial_steps = 80
let trial_degrees index = float_of_int index *. degrees Eight /. float_of_int trial_steps
let window_hours = 12.
let hours frame = window_hours *. float_of_int (frame - midpoint) /. float_of_int intervals
let default =
  { radius = Jupiter; tilt = Edge_on; brightness = Uniform
  ; fit_method = Deepest; fit_overlay = false; trial = None; photometry = None; frame = None }

let canonical_int value =
  match int_of_string_opt value with
  | Some index when string_of_int index = value -> Some index
  | _ -> None

let index_of_string ~last value =
  match canonical_int value with
  | Some index when index >= 0 && index <= last -> Some index
  | _ -> None

let query setup =
  let base = "?transit=light-curve-v1&radius=" ^ radius_key setup.radius ^ "&tilt=" ^ tilt_key setup.tilt in
  let base =
    match setup.brightness with Uniform -> base | mode -> base ^ "&brightness=" ^ brightness_key mode
  in
  let base = if setup.fit_overlay then base ^ "&fit=on" else base in
  let base = match setup.fit_method with Deepest -> base | method_ -> base ^ "&method=" ^ fit_method_key method_ in
  let base = match setup.fit_method, setup.trial with
    | Radius_and_angle, Some index -> base ^ "&trial=" ^ string_of_int index
    | _ -> base
  in
  let base = match setup.photometry with
    | Some photo ->
      let base = Printf.sprintf "%s&noise=%d&visits=%d&seed=%d" base photo.noise_ppm photo.visits photo.seed in
      let base = match photo.noise_model with
        | Photometry.Independent -> base
        | model -> base ^ "&noiseModel=" ^ Photometry.noise_model_key model
      in
      let base = match photo.fit_noise_model with
        | None -> base
        | Some model -> base ^ "&fitNoise=" ^ Photometry.noise_model_key model
      in
      let base = match photo.coverage_target with
        | Photometry.Depth -> base
        | target -> base ^ "&coverage=" ^ Photometry.coverage_target_key target
      in
      let base = match photo.coverage_level with
        | Photometry.One_sigma -> base
        | level -> base ^ "&coverageLevel=" ^ Photometry.coverage_level_key level
      in
      let base =
        if photo.coverage_trials = Photometry.default.coverage_trials then base
        else Printf.sprintf "%s&coverageTrials=%d" base photo.coverage_trials
      in
      (match photo.timing_offset with Some offset -> base ^ "&offset=" ^ string_of_int offset | None -> base)
    | None -> base
  in
  match setup.frame with None -> base | Some frame -> base ^ "&frame=" ^ string_of_int frame

let from_query search =
  let fields = Query.parse search in
  if List.assoc_opt "transit" fields <> Some "light-curve-v1" then None
  else
    let read key parse = Option.bind (List.assoc_opt key fields) parse in
    let fit_method = Option.value (read "method" fit_method_of_key) ~default:default.fit_method in
    let photometry = match read "noise" canonical_int, read "visits" canonical_int, read "seed" canonical_int with
      | Some noise_ppm, Some visits, Some seed ->
        let timing_offset = read "offset" Photometry.timing_offset_of_key in
        let noise_model = Option.value (read "noiseModel" Photometry.noise_model_of_key) ~default:Photometry.Independent in
        let fit_noise_model = read "fitNoise" Photometry.noise_model_of_key in
        let coverage_target = Photometry.coverage_target_of_key
          (Option.value (List.assoc_opt "coverage" fields) ~default:"depth") in
        let coverage_level = Photometry.coverage_level_of_key
          (Option.value (List.assoc_opt "coverageLevel" fields) ~default:"68.3") in
        let coverage_trials =
          Option.value (read "coverageTrials" canonical_int) ~default:Photometry.default.coverage_trials in
        Option.map (fun config ->
          config |> Photometry.with_noise_model noise_model |> Photometry.with_fit_noise_model fit_noise_model
            |> Photometry.with_coverage_target coverage_target |> Photometry.with_coverage_level coverage_level
            |> Photometry.with_coverage_trials coverage_trials)
          (Photometry.make ~noise_ppm ~visits ~seed ~timing_offset)
      | _ -> None
    in
    Some { radius = Option.value (read "radius" radius_of_key) ~default:default.radius
         ; tilt = Option.value (read "tilt" tilt_of_key) ~default:default.tilt
         ; brightness = Option.value (read "brightness" brightness_of_key) ~default:default.brightness
         ; fit_method
         ; fit_overlay = List.assoc_opt "fit" fields = Some "on"
         ; trial = (if fit_method = Radius_and_angle then read "trial" (index_of_string ~last:trial_steps) else None)
         ; photometry
         ; frame = read "frame" (index_of_string ~last:intervals)
         }

let valid_coverage_trial setup number =
  match setup.photometry with
  | Some photo -> photo.noise_ppm > 0 && number >= 1 && number <= photo.coverage_trials
  | None -> false

let coverage_trial_query setup ~number =
  if valid_coverage_trial setup number then
    Some (Printf.sprintf "%s&coverageTrial=%d" (query { setup with frame = None }) number)
  else None

let coverage_trial_from_query setup search =
  match Option.bind (List.assoc_opt "coverageTrial" (Query.parse search)) canonical_int with
  | Some number when valid_coverage_trial setup number -> Some number
  | _ -> None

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

let limb_nodes =
  let step = Float.pi /. 128. in
  Array.init 63 (fun index ->
    let i = index + 1 in
    let t = float_of_int i *. step in
    let sine = sin t in
    let simpson = if i mod 2 = 0 then 2. else 4. in
    sine *. sine, 2. *. step *. simpson *. sin (2. *. t) /. (3. *. Float.pi))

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
    let weighted = Array.fold_left (fun sum (fraction, weight) ->
      let radius = low +. (span *. fraction) in
      let cosine = ((radius *. radius) +. (d *. d) -. (r *. r)) /. (2. *. radius *. d) in
      let angle = acos_unit cosine in
      sum +. (weight *. mu radius *. radius *. angle)) 0. limb_nodes in
    full +. (span *. weighted)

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

type reading = { sky : vector; in_front : bool; flux : float; uniform_flux : float }
type moments = { ingress : int; deepest : int; egress : int; duration_hours : float }
type kind = Full | Grazing | Miss
type result =
  { samples : reading array; moments : moments option; depth : float; uniform_depth : float; kind : kind }

let sample_orbit trajectory ~tilt ~brightness ~ratio =
  let inclination = sin (degrees tilt *. Float.pi /. 180.) in
  Array.map (fun position ->
    let sky = { x = position.y; y = position.x *. inclination } in
    let in_front = position.x > 0. in
    let separation = norm sky /. star_radius in
    let covered = if in_front then covered_fraction ~planet_ratio:ratio ~separation else 0. in
    let blocked = dimming brightness ~planet_ratio:ratio ~separation covered in
    { sky; in_front; flux = 1. -. blocked; uniform_flux = 1. -. covered }) trajectory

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

type fit = { jupiter_radii : float; angle_degrees : float option; rms_ppm : float; flux : float array }
type fits = { uniform : fit; limb_darkened : fit }

let predicted_depth brightness ~ratio ~separation =
  let area = covered_fraction ~planet_ratio:ratio ~separation in
  dimming brightness ~planet_ratio:ratio ~separation area

let radius_at_depth brightness ~separation target =
  let rec bisect low high remaining =
    let ratio = (low +. high) /. 2. in
    if remaining = 0 then ratio
    else if predicted_depth brightness ~ratio ~separation < target then bisect ratio high (remaining - 1)
    else bisect low ratio (remaining - 1)
  in
  bisect 0. (1. +. separation) 48

let predict_flux brightness ratio separation = 1. -. predicted_depth brightness ~ratio ~separation

let squared_error observation brightness ratio distances =
  let sum = ref 0. in
  Array.iteri (fun frame separation ->
    let residual = predict_flux brightness ratio separation -. observation.samples.(frame).flux in
    sum := !sum +. residual *. residual) distances;
  !sum

let rms_ppm count squared_error = 1e6 *. sqrt (squared_error /. float_of_int count)

let match_peak observation moments distances brightness =
  radius_at_depth brightness ~separation:distances.(moments.deepest) observation.depth

let make_fit observation brightness angle_degrees ratio distances =
  let flux = Array.map (predict_flux brightness ratio) distances in
  let rms_ppm = rms_ppm (Array.length distances) (squared_error observation brightness ratio distances) in
  { jupiter_radii = ratio *. star_radius /. planet_radius Jupiter; angle_degrees; rms_ppm; flux }

let sin_squared angle = sin (angle *. Float.pi /. 180.) ** 2.

(* Projected separation squared varies linearly with sin²(angle). *)
let project_orbit trajectory =
  let squares = Array.map (fun position ->
    if position.x > 0. then (position.x /. star_radius) ** 2., (position.y /. star_radius) ** 2.
    else 0., infinity) trajectory in
  fun sine_squared ->
    Array.map (fun (x_squared, y_squared) -> sqrt (y_squared +. x_squared *. sine_squared)) squares

let minimize ~upper objective =
  let steps = 16 in
  let spacing = upper /. float_of_int steps in
  let point index = spacing *. float_of_int index in
  let best = ref 0 and score = ref (objective 0.) in
  for i = 1 to steps do
    let value = objective (point i) in
    if value < !score then (best := i; score := value)
  done;
  let fraction = (sqrt 5. -. 1.) /. 2. in
  let rec refine low high x loss_x y loss_y remaining =
    if remaining = 0 then if loss_x <= loss_y then x else y
    else if loss_x <= loss_y then
      let next = y -. fraction *. (y -. low) in
      refine low y next (objective next) x loss_x (remaining - 1)
    else
      let next = x +. fraction *. (high -. x) in
      refine x high y loss_y next (objective next) (remaining - 1)
  in
  let low = point (max 0 (!best - 1)) and high = point (min steps (!best + 1)) in
  let x = high -. fraction *. (high -. low) and y = low +. fraction *. (high -. low) in
  let candidate = refine low high x (objective x) y (objective y) 34 in
  if objective candidate <= !score then candidate else point !best

let fit_radius ~fit_method trajectory observation =
  Option.map (fun moments ->
    let fixed = lazy (Array.map (fun (sample : reading) ->
      if sample.in_front then norm sample.sky /. star_radius else infinity) observation.samples) in
    let project = lazy (project_orbit trajectory) in
    let estimate brightness =
      let error = squared_error observation brightness in
      let peak distances = match_peak observation moments distances brightness in
      let ratio, distances, angle_degrees =
        match fit_method with
        | Deepest ->
          let distances = Lazy.force fixed in
          peak distances, distances, None
        | Whole_curve ->
          let distances = Lazy.force fixed in
          let outer = ref distances.(moments.deepest) in
          Array.iteri (fun frame separation ->
            if observation.samples.(frame).flux < 1. then outer := max !outer separation) distances;
          (* At this radius even the outermost dimmed sample blocks at least the
             measured peak. A larger radius can only increase the residuals. *)
          let upper = radius_at_depth brightness ~separation:!outer observation.depth in
          let objective ratio = error ratio distances in
          let candidate = minimize ~upper objective and baseline = peak distances in
          let best = if objective candidate < objective baseline then candidate else baseline in
          best, distances, None
        | Radius_and_angle ->
          let project = Lazy.force project in
          let objective sine_squared =
            let distances = project sine_squared in
            error (peak distances) distances
          in
          let best = minimize ~upper:(sin_squared (degrees Eight)) objective in
          let distances = project best in
          peak distances, distances, Some (asin (sqrt best) *. 180. /. Float.pi)
      in
      make_fit observation brightness angle_degrees ratio distances
    in
    { uniform = estimate Uniform; limb_darkened = estimate Limb_darkening }) observation.moments

type trial_error = { uniform_ppm : float; limb_ppm : float }

let fit_sensitivity trajectory observation =
  Option.map (fun moments ->
    let project = project_orbit trajectory in
    Array.init (trial_steps + 1) (fun index ->
      let distances = project (sin_squared (trial_degrees index)) in
      let error brightness =
        let ratio = match_peak observation moments distances brightness in
        rms_ppm (Array.length distances) (squared_error observation brightness ratio distances)
      in
      { uniform_ppm = error Uniform; limb_ppm = error Limb_darkening })) observation.moments

let fit_trial ~index trajectory observation =
  if index < 0 || index > trial_steps then None
  else Option.map (fun moments ->
    let degrees = trial_degrees index in
    let distances = project_orbit trajectory (sin_squared degrees) in
    let fit brightness =
      let ratio = match_peak observation moments distances brightness in
      make_fit observation brightness (Some degrees) ratio distances
    in
    { uniform = fit Uniform; limb_darkened = fit Limb_darkening }) observation.moments
