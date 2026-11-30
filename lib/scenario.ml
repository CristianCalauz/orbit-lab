open Physics

type preset = Solar | Binary | Encounter | Composition_demo

type system =
  { bodies : body array
  ; recipes : (int * Materials.recipe) list
  }

type size = Radius of float | Composition of Materials.recipe

type planet =
  { name : string
  ; mass : float
  ; size : size
  ; parent : int
  ; distance : float
  ; phase : float
  }

let presets = [ Solar; Binary; Encounter; Composition_demo ]

let key = function
  | Solar -> "solar"
  | Binary -> "binary"
  | Encounter -> "encounter"
  | Composition_demo -> "composition"

let label = function
  | Solar -> "Sun & Earth"
  | Binary -> "Binary stars"
  | Encounter -> "Close encounter"
  | Composition_demo -> "Compare compositions"

let description = function
  | Solar -> "A nearly circular Earth orbit. Add another planet to see how it changes the system."
  | Binary -> "Two stars of comparable mass orbit their shared center of mass."
  | Encounter -> "Two heavy planets start on nearby orbits and pull each other off course."
  | Composition_demo -> "These two planets have the same mass. Select either to inspect how its recipe affects its density and size."

let body id name mass radius : body =
  { id; name; mass; radius; position = { x = 0.; y = 0. }; velocity = { x = 0.; y = 0. } }

let orbit around ~distance ~phase (body : body) =
  let position, velocity = circular_orbit ~around ~mass:body.mass ~distance ~phase in
  { body with position; velocity }

let system ?(recipes = []) bodies = { bodies = recenter bodies; recipes }

let initial = function
  | Solar ->
    let sun = body 0 "Sun" 1. 0.00465 in
    system [| sun; orbit sun ~distance:1. ~phase:0.4 (body 1 "Earth" 0.000003003 0.0000426) |]
  | Binary ->
    let primary = body 0 "Aster" 1. 0.00465 in
    system [| primary; orbit primary ~distance:1.8 ~phase:0.45 (body 1 "Vela" 0.65 0.0037) |]
  | Encounter ->
    let sun = body 0 "Sun" 1. 0.00465 in
    system
      [| sun
       ; orbit sun ~distance:0.95 ~phase:0.65 (body 1 "Kepler" 0.014 0.0007)
       ; orbit sun ~distance:1.34 ~phase:0.24 (body 2 "Tess" 0.021 0.001)
      |]
  | Composition_demo ->
    let sun = body 0 "Sun" 1. 0.00465 in
    let mass = 0.000003003 in
    let recipe parts =
      match Materials.make_recipe parts with
      | Ok recipe -> recipe
      | Error _ -> invalid_arg "Invalid built-in composition"
    in
    let iron_rich = recipe [ Materials.Iron, 9000; Materials.Nickel, 1000 ] in
    let silicon_rich = recipe [ Materials.Iron, 1000; Materials.Silicon, 9000 ] in
    let planet id name phase recipe =
      orbit sun ~distance:1. ~phase (body id name mass (Materials.radius_au ~mass recipe))
    in
    system ~recipes:[ 1, iron_rich; 2, silicon_rich ]
      [| sun
       ; planet 1 "Iron-rich" 0.4 iron_rich
       ; planet 2 "Silicon-rich" (0.4 +. Float.pi) silicon_rich
      |]

let limit = 16
let within low high value = Float.is_finite value && value >= low && value <= high
let valid_mass = within 1e-9 5.

let add current (planet : planet) =
  let bodies = current.bodies in
  let name = String.trim planet.name in
  let radius, recipe =
    match planet.size with
    | Radius radius -> radius, None
    | Composition recipe -> Materials.radius_au ~mass:planet.mass recipe, Some recipe
  in
  if Array.length bodies >= limit then Error "The system can hold up to 16 bodies."
  else if name = "" || String.length name > 40 then Error "Enter a name between 1 and 40 bytes."
  else if not (valid_mass planet.mass) then Error "Mass must be between 0.000000001 and 5 M☉."
  else if not (within 1e-6 0.05 radius) then Error "Body radius must be between 0.000001 and 0.05 AU."
  else if not (within 0.2 6. planet.distance) then Error "Orbit radius must be between 0.2 and 6 AU."
  else if not (within 0. 360. planet.phase) then Error "Starting angle must be between 0° and 360°."
  else
    match Array.find_opt (fun body -> body.id = planet.parent) bodies with
    | None -> Error "Choose an existing body to orbit."
    | Some parent ->
      let id = 1 + Array.fold_left (fun max_id body -> max max_id body.id) (-1) bodies in
      let phase = planet.phase *. Float.pi /. 180. in
      let candidate = orbit parent ~distance:planet.distance ~phase (body id name planet.mass radius) in
      let updated = Array.append bodies [| candidate |] in
      match overlap updated with
      | Some _ -> Error "The new body overlaps an existing body at the start. Change its position or size."
      | None ->
        let recipes =
          match recipe with
          | None -> current.recipes
          | Some recipe -> (id, recipe) :: current.recipes
        in
        Ok (system ~recipes updated)

let remove current ~id =
  if Array.length current.bodies <= 1 || not (Array.exists (fun body -> body.id = id) current.bodies)
  then current
  else
    let bodies =
      current.bodies |> Array.to_list |> List.filter (fun body -> body.id <> id) |> Array.of_list
    in
    system ~recipes:(List.remove_assoc id current.recipes) bodies
