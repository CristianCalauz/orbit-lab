type density_basis = Composition | Mass_radius
type direction = Clockwise | Counterclockwise
type rotation = No_spin | Spinning of float * direction

let density (system : Scenario.system) (body : Physics.body) =
  if Physics.is_tracer body then None
  else
    match List.assoc_opt body.id system.recipes with
    | Some recipe -> Some (Materials.density recipe, Composition)
    | None -> Some (Materials.bulk_density ~mass:body.mass ~radius:body.radius, Mass_radius)

let rotation (body : Physics.body) =
  if body.spin = 0. then No_spin
  else
    let direction = if body.spin > 0. then Counterclockwise else Clockwise in
    Spinning (Physics.spin_hours body.spin, direction)

let magnetism (system : Scenario.system) id =
  Option.value (List.assoc_opt id system.magnetism) ~default:Magnetism.none
