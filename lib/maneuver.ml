open Physics

type direction = Along_velocity | Against_velocity | Radial_out | Radial_in

let seconds_per_year = 365.25 *. 86_400.
let km_per_au = Materials.kilometers 1.
let speed_km_s vector = norm vector *. km_per_au /. seconds_per_year

let increment ~(reference : body) (body : body) ~direction ~delta_km_s =
  if body.id = reference.id || not (Float.is_finite reference.mass && reference.mass > 0.) then
    Error "Choose another massive body as the reference."
  else if not (Float.is_finite delta_km_s) || delta_km_s <= 0. then
    Error "Enter a positive speed change."
  else
    let axis, sign =
      match direction with
      | Along_velocity -> subtract body.velocity reference.velocity, 1.
      | Against_velocity -> subtract body.velocity reference.velocity, -1.
      | Radial_out -> subtract body.position reference.position, 1.
      | Radial_in -> subtract body.position reference.position, -1.
    in
    let length = norm axis in
    if not (Float.is_finite length) || length <= 0. then
      Error (match direction with
        | Along_velocity | Against_velocity -> "Relative velocity is zero. Choose a radial direction."
        | Radial_out | Radial_in -> "The bodies share a position, so there is no radial direction.")
    else
      let magnitude = sign *. delta_km_s *. (seconds_per_year /. km_per_au) in
      let unit = { x = axis.x /. length; y = axis.y /. length } in
      let delta = scale magnitude unit in
      let velocity = add body.velocity delta in
      if not (valid_velocity velocity) then
        Error "This change would exceed the setup’s velocity range."
      else if velocity = body.velocity then
        Error "This change is too small to affect the velocity."
      else Ok delta

let change ~reference body ~direction ~delta_km_s =
  Result.map (add body.velocity) (increment ~reference body ~direction ~delta_km_s)
