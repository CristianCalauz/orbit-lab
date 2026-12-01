type field = Unspecified | Dipole of float

type conditions = { conducting_liquid : bool; convection : bool }
type settings = { field : field; core : conditions option }

let unspecified = Unspecified
let none = { field = unspecified; core = None }

let dipole strength =
  if Float.is_finite strength && strength > 0. then Some (Dipole strength) else None

let surface_strength = function Unspecified -> None | Dipole strength -> Some strength

let strength_at ~radius_ratio ~latitude_degrees field =
  if Float.is_finite radius_ratio && radius_ratio >= 1.
     && Float.is_finite latitude_degrees && abs_float latitude_degrees <= 90. then
    let inverse = 1. /. radius_ratio in
    let sine = sin (latitude_degrees *. Float.pi /. 180.) in
    let scale = inverse *. inverse *. inverse *. sqrt (1. +. 3. *. sine *. sine) in
    Option.bind (surface_strength field) (fun strength ->
      let value = strength *. scale in
      if Float.is_finite value then Some value else None)
  else None

let equatorial_at ~radius_ratio field = strength_at ~radius_ratio ~latitude_degrees:0. field

let missing_conditions ~rotating core =
  let assumptions = Option.value core ~default:{ conducting_liquid = false; convection = false } in
  List.filter_map (fun (present, name) -> if present then None else Some name)
    [ assumptions.conducting_liquid, "conducting liquid"
    ; assumptions.convection, "convection"
    ; rotating, "rotation"
    ]
