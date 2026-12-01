open Physics

type shape = Circle | Mild_ellipse | Eccentric | High_eccentricity
type resolution = Steps_120 | Steps_240 | Steps_480
type horizon = One_orbit | Four_orbits | Eight_orbits
type solver = Leapfrog | Rk4
type convergence_axis = Steps_per_orbit | Force_evaluations
type objective = Position_error | Energy_drift
type error_metric =
  | Distance | Kepler_phase | Radial | Transverse | Semimajor_axis | Eccentricity | Energy_change | Angular_momentum_change
type return_view = Position_mismatch | Error_growth
type phase_view = Selected_step | Half_step | Matched_work
type position_component = Total | Radial_component | Transverse_component
type share_target_pair = { baseline_target : float; stricter_target : float }
type setup =
  { shape : shape; resolution : resolution; horizon : horizon; solver : solver; metric : error_metric
  ; axis : convergence_axis; objective : objective; round_trip : bool; return_view : return_view; turnaround : int option
  ; phase_view : phase_view; kepler_component : position_component; component_tolerance_km : float option
  ; max_above_percent : float option; share_targets : share_target_pair option
  ; budget_km : float option; force_budget : int64 option; frame : int option }

let intervals_per_orbit = 120
let orbits = function One_orbit -> 1 | Four_orbits -> 4 | Eight_orbits -> 8
let kepler_horizons = [| One_orbit; Four_orbits; Eight_orbits |]
let horizon_of_key = function "1" -> Some One_orbit | "4" -> Some Four_orbits | "8" -> Some Eight_orbits | _ -> None
let intervals horizon = intervals_per_orbit * orbits horizon
let turnaround_frame (setup : setup) =
  let last = intervals setup.horizon in
  match setup.turnaround with Some frame when frame > 0 -> min frame last | _ -> last
let star_mass = 1.
let planet_mass = 3e-6
let reference_semimajor_axis = 1.
let mu = gravity *. (star_mass +. planet_mass)
let period = 2. *. Float.pi /. sqrt mu
let time frame = period *. float_of_int frame /. float_of_int intervals_per_orbit
let elapsed_days frame = 365.25 *. time frame
let default =
  { shape = Eccentric; resolution = Steps_120; horizon = One_orbit; solver = Leapfrog; metric = Distance
  ; axis = Steps_per_orbit; objective = Position_error; round_trip = false; return_view = Position_mismatch; turnaround = None
  ; phase_view = Selected_step; kepler_component = Total; component_tolerance_km = None; max_above_percent = None
  ; share_targets = None; budget_km = None; force_budget = None; frame = None }

let axis_key = function Steps_per_orbit -> "steps" | Force_evaluations -> "force"
let axis_of_key = function "force" -> Force_evaluations | _ -> Steps_per_orbit

let objective_key = function Position_error -> "position" | Energy_drift -> "energy"
let objective_of_key = function "energy" -> Energy_drift | _ -> Position_error

let metric_key = function
  | Distance -> "distance" | Radial -> "radial" | Transverse -> "transverse"
  | Kepler_phase -> "kepler-phase"
  | Semimajor_axis -> "semimajor-axis" | Eccentricity -> "eccentricity"
  | Energy_change -> "energy"
  | Angular_momentum_change -> "angular-momentum"

let metric_of_key = function
  | "radial" -> Radial | "transverse" -> Transverse
  | "kepler-phase" -> Kepler_phase
  | "semimajor-axis" -> Semimajor_axis | "eccentricity" -> Eccentricity
  | "energy" -> Energy_change | "angular-momentum" -> Angular_momentum_change | _ -> Distance

let return_view_key = function Position_mismatch -> "round-trip" | Error_growth -> "round-trip-growth"
let return_view_of_key = function
  | "round-trip" -> Some Position_mismatch | "round-trip-growth" -> Some Error_growth | _ -> None

let phase_view_key = function Selected_step -> "selected" | Half_step -> "half" | Matched_work -> "matched"
let phase_view_of_key = function "half" -> Half_step | "matched" -> Matched_work | _ -> Selected_step

let position_component_key = function
  | Total -> "distance" | Radial_component -> "radial" | Transverse_component -> "transverse"

let position_component_of_key = function
  | "radial" -> Radial_component | "transverse" -> Transverse_component | _ -> Total

let component_metric = function
  | Total -> Distance | Radial_component -> Radial | Transverse_component -> Transverse

let solver_key = function Leapfrog -> "leapfrog" | Rk4 -> "rk4"
let solver_of_key = function "rk4" -> Rk4 | _ -> Leapfrog
let solver_order = function Leapfrog -> 2 | Rk4 -> 4

let count_evaluations solver substeps =
  match solver with Leapfrog -> 1 + substeps | Rk4 -> 4 * substeps

let force_evaluations solver horizon steps = count_evaluations solver (orbits horizon * steps)

let force_evaluations_through_frame solver frame steps =
  count_evaluations solver (frame * (steps / intervals_per_orbit))

let eccentricity = function Circle -> 0. | Mild_ellipse -> 0.3 | Eccentric -> 0.6 | High_eccentricity -> 0.8
let shape_key = function Circle -> "0" | Mild_ellipse -> "0.3" | Eccentric -> "0.6" | High_eccentricity -> "0.8"
let shape_of_key = function
  | "0" -> Some Circle | "0.3" -> Some Mild_ellipse
  | "0.6" -> Some Eccentric | "0.8" -> Some High_eccentricity | _ -> None

let step_counts = [| 120; 240; 480; 960 |]
let resolution_index = function Steps_120 -> 0 | Steps_240 -> 1 | Steps_480 -> 2
let resolutions = [ Steps_120; Steps_240; Steps_480 ]
let steps resolution = step_counts.(resolution_index resolution)
let resolution_of_key = function "120" -> Some Steps_120 | "240" -> Some Steps_240 | "480" -> Some Steps_480 | _ -> None
let resolution_to_show steps = Option.value (resolution_of_key (string_of_int steps)) ~default:Steps_480

type replay_pair_cap_fit = Both_within_cap | Selected_step_only | Both_over_cap
type replay_pair_work =
  { selected_evaluations : int; half_step_evaluations : int; cap_fit : replay_pair_cap_fit option }

let replay_pair_work (setup : setup) resolution =
  let count = steps resolution in
  let cost = force_evaluations setup.solver setup.horizon in
  let selected_evaluations = cost count and half_step_evaluations = cost (2 * count) in
  let cap_fit = Option.map (fun cap ->
    if Int64.of_int half_step_evaluations <= cap then Both_within_cap
    else if Int64.of_int selected_evaluations <= cap then Selected_step_only
    else Both_over_cap) setup.force_budget in
  { selected_evaluations; half_step_evaluations; cap_fit }
let matched_resolution = function Leapfrog -> Steps_480 | Rk4 -> Steps_120

let valid_budget value = Float.is_finite value && value > 0.

let budget_of_key value =
  match float_of_string_opt (String.trim value) with
  | Some number when valid_budget number -> Some number
  | _ -> None

let budget_key value =
  Printf.sprintf "%.17g" value |> String.split_on_char '+' |> String.concat ""

let valid_share value = Float.is_finite value && value >= 0. && value <= 100.

let share_percent_of_key value =
  match float_of_string_opt (String.trim value) with
  | Some number when valid_share number -> Some number
  | _ -> None

let share_target_pair ~baseline ~stricter =
  if valid_share baseline && valid_share stricter && stricter <= baseline then
    Some { baseline_target = baseline; stricter_target = stricter }
  else None

let force_budget_of_key value =
  let value = String.trim value in
  if String.for_all (function '0' .. '9' -> true | _ -> false) value then
    match Int64.of_string_opt value with
    | Some budget when budget > 0L -> Some budget
    | _ -> None
  else None

let query setup =
  let base = Printf.sprintf "?accuracy=orbit-v1&eccentricity=%s&steps=%d"
    (shape_key setup.shape) (steps setup.resolution) in
  let base = match setup.horizon with
    | One_orbit -> base
    | horizon -> Printf.sprintf "%s&orbits=%d" base (orbits horizon) in
  let base = match setup.solver with Leapfrog -> base | Rk4 -> base ^ "&solver=rk4" in
  let base = match setup.axis with Steps_per_orbit -> base | Force_evaluations -> base ^ "&axis=force" in
  let base = match setup.objective with Position_error -> base | Energy_drift -> base ^ "&objective=energy" in
  let base = if setup.round_trip then base ^ "&diagnostic=" ^ return_view_key setup.return_view else match setup.metric with
    | Distance -> base
    | (Radial | Transverse) as metric -> base ^ "&component=" ^ metric_key metric
    | (Semimajor_axis | Eccentricity) as metric -> base ^ "&element=" ^ metric_key metric
    | (Kepler_phase | Energy_change | Angular_momentum_change) as metric -> base ^ "&diagnostic=" ^ metric_key metric in
  let base =
    if not setup.round_trip && setup.metric = Kepler_phase && setup.kepler_component <> Total then
      base ^ "&component=" ^ position_component_key setup.kepler_component
    else base in
  let base = match setup.component_tolerance_km with
    | Some limit when not setup.round_trip && setup.metric = Kepler_phase && valid_budget limit ->
      base ^ "&componentTolKm=" ^ budget_key limit
    | _ -> base in
  let base = match setup.max_above_percent with
    | Some value when not setup.round_trip && setup.metric = Kepler_phase && valid_share value ->
      base ^ "&maxAbovePct=" ^ budget_key value
    | _ -> base in
  let base = match setup.share_targets with
    | Some targets when not setup.round_trip && setup.metric = Kepler_phase ->
      base ^ "&baselineAbovePct=" ^ budget_key targets.baseline_target
        ^ "&stricterAbovePct=" ^ budget_key targets.stricter_target
    | _ -> base in
  let base =
    let turnaround = turnaround_frame setup in
    if setup.round_trip && turnaround < intervals setup.horizon then Printf.sprintf "%s&turnaround=%d" base turnaround
    else base in
  let base =
    if setup.round_trip && setup.return_view = Error_growth && setup.phase_view <> Selected_step then
      base ^ "&phaseStep=" ^ phase_view_key setup.phase_view
    else base in
  let base = match setup.budget_km with
    | Some budget when valid_budget budget -> base ^ "&budgetKm=" ^ budget_key budget
    | _ -> base in
  let base = match setup.force_budget with
    | Some budget when budget > 0L -> base ^ "&budgetForce=" ^ Int64.to_string budget
    | _ -> base in
  match setup.frame with
  | None -> base
  | Some frame -> Printf.sprintf "%s&frame=%d" base frame

let from_query search =
  let fields = Query.parse search in
  if List.assoc_opt "accuracy" fields <> Some "orbit-v1" then None
  else
    let read key parse = Option.bind (List.assoc_opt key fields) parse in
    let horizon = Option.value (read "orbits" horizon_of_key) ~default:default.horizon in
    let read_frame key first last = read key (fun value ->
      match int_of_string_opt value with
      | Some index when index >= first && index <= last && string_of_int index = value -> Some index
      | _ -> None) in
    let diagnostic = List.assoc_opt "diagnostic" fields in
    let return_view = Option.bind diagnostic return_view_of_key in
    let round_trip = Option.is_some return_view in
    let last = intervals horizon in
    let turnaround = if round_trip then read_frame "turnaround" 1 (last - 1) else None in
    let frame = read_frame "frame" 0 (Option.value turnaround ~default:last) in
    let metric =
      if round_trip then Distance else match diagnostic, List.assoc_opt "element" fields, List.assoc_opt "component" fields with
      | Some "kepler-phase", _, _ -> Kepler_phase
      | Some "energy", _, _ -> Energy_change
      | Some "angular-momentum", _, _ -> Angular_momentum_change
      | _, Some "semimajor-axis", _ -> Semimajor_axis
      | _, Some "eccentricity", _ -> Eccentricity
      | _, _, Some "radial" -> Radial
      | _, _, Some "transverse" -> Transverse
      | _ -> Distance in
    let share_targets =
      match metric, read "baselineAbovePct" share_percent_of_key, read "stricterAbovePct" share_percent_of_key with
      | Kepler_phase, Some baseline, Some stricter -> share_target_pair ~baseline ~stricter
      | _ -> None in
    Some { shape = Option.value (read "eccentricity" shape_of_key) ~default:default.shape
         ; resolution = Option.value (read "steps" resolution_of_key) ~default:default.resolution
         ; horizon
         ; solver = Option.fold ~none:default.solver ~some:solver_of_key (List.assoc_opt "solver" fields)
         ; axis = Option.fold ~none:default.axis ~some:axis_of_key (List.assoc_opt "axis" fields)
         ; objective = Option.fold ~none:default.objective ~some:objective_of_key (List.assoc_opt "objective" fields)
         ; metric
         ; round_trip
         ; return_view = Option.value return_view ~default:default.return_view
         ; turnaround
         ; phase_view = if return_view = Some Error_growth then
             Option.fold ~none:Selected_step ~some:phase_view_of_key (List.assoc_opt "phaseStep" fields)
           else Selected_step
         ; kepler_component = if metric = Kepler_phase then
             Option.fold ~none:Total ~some:position_component_of_key (List.assoc_opt "component" fields)
           else Total
         ; component_tolerance_km = if metric = Kepler_phase then read "componentTolKm" budget_of_key else None
         ; max_above_percent = if metric = Kepler_phase then read "maxAbovePct" share_percent_of_key else None
         ; share_targets
         ; budget_km = read "budgetKm" budget_of_key
         ; force_budget = read "budgetForce" force_budget_of_key
         ; frame }

type reading =
  { position : vector; velocity : vector; error : float; radial_error : float; transverse_error : float
  ; semimajor_error : float option; eccentricity_error : float option
  ; energy_drift_percent : float; angular_momentum_drift_percent : float }
type run =
  { readings : reading array; final_bodies : body array
  ; peak_frame : int; radial_peak_frame : int; transverse_peak_frame : int
  ; semimajor_peak_frame : int; eccentricity_peak_frame : int
  ; energy_peak_frame : int; angular_momentum_peak_frame : int; peak_energy_drift : float }
type result = { reference : vector array; coarse : run; fine : run }
type convergence_sample = { steps : int; peak_error : float; objective_peak : float; observed_order : float option }
type sweep = { reference_orbit : vector array; runs : run array; solver : solver; horizon : horizon; shape : shape }

type return_sample = { returned_position : vector; restored_velocity : vector; position_error : float; velocity_error : float }
type return_run =
  { samples : return_sample array; return_peak_frame : int; growth_peak_frame : int; growth_peak_magnitude : float }
type retrace = { coarse_return : return_run; fine_return : return_run }
type turnaround_sample = { turn_frame : int; coarse_end : return_sample; fine_end : return_sample }

let angle_from_periapsis point =
  let angle = atan2 point.y point.x *. (180. /. Float.pi) in
  if angle < 0. then angle +. 360. else angle

let reference_angle result frame = angle_from_periapsis result.reference.(frame)

let growth_per_day samples frame =
  Materials.kilometers (samples.(frame).position_error -. samples.(frame - 1).position_error) /. elapsed_days 1

let return_growth run frame =
  if frame = 0 then None else Some (growth_per_day run.samples frame)

type phase_sample = { frame : int; angle : float; value : float }
type phase_cycle = { points : phase_sample array; peak_index : int }

let phase_cycle ?(measure = Fun.id) points =
  let peak_index = ref 0 in
  Array.iteri (fun index point ->
    let peak = points.(!peak_index) in
    let value = measure point.value and best = measure peak.value in
    if value > best || (value = best && point.frame < peak.frame) then peak_index := index) points;
  { points; peak_index = !peak_index }

let phase_cycles forward returned =
  let turnaround = Array.length returned.samples - 1 in
  let stride = intervals_per_orbit in
  Array.init ((turnaround + stride - 1) / stride) (fun orbit ->
    let first = orbit * stride in
    let points = Array.init (min stride (turnaround - first)) (fun index ->
      let forward_frame = first + index in
      let frame = turnaround - forward_frame in
      { frame; angle = reference_angle forward forward_frame
      ; value = growth_per_day returned.samples frame }) in
    phase_cycle points)

let kepler_phase_cycles ~position_error forward (run : run) =
  let stride = intervals_per_orbit in
  Array.init ((Array.length run.readings - 1) / stride) (fun orbit ->
    let points = Array.init (stride + 1) (fun index ->
      let frame = orbit * stride + index in
      let angle = if index = stride then 360. else reference_angle forward frame in
      { frame; angle; value = Materials.kilometers (position_error run.readings.(frame)) }) in
    phase_cycle ~measure:abs_float points)

let error_value metric reading =
  match metric with
  | Distance | Kepler_phase -> Some reading.error
  | Radial -> Some reading.radial_error
  | Transverse -> Some reading.transverse_error
  | Semimajor_axis -> reading.semimajor_error
  | Eccentricity -> reading.eccentricity_error
  | Energy_change -> Some reading.energy_drift_percent
  | Angular_momentum_change -> Some reading.angular_momentum_drift_percent

let error_peak_frame metric run =
  match metric with
  | Distance | Kepler_phase -> run.peak_frame
  | Radial -> run.radial_peak_frame
  | Transverse -> run.transverse_peak_frame
  | Semimajor_axis -> run.semimajor_peak_frame
  | Eccentricity -> run.eccentricity_peak_frame
  | Energy_change -> run.energy_peak_frame
  | Angular_momentum_change -> run.angular_momentum_peak_frame

let peak_magnitude metric run = Option.map abs_float (error_value metric run.readings.(error_peak_frame metric run))
let peak_error run = run.readings.(run.peak_frame).error

let objective_peak objective run =
  match objective with Position_error -> peak_error run | Energy_drift -> run.peak_energy_drift

let peak_index metric readings =
  let magnitude reading = Option.value ~default:neg_infinity (Option.map abs_float (error_value metric reading)) in
  let peak = ref 0 in
  Array.iteri (fun index reading ->
    if magnitude reading > magnitude readings.(!peak) then peak := index) readings;
  !peak

let reference_position e frame =
  if frame = 0 then { x = 1. -. e; y = 0. }
  else
    let turn = 2. *. Float.pi in
    let mean = turn *. float_of_int frame /. float_of_int intervals_per_orbit in
    (* E - e sin E is monotone on a bound orbit, so bisection can bracket it. *)
    let rec solve remaining lower upper =
      let middle = (lower +. upper) *. 0.5 in
      if remaining = 0 then middle
      else if middle -. e *. sin middle < mean then solve (remaining - 1) middle upper
      else solve (remaining - 1) lower middle
    in
    let anomaly = solve 52 0. turn in
    { x = cos anomaly -. e; y = sqrt (1. -. e *. e) *. sin anomaly }

let initial_bodies e =
  let zero = { x = 0.; y = 0. } in
  let star = { id = 0; name = "Star"; mass = star_mass; radius = 0.00465
             ; position = zero; velocity = zero; spin = 0.; phase = 0. } in
  let planet = { id = 1; name = "Planet"; mass = planet_mass; radius = 0.000043
               ; position = { x = 1. -. e; y = 0. }
               ; velocity = { x = 0.; y = sqrt (mu *. (1. +. e) /. (1. -. e)) }
               ; spin = 0.; phase = 0. } in
  recenter [| star; planet |]

let relative_state (star : body) (planet : body) =
  subtract planet.position star.position, subtract planet.velocity star.velocity

let percent_change ~initial value = 100. *. (value -. initial) /. abs_float initial

let rk4_step ~dt (position, velocity) =
  let derivative (position, velocity) =
    velocity, acceleration_toward ~mass:(star_mass +. planet_mass) (scale (-1.) position) in
  let offset step (position_rate, velocity_rate) =
    add position (scale step position_rate), add velocity (scale step velocity_rate) in
  let ((p1, v1) as first) = derivative (position, velocity) in
  let ((p2, v2) as second) = derivative (offset (dt *. 0.5) first) in
  let ((p3, v3) as third) = derivative (offset (dt *. 0.5) second) in
  let p4, v4 = derivative (offset dt third) in
  let weighted a b c d = add (add a d) (scale 2. (add b c)) in
  offset (dt /. 6.) (weighted p1 p2 p3 p4, weighted v1 v2 v3 v4)

let rk4_trajectory ~intervals ~subdivisions ~dt (initial : body array) =
  let star = initial.(0) and planet = initial.(1) in
  let relative = ref (relative_state star planet) in
  let body_at (body : body) fraction position velocity =
    { body with position = scale fraction position; velocity = scale fraction velocity } in
  let star_fraction = -.planet_mass /. (star_mass +. planet_mass) in
  let planet_fraction = star_mass /. (star_mass +. planet_mass) in
  Array.init (intervals + 1) (fun frame ->
    let bodies = if frame = 0 then initial else (
      for _ = 1 to subdivisions do relative := rk4_step ~dt !relative done;
      let position, velocity = !relative in
      (* Reconstruct the two bodies in the center-of-mass frame for the common diagnostics. *)
      [| body_at star star_fraction position velocity; body_at planet planet_fraction position velocity |]) in
    { time = time frame; bodies; energy = energy bodies })

let element_errors e ~star planet =
  match Orbit_estimate.estimate ~reference:star planet with
  | None -> None, None
  | Some orbit ->
    let semimajor_error = match orbit.path with
      | Orbit_estimate.Elliptic axis -> Some (axis -. reference_semimajor_axis)
      | _ -> None in
    semimajor_error, Option.map (fun value -> value -. e) orbit.eccentricity

let integrate ?last_frame solver horizon steps initial =
  let intervals = intervals horizon in
  let duration = period *. float_of_int (orbits horizon) in
  let subdivisions = steps / intervals_per_orbit in
  let max_step = (period /. float_of_int intervals_per_orbit) /. float_of_int subdivisions in
  match solver with
  | Leapfrog -> trajectory ?last_frame ~duration ~intervals ~max_step initial
  | Rk4 -> rk4_trajectory ~intervals:(Option.value last_frame ~default:intervals) ~subdivisions ~dt:max_step initial

let prepare shape horizon =
  let e = eccentricity shape in
  let intervals = intervals horizon in
  let cycle = Array.init intervals_per_orbit (reference_position e) in
  let radials = Array.map (fun point -> scale (1. /. norm point) point) cycle in
  let reference = Array.init (intervals + 1) (fun frame -> cycle.(frame mod intervals_per_orbit)) in
  let initial = initial_bodies e in
  let initial_energy = energy initial in
  let initial_position, initial_velocity = relative_state initial.(0) initial.(1) in
  let initial_momentum = cross initial_position initial_velocity in
  let run solver steps =
    let frames = integrate solver horizon steps initial in
    let readings = Array.mapi (fun frame sample ->
      let star = sample.bodies.(0) and planet = sample.bodies.(1) in
      let position, velocity = relative_state star planet in
      let offset = subtract position reference.(frame) in
      let radial = radials.(frame mod intervals_per_orbit) in
      let radial_error = offset.x *. radial.x +. offset.y *. radial.y in
      let transverse_error = cross radial offset in
      let semimajor_error, eccentricity_error = element_errors e ~star planet in
      let energy_drift_percent = percent_change ~initial:initial_energy sample.energy in
      let angular_momentum_drift_percent = percent_change ~initial:initial_momentum (cross position velocity) in
      { position; velocity; error = norm offset; radial_error; transverse_error
      ; semimajor_error; eccentricity_error; energy_drift_percent; angular_momentum_drift_percent }) frames in
    let energy_peak_frame = peak_index Energy_change readings in
    { readings; final_bodies = frames.(intervals).bodies; peak_frame = peak_index Distance readings
    ; radial_peak_frame = peak_index Radial readings; transverse_peak_frame = peak_index Transverse readings
    ; semimajor_peak_frame = peak_index Semimajor_axis readings; eccentricity_peak_frame = peak_index Eccentricity readings
    ; energy_peak_frame; angular_momentum_peak_frame = peak_index Angular_momentum_change readings
    ; peak_energy_drift = abs_float readings.(energy_peak_frame).energy_drift_percent }
  in
  reference, run

let compare (setup : setup) =
  let reference, run = prepare setup.shape setup.horizon in
  let count = steps setup.resolution in
  { reference; coarse = run setup.solver count; fine = run setup.solver (2 * count) }

let build_sweep reference_orbit run ~horizon ~shape solver =
  { reference_orbit; runs = Array.map (run solver) step_counts; solver; horizon; shape }

let sweep ?(solver = Leapfrog) ?(horizon = One_orbit) shape =
  let reference_orbit, run = prepare shape horizon in
  build_sweep reference_orbit run ~horizon ~shape solver

let solver_sweeps ~horizon shape =
  let reference_orbit, run = prepare shape horizon in
  build_sweep reference_orbit run ~horizon ~shape Leapfrog, build_sweep reference_orbit run ~horizon ~shape Rk4

let comparison sweep resolution =
  let index = resolution_index resolution in
  { reference = sweep.reference_orbit; coarse = sweep.runs.(index); fine = sweep.runs.(index + 1) }

let return_trajectory sweep steps turnaround endpoint =
  let reversed = Array.map (fun (body : body) -> { body with velocity = scale (-1.) body.velocity }) endpoint in
  integrate ~last_frame:turnaround sweep.solver sweep.horizon steps reversed

let return_sample (matched : reading) bodies =
  let returned_position, return_velocity = relative_state bodies.(0) bodies.(1) in
  let restored_velocity = scale (-1.) return_velocity in
  { returned_position; restored_velocity
  ; position_error = distance returned_position matched.position
  ; velocity_error = distance restored_velocity matched.velocity }

let retrace_run sweep ~turnaround steps forward =
  let last = Array.length forward.readings - 1 in
  if turnaround < 1 || turnaround > last then invalid_arg "Round-trip turnaround outside the forward replay";
  let endpoint = if turnaround = last then forward.final_bodies else
    let initial = initial_bodies (eccentricity sweep.shape) in
    let prefix = integrate ~last_frame:turnaround sweep.solver sweep.horizon steps initial in
    prefix.(turnaround).bodies in
  let frames = return_trajectory sweep steps turnaround endpoint in
  let samples = Array.mapi (fun frame sample ->
    return_sample forward.readings.(turnaround - frame) sample.bodies) frames in
  let peak = ref 0 in
  let growth_peak_frame = ref 1 and growth_peak = ref neg_infinity and growth_peak_magnitude = ref 0. in
  for frame = 1 to turnaround do
    if samples.(frame).position_error > samples.(!peak).position_error then peak := frame;
    let growth = growth_per_day samples frame in
    if growth > !growth_peak then (
      growth_peak := growth;
      growth_peak_frame := frame);
    growth_peak_magnitude := max !growth_peak_magnitude (abs_float growth)
  done;
  { samples; return_peak_frame = !peak; growth_peak_frame = !growth_peak_frame; growth_peak_magnitude = !growth_peak_magnitude }

let retrace ?turnaround sweep resolution =
  let forward = comparison sweep resolution in
  let turnaround = Option.value turnaround ~default:(Array.length forward.reference - 1) in
  let count = steps resolution in
  { coarse_return = retrace_run sweep ~turnaround count forward.coarse
  ; fine_return = retrace_run sweep ~turnaround (2 * count) forward.fine }

type phase_work_run =
  { solver : solver; resolution : resolution; evaluations : int; cycles : phase_cycle array; magnitude : float }

let phase_work_pair (leapfrog, rk4) measure =
  let summarize (sweep : sweep) resolution =
    let forward = comparison sweep resolution in
    let count = steps resolution in
    let last, cycles, magnitude = measure sweep count forward in
    { solver = sweep.solver; resolution; evaluations = force_evaluations_through_frame sweep.solver last count
    ; cycles; magnitude } in
  summarize leapfrog (matched_resolution Leapfrog), summarize rk4 (matched_resolution Rk4)

let matched_phase_work ~turnaround studies =
  phase_work_pair studies (fun sweep count forward ->
    let returned = retrace_run sweep ~turnaround count forward.coarse in
    turnaround, phase_cycles forward returned, returned.growth_peak_magnitude)

let matched_kepler_phase ?(component = Total) studies =
  let metric = component_metric component in
  let position_error reading = Option.get (error_value metric reading) in
  phase_work_pair studies (fun _ _ forward ->
    let run = forward.coarse in
    let peak = abs_float (position_error run.readings.(error_peak_frame metric run)) in
    Array.length forward.reference - 1, kepler_phase_cycles ~position_error forward run, Materials.kilometers peak)

type kepler_peak_set = { distance : phase_sample; radial : phase_sample; transverse : phase_sample }
type kepler_eccentricity_sample = { shape : shape; leapfrog_peaks : kepler_peak_set; rk4_peaks : kepler_peak_set }

let component_peak component peaks =
  match component with Total -> peaks.distance | Radial_component -> peaks.radial | Transverse_component -> peaks.transverse

let supported_shapes = [| Circle; Mild_ellipse; Eccentric; High_eccentricity |]

let kepler_sample reference frame value =
  let angle = if frame > 0 && frame mod intervals_per_orbit = 0 then 360.
    else angle_from_periapsis reference.(frame) in
  { frame; angle; value }

let kepler_peaks reference result =
  let peak metric =
    let frame = error_peak_frame metric result in
    let value = Option.get (error_value metric result.readings.(frame)) in
    kepler_sample reference frame (Materials.kilometers value) in
  { distance = peak Distance; radial = peak Radial; transverse = peak Transverse }

let kepler_eccentricity_sweep ~horizon =
  Array.map (fun shape ->
    let reference, run = prepare shape horizon in
    let peaks solver = kepler_peaks reference (run solver (steps (matched_resolution solver))) in
    { shape; leapfrog_peaks = peaks Leapfrog; rk4_peaks = peaks Rk4 }) supported_shapes

type kepler_error_history =
  { reference : Physics.vector array; distance_km : float array; radial_km : float array; transverse_km : float array }

type component_work_sample = { steps : int; evaluations : int; peaks : kepler_peak_set; history : kepler_error_history }
type component_work_study = (shape * component_work_sample array * component_work_sample array) array
type tolerance_result = { run : component_work_sample; meets : bool }
type eccentricity_tolerance_sample = { shape : shape; leapfrog_fit : tolerance_result; rk4_fit : tolerance_result }
type tolerance_breakpoint = { tolerance_km : float; run : component_work_sample }
type kepler_work_cache = (shape * horizon, component_work_sample array * component_work_sample array) Hashtbl.t

let create_kepler_work_cache () : kepler_work_cache = Hashtbl.create 12

let component_history component history =
  match component with Total -> history.distance_km | Radial_component -> history.radial_km
  | Transverse_component -> history.transverse_km

let kepler_work_for_shape cache ~horizon shape =
  match Hashtbl.find_opt cache (shape, horizon) with
  | Some work -> work
  | None ->
    let reference, run = prepare shape horizon in
    let measure solver =
      Array.map (fun steps ->
        let result = run solver steps in
        let series component = Array.map (fun reading -> Materials.kilometers (component reading)) result.readings in
        let history = { reference; distance_km = series (fun reading -> reading.error)
          ; radial_km = series (fun reading -> reading.radial_error)
          ; transverse_km = series (fun reading -> reading.transverse_error) } in
        let peaks = kepler_peaks reference result in
        { steps; evaluations = force_evaluations solver horizon steps; peaks; history }) step_counts in
    let work = measure Leapfrog, measure Rk4 in
    Hashtbl.add cache (shape, horizon) work;
    work

let kepler_work_study cache ~horizon =
  Array.map (fun shape ->
    let leapfrog, rk4 = kepler_work_for_shape cache ~horizon shape in
    shape, leapfrog, rk4) supported_shapes

let component_magnitude component run = abs_float (component_peak component run.peaks).value

let tolerance_fit ~component ~limit samples =
  let magnitude = component_magnitude component in
  match Array.find_opt (fun sample -> magnitude sample <= limit) samples with
  | Some run -> { run; meets = true }
  | None ->
    let run = Array.fold_left (fun best sample -> if magnitude sample < magnitude best then sample else best)
      samples.(0) samples in
    { run; meets = false }

let component_tolerance_plan study ~component ~limit =
  if not (valid_budget limit) then invalid_arg "The component tolerance must be positive and finite";
  let fit = tolerance_fit ~component ~limit in
  Array.map (fun (shape, leapfrog, rk4) -> { shape; leapfrog_fit = fit leapfrog; rk4_fit = fit rk4 }) study

let component_tolerance_curve study ~shape ~component =
  let _, leapfrog, rk4 = Array.find_opt (fun (candidate, _, _) -> candidate = shape) study |> Option.get in
  let breakpoints runs =
    let add (smallest, points) run =
      let tolerance_km = component_magnitude component run in
      if tolerance_km < smallest then tolerance_km, { tolerance_km; run } :: points
      else smallest, points in
    let _, points = Array.fold_left add (infinity, []) runs in
    Array.of_list points in
  breakpoints leapfrog, breakpoints rk4

type horizon_work_study = (horizon * component_work_sample array * component_work_sample array) array
type horizon_outcome = Within_limits | Outside_tolerance | Above_work_cap
type horizon_fit = { run : component_work_sample; outcome : horizon_outcome }
type horizon_tolerance_sample = { horizon : horizon; leapfrog_horizon : horizon_fit; rk4_horizon : horizon_fit }
type tolerance_crossing = First_crossing of phase_sample | Within_tolerance | Unavailable

let run_crossing ~component ~limit run =
  if component_magnitude component run <= limit then None
  else
    let history = run.history in
    let values = component_history component history in
    let frame = Option.get (Array.find_index (fun value -> abs_float value > limit) values) in
    Some (kepler_sample history.reference frame values.(frame))

let horizon_crossing ~component ~limit fit =
  if fit.outcome = Above_work_cap then Unavailable
  else match run_crossing ~component ~limit fit.run with
    | None -> Within_tolerance
    | Some crossing -> First_crossing crossing

type tolerance_excursion = { crossing : phase_sample; recovery : phase_sample option; interval_count : int }
type tolerance_exposure = { excursions : tolerance_excursion list; above_intervals : int }

let measure_exposure ~limit reference values =
  let last = Array.length values - 1 in
  let sample frame = kepler_sample reference frame values.(frame) in
  let rec boundary above frame =
    if frame <= last && (abs_float values.(frame) > limit) = above then boundary above (frame + 1) else frame in
  let rec collect next excursions above_intervals =
    if next > last then { excursions = List.rev excursions; above_intervals }
    else
      let crossing = sample next in
      let end_frame = boundary true (next + 1) in
      let recovery = if end_frame <= last then Some (sample end_frame) else None in
      let interval_count = min end_frame last - next in
      collect (boundary false end_frame) ({ crossing; recovery; interval_count } :: excursions)
        (above_intervals + interval_count) in
  collect (boundary false 0) [] 0

let run_exposure ~component ~limit run =
  if component_magnitude component run <= limit then { excursions = []; above_intervals = 0 }
  else measure_exposure ~limit run.history.reference (component_history component run.history)

let measure_replay_tolerances reference (run : run) ~component ~primary ~comparison =
  let metric = component_metric component in
  let values = Array.map (fun reading ->
    Materials.kilometers (Option.get (error_value metric reading))) run.readings in
  measure_exposure ~limit:primary reference values, measure_exposure ~limit:comparison reference values

let replay_tolerance_exposures ?(half_step = false) (result : result) ~component ~primary ~comparison =
  let run = if half_step then result.fine else result.coarse in
  measure_replay_tolerances result.reference run ~component ~primary ~comparison

type replay_step_above = Selected_step_above | Half_step_above
type tolerance_disagreement = { start_frame : int; end_frame : int; above : replay_step_above }

let tolerance_disagreements ~total_intervals selected half_step =
  let mark exposure =
    let above = Array.make total_intervals false in
    List.iter (fun excursion ->
      Array.fill above excursion.crossing.frame excursion.interval_count true) exposure.excursions;
    above in
  let selected = mark selected and half_step = mark half_step in
  let disagreement frame =
    match selected.(frame), half_step.(frame) with
    | true, false -> Some Selected_step_above
    | false, true -> Some Half_step_above
    | _ -> None in
  let rec boundary above frame =
    if frame < total_intervals && disagreement frame = Some above then boundary above (frame + 1)
    else frame in
  let rec collect windows frame =
    if frame = total_intervals then List.rev windows
    else match disagreement frame with
      | None -> collect windows (frame + 1)
      | Some above ->
        let end_frame = boundary above (frame + 1) in
        collect ({ start_frame = frame; end_frame; above } :: windows) end_frame in
  collect [] 0

let disagreement_interval_count windows =
  List.fold_left (fun count window -> count + window.end_frame - window.start_frame) 0 windows

type replay_disagreement_sample =
  { resolution : resolution; primary_intervals : int; comparison_intervals : int
  ; primary_both_above_intervals : int; comparison_both_above_intervals : int
  ; primary_both_within_intervals : int; comparison_both_within_intervals : int }

let replay_disagreement_sweep sweep ~component ~primary ~comparison =
  let exposures = Array.map (fun run ->
    measure_replay_tolerances sweep.reference_orbit run ~component ~primary ~comparison) sweep.runs in
  let total_intervals = intervals sweep.horizon in
  let count selected half_step =
    let differing = disagreement_interval_count (tolerance_disagreements ~total_intervals selected half_step) in
    (* Each shared exceedance is counted in both runs' totals. *)
    let both_above = (selected.above_intervals + half_step.above_intervals - differing) / 2 in
    let both_within = total_intervals - differing - both_above in
    differing, both_above, both_within in
  List.map (fun resolution ->
    let index = resolution_index resolution in
    let first, second = exposures.(index) and half_first, half_second = exposures.(index + 1) in
    let primary_intervals, primary_both_above_intervals, primary_both_within_intervals = count first half_first in
    let comparison_intervals, comparison_both_above_intervals, comparison_both_within_intervals = count second half_second in
    { resolution; primary_intervals; comparison_intervals
    ; primary_both_above_intervals; comparison_both_above_intervals
    ; primary_both_within_intervals; comparison_both_within_intervals }) resolutions

let horizon_exposure ~component ~limit fit =
  if fit.outcome = Above_work_cap then None else Some (run_exposure ~component ~limit fit.run)

let kepler_horizon_study cache ~shape =
  Array.map (fun horizon ->
    let leapfrog, rk4 = kepler_work_for_shape cache ~horizon shape in
    horizon, leapfrog, rk4) kepler_horizons

let horizon_fit_for_limits ~component ~limit ~force_limit =
  if not (valid_budget limit) || force_limit <= 0L then invalid_arg "Tolerance and force cap must be positive";
  fun samples ->
    let affordable = Array.to_list samples
      |> List.filter (fun (run : component_work_sample) -> Int64.of_int run.evaluations <= force_limit) in
    match affordable with
    | [] -> { run = samples.(0); outcome = Above_work_cap }
    | _ ->
      let chosen = tolerance_fit ~component ~limit (Array.of_list affordable) in
      { run = chosen.run; outcome = if chosen.meets then Within_limits else Outside_tolerance }

let horizon_tolerance_plan study ~component ~limit ~force_limit =
  let fit = horizon_fit_for_limits ~component ~limit ~force_limit in
  Array.map (fun (horizon, leapfrog, rk4) ->
    { horizon; leapfrog_horizon = fit leapfrog; rk4_horizon = fit rk4 }) study

type exposure_fit = { exposure_run : component_work_sample; exposure : tolerance_exposure option }
type eccentricity_exposure_sample = { shape : shape; leapfrog_exposure : exposure_fit; rk4_exposure : exposure_fit }

let exposure_by_eccentricity cache ~horizon ~component ~limit ~force_limit =
  let fit = horizon_fit_for_limits ~component ~limit ~force_limit in
  let measure runs =
    let chosen = fit runs in
    { exposure_run = chosen.run; exposure = horizon_exposure ~component ~limit chosen } in
  Array.map (fun (shape, leapfrog, rk4) ->
    { shape; leapfrog_exposure = measure leapfrog; rk4_exposure = measure rk4 })
    (kepler_work_study cache ~horizon)

let exposure_percent ~horizon exposure =
  100. *. float_of_int exposure.above_intervals /. float_of_int (intervals horizon)

let exposure_replay ~component run exposure =
  match exposure.excursions with
  | first :: _ -> first.crossing
  | [] -> component_peak component run.peaks

type exposure_breakpoint = { work_run : component_work_sample; work_exposure : tolerance_exposure }

let exposure_by_force_cap cache ~shape ~horizon ~component ~limit =
  let leapfrog, rk4 = kepler_work_for_shape cache ~horizon shape in
  let breakpoints runs =
    let add preceding (candidate : component_work_sample) =
      let force_limit = Int64.of_int candidate.evaluations in
      let fit = horizon_fit_for_limits ~component ~limit ~force_limit runs in
      match preceding with
      | previous :: _ when previous.work_run.steps = fit.run.steps -> preceding
      | _ ->
        let work_exposure = Option.get (horizon_exposure ~component ~limit fit) in
        { work_run = fit.run; work_exposure } :: preceding in
    Array.fold_left add [] runs |> List.rev |> Array.of_list in
  breakpoints leapfrog, breakpoints rk4

type share_work_study =
  { share_horizon : horizon; measured : (shape * exposure_breakpoint array * exposure_breakpoint array) array }

let measure_share ~component ~limit work_run =
  { work_run; work_exposure = run_exposure ~component ~limit work_run }

let share_work_study cache ~horizon ~component ~limit =
  if not (valid_budget limit) then invalid_arg "The component tolerance must be positive and finite";
  let measure = measure_share ~component ~limit in
  let measured = Array.map (fun (shape, leapfrog, rk4) -> shape, Array.map measure leapfrog, Array.map measure rk4)
    (kepler_work_study cache ~horizon) in
  { share_horizon = horizon; measured }

type share_fit = { chosen : exposure_breakpoint; meets_share : bool }
type eccentricity_share_sample = { shape : shape; leapfrog_share : share_fit; rk4_share : share_fit }

let smallest_share first rest =
  List.fold_left (fun best point ->
    if point.work_exposure.above_intervals < best.work_exposure.above_intervals then point else best) first rest

let select_share ~horizon ~maximum runs =
  match Array.find_opt (fun point -> exposure_percent ~horizon point.work_exposure <= maximum) runs with
  | Some chosen -> { chosen; meets_share = true }
  | None ->
    let chosen = smallest_share runs.(0) (Array.to_list runs) in
    { chosen; meets_share = false }

let share_target_plan study ~maximum =
  if not (valid_share maximum) then invalid_arg "The maximum share must be between 0 and 100";
  let fit = select_share ~horizon:study.share_horizon ~maximum in
  Array.map (fun (shape, leapfrog, rk4) -> { shape; leapfrog_share = fit leapfrog; rk4_share = fit rk4 }) study.measured

type share_horizon_study = (horizon * exposure_breakpoint array * exposure_breakpoint array) array
type share_horizon_outcome = Within_share_limits | Outside_share_target | Above_share_work_cap
type share_horizon_fit = { share_choice : exposure_breakpoint; share_outcome : share_horizon_outcome }
type share_horizon_sample =
  { share_length : horizon; leapfrog_share_horizon : share_horizon_fit; rk4_share_horizon : share_horizon_fit }

let share_horizon_outcome_key = function
  | Within_share_limits -> "within_limits"
  | Outside_share_target -> "outside_share_target"
  | Above_share_work_cap -> "above_work_cap"

let share_horizon_study cache ~shape ~component ~limit =
  if not (valid_budget limit) then invalid_arg "The component tolerance must be positive and finite";
  let measure = measure_share ~component ~limit in
  Array.map (fun (horizon, leapfrog, rk4) -> horizon, Array.map measure leapfrog, Array.map measure rk4)
    (kepler_horizon_study cache ~shape)

let share_horizon_studies cache ~component ~limit =
  Array.map (fun shape -> shape, share_horizon_study cache ~shape ~component ~limit) supported_shapes

let affordable_share_runs force_limit runs =
  Array.to_list runs |> List.filter (fun point -> Int64.of_int point.work_run.evaluations <= force_limit)

let share_cap_curve study ~horizon =
  let _, leapfrog, rk4 = Array.find_opt (fun (length, _, _) -> length = horizon) study |> Option.get in
  let changes runs =
    let add points point = match points with
      | previous :: _ when previous.work_exposure.above_intervals <= point.work_exposure.above_intervals -> points
      | _ -> point :: points in
    Array.fold_left add [] runs |> List.rev |> Array.of_list in
  changes leapfrog, changes rk4

let share_work_thresholds (leapfrog, rk4) =
  let ascending_target points =
    let length = Array.length points in
    Array.init length (fun index -> points.(length - index - 1)) in
  ascending_target leapfrog, ascending_target rk4

let required_work_at_target points ~horizon ~maximum =
  Array.fold_left (fun selected point ->
    if exposure_percent ~horizon point.work_exposure <= maximum then Some point else selected) None points

type share_work_comparison =
  { baseline_run : exposure_breakpoint option; stricter_run : exposure_breakpoint option; additional_evaluations : int option }

let stricter_work_cap_margin ~force_cap comparison =
  match force_cap, comparison.stricter_run with
  | Some cap, Some point -> Some (Int64.sub cap (Int64.of_int point.work_run.evaluations))
  | _ -> None

type share_cost_filter = All_results | Stricter_within_cap | Stricter_over_cap | Stricter_missing

let share_cost_matches ~filter ~force_cap comparison =
  match filter with
  | All_results -> true
  | Stricter_missing -> Option.is_none comparison.stricter_run
  | Stricter_within_cap -> Option.fold ~none:false ~some:(fun margin -> margin >= 0L) (stricter_work_cap_margin ~force_cap comparison)
  | Stricter_over_cap -> Option.fold ~none:false ~some:(fun margin -> margin < 0L) (stricter_work_cap_margin ~force_cap comparison)

let compare_share_work curves ~horizon targets =
  let compare points =
    let baseline_run = required_work_at_target points ~horizon ~maximum:targets.baseline_target in
    let stricter_run = required_work_at_target points ~horizon ~maximum:targets.stricter_target in
    let additional_evaluations = match baseline_run, stricter_run with
      | Some baseline, Some stricter -> Some (stricter.work_run.evaluations - baseline.work_run.evaluations)
      | _ -> None in
    { baseline_run; stricter_run; additional_evaluations } in
  let leapfrog, rk4 = share_work_thresholds curves in
  compare leapfrog, compare rk4

type eccentricity_share_cost = { shape : shape; leapfrog_cost : share_work_comparison; rk4_cost : share_work_comparison }

let compare_share_work_by_eccentricity studies ~horizon targets =
  Array.map (fun (shape, study) ->
    let leapfrog_cost, rk4_cost = compare_share_work (share_cap_curve study ~horizon) ~horizon targets in
    { shape; leapfrog_cost; rk4_cost }) studies

let compare_share_work_by_length studies targets =
  Array.map (fun horizon -> horizon, compare_share_work_by_eccentricity studies ~horizon targets) kepler_horizons

type share_cost_cap_counts = { within_cap : int; over_cap : int; missing_fits : int }

let summarize_share_cost_caps ~force_cap comparisons =
  let add counts result =
    match stricter_work_cap_margin ~force_cap result with
    | Some margin when margin >= 0L -> { counts with within_cap = counts.within_cap + 1 }
    | Some _ -> { counts with over_cap = counts.over_cap + 1 }
    | None when Option.is_none result.stricter_run -> { counts with missing_fits = counts.missing_fits + 1 }
    | None -> counts in
  let empty = { within_cap = 0; over_cap = 0; missing_fits = 0 } in
  Array.fold_left (fun counts (_, samples) ->
    Array.fold_left (fun (leapfrog, rk4) sample ->
      add leapfrog sample.leapfrog_cost, add rk4 sample.rk4_cost) counts samples)
    (empty, empty) comparisons

type share_cost_cap_status = Within_cap of int | Over_cap of int | No_tested_fit

type share_cost_cap_change =
  { change_horizon : horizon; change_shape : shape; change_solver : solver
  ; primary_status : share_cost_cap_status; comparison_status : share_cost_cap_status }

let compare_share_cost_cap_changes ~force_cap ~primary ~comparison =
  let status result =
    match result.stricter_run with
    | None -> No_tested_fit
    | Some point ->
      let work = point.work_run.evaluations in
      if Int64.of_int work <= force_cap then Within_cap work else Over_cap work in
  let same_status primary comparison =
    match primary, comparison with
    | Within_cap _, Within_cap _ | Over_cap _, Over_cap _ | No_tested_fit, No_tested_fit -> true
    | _ -> false in
  let changes = Array.fold_left (fun changes (horizon, primary_cases) ->
    match Array.find_opt (fun (candidate, _) -> candidate = horizon) comparison with
    | None -> changes
    | Some (_, comparison_cases) ->
      Array.fold_left (fun changes primary_case ->
        let shape = primary_case.shape in
        match Array.find_opt (fun candidate -> candidate.shape = shape) comparison_cases with
        | None -> changes
        | Some comparison_case ->
          let add changes solver primary_cost comparison_cost =
            let primary_status = status primary_cost and comparison_status = status comparison_cost in
            if same_status primary_status comparison_status then changes
            else { change_horizon = horizon; change_shape = shape; change_solver = solver
                 ; primary_status; comparison_status } :: changes in
          add (add changes Leapfrog primary_case.leapfrog_cost comparison_case.leapfrog_cost)
            Rk4 primary_case.rk4_cost comparison_case.rk4_cost) changes primary_cases)
    [] primary in
  List.rev changes

type share_cost_cap_step = { cap_evaluations : int; leapfrog_within : int; rk4_within : int }

let share_cost_cap_steps comparisons =
  let module By_work = Map.Make (Int) in
  let add solver thresholds result =
    match result.stricter_run with
    | None -> thresholds
    | Some point ->
      By_work.update point.work_run.evaluations (fun previous ->
        let leapfrog, rk4 = Option.value previous ~default:(0, 0) in
        Some (if solver = Leapfrog then leapfrog + 1, rk4 else leapfrog, rk4 + 1)) thresholds in
  let thresholds = Array.fold_left (fun thresholds (_, samples) ->
    Array.fold_left (fun thresholds sample ->
      add Rk4 (add Leapfrog thresholds sample.leapfrog_cost) sample.rk4_cost) thresholds samples)
    By_work.empty comparisons in
  let _, _, reversed = By_work.fold (fun cap_evaluations (leapfrog, rk4) (lf, rk, steps) ->
    let leapfrog_within = lf + leapfrog and rk4_within = rk + rk4 in
    leapfrog_within, rk4_within, { cap_evaluations; leapfrog_within; rk4_within } :: steps)
    thresholds (0, 0, []) in
  Array.of_list (List.rev reversed)

let share_cost_cap_total_at ~force_cap steps =
  Array.fold_left (fun count step ->
    if Int64.of_int step.cap_evaluations <= force_cap then step.leapfrog_within + step.rk4_within else count) 0 steps

type share_cost_ranking = Added_evaluations | Percentage_increase
type share_cost_increase = { extra_evaluations : int; baseline_evaluations : int }

let share_cost_increase cost =
  match cost.baseline_run, cost.additional_evaluations with
  | Some baseline, Some extra_evaluations ->
    Some { extra_evaluations; baseline_evaluations = baseline.work_run.evaluations }
  | _ -> None

let share_cost_percent work =
  100. *. float_of_int work.extra_evaluations /. float_of_int work.baseline_evaluations

type share_cost_summary =
  { largest_increase : share_cost_increase option
  ; largest_cases : ((horizon * shape) * share_cost_increase) list
  ; baseline_only : (horizon * shape) list; neither_fits : (horizon * shape) list }

let summarize_share_costs ?(rank_by = Added_evaluations) comparisons =
  let cases = Array.to_list comparisons |> List.concat_map (fun (horizon, samples) ->
    Array.to_list samples |> List.map (fun sample -> (horizon, sample.shape), sample)) in
  let compare left right = match rank_by with
    | Added_evaluations -> Int.compare left.extra_evaluations right.extra_evaluations
    | Percentage_increase ->
      let product increase baseline = Int64.mul (Int64.of_int increase) (Int64.of_int baseline) in
      Int64.compare (product left.extra_evaluations right.baseline_evaluations)
        (product right.extra_evaluations left.baseline_evaluations) in
  let summarize pick =
    let paired, missing = List.partition_map (fun (location, sample) ->
      let cost = pick sample in
      match share_cost_increase cost with
      | Some work -> Either.Left (location, work)
      | None -> Either.Right (location, Option.is_some cost.baseline_run)) cases in
    let largest_increase = List.fold_left (fun largest (_, work) ->
      match largest with Some best when compare work best <= 0 -> largest | _ -> Some work) None paired in
    let largest_cases = match largest_increase with
      | Some best when best.extra_evaluations > 0 -> List.filter (fun (_, work) -> compare work best = 0) paired
      | _ -> [] in
    let baseline_only, neither_fits = List.partition_map (fun (location, has_baseline) ->
      if has_baseline then Either.Left location else Either.Right location) missing in
    { largest_increase; largest_cases; baseline_only; neither_fits } in
  summarize (fun sample -> sample.leapfrog_cost), summarize (fun sample -> sample.rk4_cost)

type share_horizon_requirement = { required_length : horizon; leapfrog_required : share_fit; rk4_required : share_fit }

let share_horizon_requirements study ~maximum =
  if not (valid_share maximum) then invalid_arg "The maximum share must be between 0 and 100";
  Array.map (fun (horizon, leapfrog, rk4) ->
    let fit = select_share ~horizon ~maximum in
    { required_length = horizon; leapfrog_required = fit leapfrog; rk4_required = fit rk4 }) study

let share_requirements_by_eccentricity studies ~maximum =
  Array.map (fun (shape, study) -> shape, share_horizon_requirements study ~maximum) studies

let share_horizon_plan study ~maximum ~force_limit =
  if not (valid_share maximum) || force_limit <= 0L then invalid_arg "The share and work cap must be valid";
  let fit horizon runs =
    let affordable = affordable_share_runs force_limit runs in
    match affordable with
    | [] -> { share_choice = runs.(0); share_outcome = Above_share_work_cap }
    | _ ->
      let fit = select_share ~horizon ~maximum (Array.of_list affordable) in
      { share_choice = fit.chosen; share_outcome = if fit.meets_share then Within_share_limits else Outside_share_target } in
  Array.map (fun (horizon, leapfrog, rk4) ->
    { share_length = horizon; leapfrog_share_horizon = fit horizon leapfrog; rk4_share_horizon = fit horizon rk4 }) study

type longest_share_fit = { fit_length : horizon; fit_choice : exposure_breakpoint }

let longest_share_fit samples solver =
  Array.fold_left (fun best sample ->
    let fit = match solver with Leapfrog -> sample.leapfrog_share_horizon | Rk4 -> sample.rk4_share_horizon in
    if fit.share_outcome = Within_share_limits
       && Option.fold ~none:true ~some:(fun previous -> orbits sample.share_length > orbits previous.fit_length) best
    then Some { fit_length = sample.share_length; fit_choice = fit.share_choice } else best) None samples

let longest_share_horizon samples solver = Option.map (fun fit -> fit.fit_length) (longest_share_fit samples solver)

type share_horizon_breakpoint = { minimum_percent : float; qualified : longest_share_fit }

let share_horizon_curve study ~force_limit =
  if force_limit <= 0L then invalid_arg "The work cap must be positive";
  let changes select =
    (* Visit the longest horizons first. A shorter one only has a plateau if
       it qualifies at a strictly smaller target than every longer one. *)
    let add (horizon, leapfrog, rk4) points =
      match affordable_share_runs force_limit (select leapfrog rk4) with
      | [] -> points
      | first :: rest ->
        let choice = smallest_share first rest in
        let minimum_percent = exposure_percent ~horizon choice.work_exposure in
        match points with
        | next :: _ when minimum_percent >= next.minimum_percent -> points
        | _ -> { minimum_percent; qualified = { fit_length = horizon; fit_choice = choice } } :: points in
    Array.fold_right add study [] |> Array.of_list in
  changes (fun leapfrog _ -> leapfrog), changes (fun _ rk4 -> rk4)

type eccentricity_share_horizon_sample =
  { shape : shape; leapfrog_longest_share : longest_share_fit option; rk4_longest_share : longest_share_fit option }

let longest_share_by_eccentricity plans =
  Array.map (fun (shape, results) ->
    { shape; leapfrog_longest_share = longest_share_fit results Leapfrog; rk4_longest_share = longest_share_fit results Rk4 }) plans

type longest_horizon_fit = { fit_horizon : horizon; fit_run : component_work_sample }
type eccentricity_horizon_sample =
  { shape : shape; leapfrog_longest : longest_horizon_fit option; rk4_longest : longest_horizon_fit option }

let longest_fitting_horizon results solver =
  Array.fold_left (fun best sample ->
    let fit = match solver with Leapfrog -> sample.leapfrog_horizon | Rk4 -> sample.rk4_horizon in
    if fit.outcome = Within_limits
       && Option.fold ~none:true ~some:(fun previous -> orbits sample.horizon > orbits previous.fit_horizon) best
    then Some { fit_horizon = sample.horizon; fit_run = fit.run }
    else best) None results

let horizon_plan_by_eccentricity cache ~component ~limit ~force_limit =
  Array.map (fun shape ->
    let study = kepler_horizon_study cache ~shape in
    let results = horizon_tolerance_plan study ~component ~limit ~force_limit in
    { shape; leapfrog_longest = longest_fitting_horizon results Leapfrog; rk4_longest = longest_fitting_horizon results Rk4 })
    supported_shapes

let turnaround_sweep sweep resolution =
  let forward = comparison sweep resolution in
  let last = Array.length forward.reference - 1 in
  let initial = initial_bodies (eccentricity sweep.shape) in
  let count = steps resolution in
  let coarse = integrate sweep.solver sweep.horizon count initial in
  let fine = integrate sweep.solver sweep.horizon (2 * count) initial in
  let final steps turnaround (frames : sample array) reading =
    let returned = return_trajectory sweep steps turnaround frames.(turnaround).bodies in
    return_sample reading returned.(turnaround).bodies in
  let sample_count = 8 in
  Array.init sample_count (fun index ->
    let turn_frame = (index + 1) * last / sample_count in
    { turn_frame
    ; coarse_end = final count turn_frame coarse forward.coarse.readings.(0)
    ; fine_end = final (2 * count) turn_frame fine forward.fine.readings.(0) })

let meters_per_second speed = 1000. *. Materials.kilometers speed /. (365.25 *. 86400.)

let convergence ?(objective = Position_error) sweep =
  Array.mapi (fun index run ->
    let value = objective_peak objective run in
    let observed_order =
      if index = 0 then None
      else
        let previous = objective_peak objective sweep.runs.(index - 1) in
        if previous > 0. && value > 0. then Some (log (previous /. value) /. log 2.)
        else None in
    { steps = step_counts.(index); peak_error = peak_error run; objective_peak = value; observed_order }) sweep.runs

let meets_budget ~budget_km sample =
  valid_budget budget_km && Materials.kilometers sample.peak_error <= budget_km

let resolution_within_budget ~budget_km samples =
  Array.find_opt (meets_budget ~budget_km) samples

type work_sample = { solver : solver; steps : int; evaluations : int; peak_error : float; objective_peak : float }
type force_plan = { leapfrog : work_sample option; rk4 : work_sample option; best : work_sample option }

let better_run first second =
  match first, second with
  | None, candidate | candidate, None -> candidate
  | Some a, Some b ->
    if (b.objective_peak, b.evaluations) < (a.objective_peak, a.evaluations) then second else first

let force_plan ?(objective = Position_error) ~limit (leapfrog, rk4) =
  let best_within_budget (sweep : sweep) =
    Array.mapi (fun index run ->
      let steps = step_counts.(index) in
      let evaluations = force_evaluations sweep.solver sweep.horizon steps in
      if Int64.of_int evaluations <= limit then
        Some { solver = sweep.solver; steps; evaluations; peak_error = peak_error run; objective_peak = objective_peak objective run }
      else None) sweep.runs
    |> Array.fold_left better_run None in
  let leapfrog = best_within_budget leapfrog and rk4 = best_within_budget rk4 in
  { leapfrog; rk4; best = better_run leapfrog rk4 }
