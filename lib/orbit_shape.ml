type direction = Counterclockwise | Clockwise
type t = { eccentricity : float; direction : direction }

type estimate = { periapsis : float; apoapsis : float; period : float }

let make ~eccentricity ~direction =
  if Float.is_finite eccentricity && eccentricity >= 0. && eccentricity < 1. then
    Ok { eccentricity; direction }
  else Error "Eccentricity must be at least 0 and less than 1."

let circular = { eccentricity = 0.; direction = Counterclockwise }

let apoapsis shape distance = distance *. (1. +. shape.eccentricity) /. (1. -. shape.eccentricity)

let estimate shape ~primary_mass ~mass ~distance =
  let axis = distance /. (1. -. shape.eccentricity) in
  { periapsis = distance; apoapsis = apoapsis shape distance
  ; period = sqrt (axis *. axis *. axis /. (primary_mass +. mass))
  }

let initial_state shape ~around ~mass ~distance ~phase =
  Physics.periapsis_orbit ~around ~mass ~distance ~apoapsis:(apoapsis shape distance) ~phase
    ~clockwise:(shape.direction = Clockwise)
