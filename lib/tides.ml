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
