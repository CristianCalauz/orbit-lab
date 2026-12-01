type field = Unspecified | Dipole of float

type conditions = { conducting_liquid : bool; convection : bool }
type settings = { field : field; core : conditions option }
type sample = { magnitude : float; direction : float * float; inclination_degrees : float }

let unspecified = Unspecified
let none = { field = unspecified; core = None }

let dipole strength =
  if Float.is_finite strength && strength > 0. then Some (Dipole strength) else None

let surface_strength = function Unspecified -> None | Dipole strength -> Some strength

let valid_latitude latitude_degrees =
  Float.is_finite latitude_degrees && abs_float latitude_degrees <= 90.

let latitude_trig latitude_degrees =
  let latitude = latitude_degrees *. Float.pi /. 180. in
  sin latitude, cos latitude

let inclination sine cosine = atan2 (2. *. sine) cosine *. 180. /. Float.pi

let inclination_at ~latitude_degrees =
  if valid_latitude latitude_degrees then
    let sine, cosine = latitude_trig latitude_degrees in
    Some (inclination sine cosine)
  else None

let sample_at ~radius_ratio ~latitude_degrees field =
  if Float.is_finite radius_ratio && radius_ratio >= 1. && valid_latitude latitude_degrees then
    let inverse = 1. /. radius_ratio in
    let sine, cosine = latitude_trig latitude_degrees in
    let factor = sqrt (1. +. 3. *. sine *. sine) in
    let scale = inverse *. inverse *. inverse *. factor in
    Option.bind (surface_strength field) (fun strength ->
      let magnitude = strength *. scale in
      if not (Float.is_finite magnitude) then None
      else
        (* The dipole points inward at the north pole. Convert its radial and
           northward components to a unit direction in the meridian plane. *)
        let radial = -2. *. sine and northward = cosine in
        let direction =
          (radial *. cosine -. northward *. sine) /. factor,
          (radial *. sine +. northward *. cosine) /. factor
        in
        let inclination_degrees = inclination sine cosine in
        Some { magnitude; direction; inclination_degrees })
  else None

let strength_at ~radius_ratio ~latitude_degrees field =
  Option.map (fun sample -> sample.magnitude) (sample_at ~radius_ratio ~latitude_degrees field)

let equatorial_at ~radius_ratio field = strength_at ~radius_ratio ~latitude_degrees:0. field

let strength_ratio ~current ~pinned =
  match current, pinned with
  | Some current, Some pinned when current > 0. && pinned > 0. ->
    let ratio = current /. pinned in
    if Float.is_finite ratio && ratio > 0. then Some ratio else None
  | _ -> None

let missing_conditions ~rotating core =
  let assumptions = Option.value core ~default:{ conducting_liquid = false; convection = false } in
  List.filter_map (fun (present, name) -> if present then None else Some name)
    [ assumptions.conducting_liquid, "conducting liquid"
    ; assumptions.convection, "convection"
    ; rotating, "rotation"
    ]
