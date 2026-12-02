open Physics

type t =
  { separation : float
  ; near_outward : float
  ; far_outward : float
  ; surface_gravity : float
  ; fluid_roche_distance : float option
  }

let seconds_per_year = 365.25 *. 86_400.
let gravity_si = gravity *. Materials.kilometers 1. *. 1000. /. (seconds_per_year ** 2.)
let positive value = Float.is_finite value && value > 0.

let estimate ~(reference : body) body =
  let separation = distance reference.position body.position in
  if body.id = reference.id || not (positive separation && positive body.mass && positive body.radius
    && positive reference.mass && positive reference.radius) || separation < body.radius +. reference.radius
  then None
  else
    let proportion = body.radius /. separation in
    let near_distance = separation -. body.radius in
    let far_distance = separation +. body.radius in
    (* Factor the difference of inverse squares so a distant perturber
       still gives a measurable tide when the two accelerations round alike. *)
    let near_outward = gravity_si *. reference.mass /. near_distance /. near_distance
      *. proportion *. (2. -. proportion) in
    let far_outward = gravity_si *. reference.mass /. far_distance /. far_distance
      *. proportion *. (2. +. proportion) in
    let surface_gravity = gravity_si *. body.mass /. body.radius /. body.radius in
    let roche = 2.44 *. body.radius *. Float.cbrt (reference.mass /. body.mass) in
    let fluid_roche_distance =
      if reference.mass /. body.mass >= 10. && positive roche then Some roche else None in
    if positive near_outward && positive far_outward && positive surface_gravity then
      Some { separation; near_outward; far_outward; surface_gravity; fluid_roche_distance }
    else None

type synchronization =
  { initial_spin : float
  ; synchronous_spin : float
  ; relaxation_years : float
  ; inertia_kg_m2 : float
  }

let synchronization ~(reference : body) body (orbit : Orbit_estimate.t) ~response_seconds =
  match orbit.path, orbit.eccentricity, orbit.period, orbit.direction, orbit.periapsis with
  | Elliptic axis, Some eccentricity, Some period, Some direction, Some nearest
    when body.id <> reference.id && positive body.mass && positive reference.mass
      && positive body.radius && positive reference.radius && Float.is_finite body.spin
      && positive response_seconds && positive axis && positive period
      && eccentricity <= 0.05 && nearest >= body.radius +. reference.radius ->
    let sign = match direction with Orbit_shape.Clockwise -> -1. | Counterclockwise -> 1. in
    let synchronous_spin = sign *. 2. *. Float.pi /. period in
    let moment = inertia ~mass:body.mass ~radius:body.radius in
    let inertia_kg_m2 =
      inertia ~mass:(Materials.kilograms body.mass) ~radius:(Materials.kilometers body.radius *. 1000.) in
    let coupling = 3. *. gravity *. reference.mass *. reference.mass
      *. ((body.radius /. axis) ** 5.) /. axis *. (response_seconds /. seconds_per_year) in
    let relaxation_years = moment /. coupling in
    if Float.is_finite synchronous_spin && positive relaxation_years
       && Float.is_finite (5. *. relaxation_years) && positive inertia_kg_m2 then
      Some { initial_spin = body.spin; synchronous_spin; relaxation_years; inertia_kg_m2 }
    else None
  | _ -> None

let spin_after model ~years =
  if not (Float.is_finite years) || years < 0. then None
  else
    let fraction = -.expm1 (-.years /. model.relaxation_years) in
    Some (((1. -. fraction) *. model.initial_spin) +. (fraction *. model.synchronous_spin))

type heating = { torque_nm : float; power_watts : float; heat_joules : float }

let heating_after model ~years =
  if not (Float.is_finite years) || years < 0. then None
  else
    let elapsed = years /. model.relaxation_years in
    let initial_offset = (model.initial_spin -. model.synchronous_spin) /. seconds_per_year in
    let offset = initial_offset *. exp (-.elapsed) in
    let torque_nm = -.offset /. (model.relaxation_years *. seconds_per_year) *. model.inertia_kg_m2 in
    let power_watts = -.torque_nm *. offset in
    let heat_joules = 0.5 *. model.inertia_kg_m2 *. initial_offset *. initial_offset
      *. (-.expm1 (-2. *. elapsed)) in
    if Float.is_finite torque_nm && Float.is_finite power_watts && Float.is_finite heat_joules then
      Some { torque_nm; power_watts; heat_joules }
    else None
