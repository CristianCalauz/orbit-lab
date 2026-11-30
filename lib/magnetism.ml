type field = Unspecified | Dipole of float

type conditions = { conducting_liquid : bool; convection : bool }
type settings = { field : field; core : conditions option }

let unspecified = Unspecified
let none = { field = unspecified; core = None }

let dipole strength =
  if Float.is_finite strength && strength > 0. then Some (Dipole strength) else None

let surface_strength = function Unspecified -> None | Dipole strength -> Some strength

let equatorial_at ~radius_ratio field =
  if Float.is_finite radius_ratio && radius_ratio >= 1. then
    let inverse = 1. /. radius_ratio in
    Option.map (fun strength -> strength *. (inverse *. inverse *. inverse)) (surface_strength field)
  else None

let missing_conditions ~rotating core =
  let assumptions = Option.value core ~default:{ conducting_liquid = false; convection = false } in
  List.filter_map (fun (present, name) -> if present then None else Some name)
    [ assumptions.conducting_liquid, "conducting liquid"
    ; assumptions.convection, "convection"
    ; rotating, "rotation"
    ]
