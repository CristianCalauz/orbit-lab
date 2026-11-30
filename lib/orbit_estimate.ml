open Physics

type path = Elliptic of float | Parabolic | Hyperbolic of float | Radial

type t =
  { path : path
  ; eccentricity : float option
  ; direction : Orbit_shape.direction option
  ; periapsis : float option
  ; apoapsis : float option
  ; period : float option
  ; specific_energy : float
  ; position : vector
  ; axis : vector
  ; parameter : float
  }

let estimate ~(reference : body) (body : body) =
  let position = subtract body.position reference.position in
  let velocity = subtract body.velocity reference.velocity in
  let radius = Float.hypot position.x position.y in
  let speed = Float.hypot velocity.x velocity.y in
  let mu = gravity *. (reference.mass +. body.mass) in
  if body.id = reference.id || reference.mass <= 0. || body.mass < 0.
     || radius <= 0. || not (Float.is_finite radius && Float.is_finite speed && Float.is_finite mu)
  then None
  else
    let radial = { x = position.x /. radius; y = position.y /. radius } in
    let potential = mu /. radius in
    let specific_energy = 0.5 *. speed *. speed -. potential in
    let angular = position.x *. velocity.y -. position.y *. velocity.x in
    if not (Float.is_finite specific_energy && Float.is_finite angular) then None
    else if abs_float angular <= 1e-12 *. radius *. max speed (sqrt potential) then
      Some { path = Radial; eccentricity = None; direction = None; periapsis = None; apoapsis = None
           ; period = None; specific_energy; position; axis = radial; parameter = 0.
           }
    else
      let e_vector =
        { x = velocity.y *. angular /. mu -. radial.x
        ; y = -.velocity.x *. angular /. mu -. radial.y
        }
      in
      let raw_eccentricity = Float.hypot e_vector.x e_vector.y in
      let axis =
        if raw_eccentricity < 1e-12 then radial
        else { x = e_vector.x /. raw_eccentricity; y = e_vector.y /. raw_eccentricity }
      in
      let path =
        if abs_float specific_energy <= 1e-12 *. potential then Parabolic
        else if specific_energy < 0. then Elliptic (-.mu /. (2. *. specific_energy))
        else Hyperbolic (mu /. (2. *. specific_energy))
      in
      let eccentricity = if path = Parabolic then 1. else raw_eccentricity in
      let parameter = angular *. angular /. mu in
      let periapsis = parameter /. (1. +. eccentricity) in
      let apoapsis, period =
        match path with
        | Elliptic semimajor ->
          Some (semimajor *. (1. +. eccentricity)),
          Some (2. *. Float.pi *. sqrt (semimajor *. semimajor *. semimajor /. mu))
        | _ -> None, None
      in
      let direction = if angular > 0. then Orbit_shape.Counterclockwise else Clockwise in
      Some { path; eccentricity = Some eccentricity; direction = Some direction; periapsis = Some periapsis
           ; apoapsis; period; specific_energy; position; axis; parameter
           }

let curve orbit =
  let points from until coordinate =
    Array.init 129 (fun i ->
      let t = from +. (until -. from) *. float_of_int i /. 128. in
      let x, y = coordinate t in
      { x = orbit.axis.x *. x -. orbit.axis.y *. y; y = orbit.axis.y *. x +. orbit.axis.x *. y })
  in
  match orbit.path, orbit.periapsis, orbit.eccentricity with
  | Elliptic a, Some q, _ ->
    let b = sqrt (a *. orbit.parameter) in
    points 0. (2. *. Float.pi) (fun t -> q -. (2. *. a *. (sin (t /. 2.) ** 2.)), b *. sin t)
  | Parabolic, Some q, _ ->
    let radius = max (1.3 *. norm orbit.position) (3.5 *. q) in
    let limit = sqrt (radius /. q -. 1.) in
    points (-.limit) limit (fun t -> q *. (1. -. t *. t), 2. *. q *. t)
  | Hyperbolic a, Some q, Some e ->
    let radius = max (1.3 *. norm orbit.position) (3.5 *. q) in
    let excess = (radius -. q) /. (a *. e) in
    let limit = log1p (excess +. sqrt (excess *. (excess +. 2.))) in
    let b = sqrt (a *. orbit.parameter) in
    points (-.limit) limit (fun t -> q -. (2. *. a *. (sinh (t /. 2.) ** 2.)), b *. sinh t)
  | _ -> [||]
