open Physics

type preset = Solar | Solar_system | Binary | Encounter | Composition_demo | Moon_demo | Tidal_demo | Tidal_lock_demo | Belt_demo | Large_belt | Impact_demo | Fragmentation_demo | Interior_demo | Eccentric_demo | Lagrange_demo | Flyby_demo
type kind = Star | Planet | Moon | Asteroid | Tracer

type system =
  { bodies : body array
  ; recipes : (int * Materials.recipe) list
  ; elemental_references : (int * Materials.elemental_reference) list
  ; magnetism : (int * Magnetism.settings) list
  ; kinds : (int * kind) list
  }

type timeline = { duration : float; intervals : int; max_step : float }

type size = Radius of float | Composition of Materials.recipe

type planet =
  { name : string
  ; kind : kind
  ; mass : float
  ; size : size
  ; parent : int
  ; distance : float
  ; phase : float
  ; spin_hours : float
  }

let presets =
  [ Solar; Solar_system; Binary; Encounter; Composition_demo; Moon_demo; Tidal_demo; Tidal_lock_demo; Belt_demo; Large_belt; Impact_demo
  ; Fragmentation_demo; Interior_demo; Eccentric_demo; Lagrange_demo; Flyby_demo ]

let key = function
  | Solar -> "solar"
  | Solar_system -> "solar-system"
  | Binary -> "binary"
  | Encounter -> "encounter"
  | Composition_demo -> "composition"
  | Moon_demo -> "moon"
  | Tidal_demo -> "tidal"
  | Tidal_lock_demo -> "tidal-lock"
  | Belt_demo -> "belt"
  | Large_belt -> "large-belt"
  | Impact_demo -> "impact"
  | Fragmentation_demo -> "fragmentation"
  | Interior_demo -> "interior"
  | Eccentric_demo -> "eccentric"
  | Lagrange_demo -> "lagrange"
  | Flyby_demo -> "flyby"

let of_key value = List.find_opt (fun preset -> key preset = value) presets

let label = function
  | Solar -> "Sun & Earth"
  | Solar_system -> "Solar System"
  | Binary -> "Binary stars"
  | Encounter -> "Close encounter"
  | Composition_demo -> "Compare compositions"
  | Moon_demo -> "Earth & Moon"
  | Tidal_demo -> "Tidal encounter"
  | Tidal_lock_demo -> "Tidal locking"
  | Belt_demo -> "Asteroid belt"
  | Large_belt -> "Large asteroid belt"
  | Impact_demo -> "Glancing impact"
  | Fragmentation_demo -> "High-speed impact"
  | Interior_demo -> "Layered world"
  | Eccentric_demo -> "Eccentric orbits"
  | Lagrange_demo -> "Lagrange points"
  | Flyby_demo -> "Gravity assist"

let description = function
  | Solar -> "A two-body model of Earth and the Sun."
  | Solar_system -> "The Sun and eight planetary systems interact in one plane. The Earth marker represents the Earth–Moon barycentre."
  | Binary -> "Two stars of comparable mass orbit their shared center of mass."
  | Encounter -> "Two heavy planets start on nearby orbits and pull each other off course."
  | Composition_demo -> "These two planets have the same mass. Select either to inspect how its recipe affects its density and size."
  | Moon_demo -> "Follow Earth as the Moon completes a roughly 27-day orbit. The timeline covers 180 days."
  | Tidal_demo -> "A moon passes close to an Earth-mass planet. Open Orbit estimate and Tidal forces to inspect the changing pull."
  | Tidal_lock_demo -> "A fast-spinning moon starts in a circular orbit. Open Orbit estimate and Tidal locking forecast to see its spin approach the orbital rate."
  | Belt_demo -> "A giant planet perturbs 48 asteroid tracers. Select a dot to follow its trail."
  | Large_belt -> "Explore an extended belt with 32 massive bodies and 500 tracers. Select a body to see its trail."
  | Impact_demo -> "Two worlds collide off center. Choose an impact outcome and use the timeline to inspect the contact."
  | Fragmentation_demo -> "Two worlds approach head-on at high speed. Inspect the remnant and debris after impact."
  | Interior_demo -> "Inspect a planet with an iron core, forsterite mantle, and an illustrative dipole field."
  | Eccentric_demo -> "An elliptical orbit runs clockwise inside a counterclockwise circle. Plot either body’s separation from the Sun."
  | Lagrange_demo -> "Two probes start 0.01 AU from L1 and L4. Run the simulation to see which probe stays near its equilibrium point."
  | Flyby_demo -> "Two massless probes pass opposite sides of a moving giant planet. Compare their speeds relative to the Sun and Giant."

let kind_label = function
  | Star -> "Star"
  | Planet -> "Planet"
  | Moon -> "Moon"
  | Asteroid -> "Asteroid"
  | Tracer -> "Asteroid tracer"

let kind system id = Option.value (List.assoc_opt id system.kinds) ~default:Planet

let body id name mass radius : body =
  { id; name; mass; radius; position = { x = 0.; y = 0. }; velocity = { x = 0.; y = 0. }
  ; spin = 0.; phase = 0.
  }

let orbit ?(shape = Orbit_shape.circular) around ~distance ~phase (body : body) =
  let position, velocity = Orbit_shape.initial_state shape ~around ~mass:body.mass ~distance ~phase in
  { body with position; velocity }

let system ?(recipes = []) ?(elemental_references = []) ?(magnetism = []) ?(kinds = []) bodies =
  { bodies = recenter bodies; recipes; elemental_references; magnetism; kinds }

let planetary_system =
  let sun = Planetary_ephemeris.sun_id in
  system ~kinds:[ sun, Star ] ~elemental_references:[ sun, Solar_photosphere ]
    (Planetary_ephemeris.initial_bodies ())

let solar_system_baseline (system : system) = system.bodies = planetary_system.bodies

let recipe parts =
  match Materials.make_recipe parts with
  | Ok recipe -> recipe
  | Error _ -> invalid_arg "Invalid built-in composition"

let belt ~large =
  let sun = body 0 "Sun" 1. 0.00465 in
  let giant = orbit sun ~distance:1.8 ~phase:0.45 (body 1 "Giant" 0.006 0.0006) in
  let asteroids =
    Array.init (if large then 30 else 0) (fun i ->
      let distance = 2.03 +. (1.07 *. float_of_int i /. 29.) in
      let phase = 0.6 +. (float_of_int i *. 2.399963229728653) in
      orbit sun ~distance ~phase (body (i + 2) (Printf.sprintf "Asteroid %02d" (i + 1)) 1.5e-10 0.0000018))
  in
  let tracer_start = 2 + Array.length asteroids in
  let count, rings = if large then 500, 40 else 48, 8 in
  let tracers =
    Array.init count (fun i ->
      let distance = 1.98 +. (1.12 *. float_of_int (i mod rings) /. float_of_int (rings - 1)) in
      let phase = float_of_int i *. 2.399963229728653 in
      orbit sun ~distance ~phase (body (i + tracer_start) (Printf.sprintf "Belt %02d" (i + 1)) 0. 0.))
  in
  let with_kind kind bodies = Array.to_list (Array.map (fun body -> body.id, kind) bodies) in
  let kinds = (0, Star) :: with_kind Asteroid asteroids @ with_kind Tracer tracers in
  system ~kinds (Array.concat [ [| sun; giant |]; asteroids; tracers ])

let lagrange =
  { bodies = Lagrange.initial_bodies (); recipes = []; elemental_references = []; magnetism = []
  ; kinds = [ Lagrange.primary_id, Star; Lagrange.secondary_id, Planet
            ; Lagrange.l1_probe_id, Tracer; Lagrange.l4_probe_id, Tracer ] }

let lagrange_baseline system = system = lagrange

let flyby =
  system ~kinds:( [ Flyby.sun_id, Star; Flyby.giant_id, Planet ]
                @ List.map (fun side -> Flyby.probe_id side, Tracer) Flyby.sides )
    (Flyby.initial_bodies ())

let flyby_baseline system = system = flyby

let revision = function Solar | Moon_demo -> 2 | _ -> 1

let earth id =
  let mass = Materials.solar_masses_of_kilograms 5.9722e24 in
  let radius = Materials.au_of_kilometers 6371. in
  { (body id "Earth" mass radius) with spin = spin_from_hours 23.9345 }

let at_periapsis primary ~axis_km ~eccentricity ~phase secondary =
  let shape = Result.get_ok (Orbit_shape.make ~eccentricity ~direction:Counterclockwise) in
  let distance = Materials.au_of_kilometers axis_km *. (1. -. eccentricity) in
  orbit ~shape primary ~distance ~phase secondary

let initial = function
  | Lagrange_demo -> { lagrange with bodies = Array.copy lagrange.bodies }
  | Flyby_demo -> { flyby with bodies = Array.copy flyby.bodies }
  | Solar ->
    let sun = { (body 0 "Sun" 1. (Materials.au_of_kilometers 695_700.)) with spin = spin_from_hours 609.12 } in
    let earth = at_periapsis sun ~axis_km:149_598_000. ~eccentricity:0.0167 ~phase:0.4 (earth 1) in
    system ~kinds:[ 0, Star ] ~elemental_references:[ 0, Solar_photosphere; 1, Earth_bulk ] [| sun; earth |]
  | Solar_system -> { planetary_system with bodies = Array.copy planetary_system.bodies }
  | Binary ->
    let primary = body 0 "Aster" 1. 0.00465 in
    system ~kinds:[ 0, Star; 1, Star ]
      [| primary; orbit primary ~distance:1.8 ~phase:0.45 (body 1 "Vela" 0.65 0.0037) |]
  | Encounter ->
    let sun = body 0 "Sun" 1. 0.00465 in
    system ~kinds:[ 0, Star ]
      [| sun
       ; orbit sun ~distance:0.95 ~phase:0.65 (body 1 "Kepler" 0.014 0.0007)
       ; orbit sun ~distance:1.34 ~phase:0.24 (body 2 "Tess" 0.021 0.001)
      |]
  | Composition_demo ->
    let sun = body 0 "Sun" 1. 0.00465 in
    let mass = 0.000003003 in
    let iron_rich = recipe [ Materials.Iron, 9000; Materials.Nickel, 1000 ] in
    let silicon_rich = recipe [ Materials.Iron, 1000; Materials.Silicon, 9000 ] in
    let planet id name phase recipe =
      orbit sun ~distance:1. ~phase (body id name mass (Materials.radius_au ~mass recipe))
    in
    system ~recipes:[ 1, iron_rich; 2, silicon_rich ] ~kinds:[ 0, Star ]
      [| sun
       ; planet 1 "Iron-rich" 0.4 iron_rich
       ; planet 2 "Silicon-rich" (0.4 +. Float.pi) silicon_rich
      |]
  | Moon_demo ->
    let earth = earth 0 in
    let mass = Materials.solar_masses_of_kilograms 7.346e22 in
    let radius = Materials.au_of_kilometers 1737.4 in
    let moon = { (body 1 "Moon" mass radius) with spin = spin_from_hours 655.72 } in
    let moon = at_periapsis earth ~axis_km:384_400. ~eccentricity:0.0549 ~phase:0. moon in
    system ~kinds:[ 1, Moon ] ~elemental_references:[ 0, Earth_bulk; 1, Moon_silicate ] [| earth; moon |]
  | (Tidal_demo | Tidal_lock_demo) as preset ->
    let planet = body 0 "Haven" 0.000003003 0.0000426 in
    let moon = body 1 "Nacre" 0.00000003694 0.00001161 in
    let periapsis = 0.00009 and apoapsis = 0.00024 in
    let moon =
      if preset = Tidal_lock_demo then
        orbit planet ~distance:apoapsis ~phase:0. { moon with spin = spin_from_hours 4. }
      else
        let _, periapsis_velocity =
          periapsis_orbit ~around:planet ~mass:moon.mass ~distance:periapsis ~apoapsis ~phase:0. ~clockwise:false in
        (* Start at the far turning point. At both apsides, distance times
           tangential speed is the same. *)
        { moon with position = { x = apoapsis; y = 0. }
        ; velocity = scale (periapsis /. apoapsis) periapsis_velocity } in
    system ~kinds:[ 1, Moon ] [| planet; moon |]
  | Belt_demo -> belt ~large:false
  | Large_belt -> belt ~large:true
  | (Impact_demo | Fragmentation_demo) as preset ->
    let iron = recipe [ Materials.Iron, 9000; Materials.Nickel, 1000 ] in
    let stone = recipe [ Materials.Silicon, 9000; Materials.Carbon, 1000 ] in
    let world id name mass mix spin x y vx =
      { (body id name mass (Materials.radius_au ~mass mix)) with
        position = { x; y }; velocity = { x = vx; y = 0. }; spin = spin_from_hours spin
      }
    in
    let distance, offset, speed =
      if preset = Fragmentation_demo then 0.0003, 0., 2. else 0.00065, 0.000007, 0.17
    in
    system ~recipes:[ 0, iron; 1, stone ]
      [| world 0 "Ferrum" 5e-7 iron 12. (-.distance) (-.offset) speed
       ; world 1 "Silica" 3.2e-7 stone (-18.) distance offset (-.speed)
      |]
  | Interior_demo ->
    let sun = body 0 "Sun" 1. 0.00465 in
    let mass = 0.000003003 in
    let layers =
      match Materials.make_layers ~core:Iron ~mantle:Forsterite ~core_share:3250 with
      | Ok layers -> layers
      | Error _ -> invalid_arg "Invalid built-in interior"
    in
    let settings : Magnetism.settings =
      { field = Option.get (Magnetism.dipole 25.)
      ; core = Some { conducting_liquid = true; convection = true }
      }
    in
    let planet = { (body 1 "Strata" mass (Materials.radius_au ~mass layers)) with spin = spin_from_hours 24. } in
    system ~recipes:[ 1, layers ] ~magnetism:[ 1, settings ] ~kinds:[ 0, Star ]
      [| sun; orbit sun ~distance:1. ~phase:0.4 planet |]
  | Eccentric_demo ->
    let sun = body 0 "Sun" 1. 0.00465 in
    let shape =
      match Orbit_shape.make ~eccentricity:0.6 ~direction:Clockwise with
      | Ok shape -> shape
      | Error message -> invalid_arg message
    in
    system ~kinds:[ 0, Star ]
      [| sun
       ; orbit ~shape sun ~distance:0.7 ~phase:0.5 (body 1 "Ellipse" 3e-8 0.00004)
       ; orbit sun ~distance:2.9 ~phase:2.2 (body 2 "Circle" 3e-8 0.00004)
      |]

let legacy_initial = function
  | Solar ->
    let sun = body 0 "Sun" 1. 0.00465 in
    let earth = { (body 1 "Earth" 0.000003003 0.0000426) with spin = spin_from_hours 24. } in
    system ~kinds:[ 0, Star ] [| sun; orbit sun ~distance:1. ~phase:0.4 earth |]
  | Moon_demo ->
    let earth = { (body 0 "Earth" 0.000003003 0.0000426) with spin = spin_from_hours 24. } in
    let moon = { (body 1 "Moon" 0.00000003694 0.00001161) with spin = spin_from_hours 655.72 } in
    let distance = 384_400. /. Materials.kilometers 1. in
    system ~kinds:[ 1, Moon ] [| earth; orbit earth ~distance ~phase:0. moon |]
  | preset -> initial preset

let timeline preset system =
  let period = shortest_period system.bodies in
  let normal_duration =
    match preset with
    | Solar_system -> 5.
    | Moon_demo -> 180. /. 365.25
    | Tidal_demo -> 0.5 /. 365.25
    | Tidal_lock_demo -> 2. /. 365.25
    | Impact_demo -> 8. /. 365.25
    | Fragmentation_demo -> 0.5 /. 365.25
    | Lagrange_demo -> 4.
    | Flyby_demo -> 0.117
    | _ -> 8.
  in
  let step_limit =
    match preset with
    | Impact_demo | Fragmentation_demo | Tidal_demo | Tidal_lock_demo -> 1. /. (365.25 *. 24. *. 60.)
    | Solar_system | Lagrange_demo -> 1. /. 8192.
    | Flyby_demo -> 1. /. 32768.
    | _ -> 1. /. 960.
  in
  { duration = min normal_duration (32. *. period)
  ; intervals = 960
  ; max_step = min step_limit (period /. 160.)
  }

let massive_count system =
  Array.fold_left (fun total body -> if is_tracer body then total else total + 1) 0 system.bodies

let massive_limit = 32
let tracer_limit = 500
let can_add system kind =
  let massive = massive_count system in
  if kind = Tracer then Array.length system.bodies - massive < tracer_limit
  else massive < massive_limit

let can_remove system ~id =
  match Array.find_opt (fun body -> body.id = id) system.bodies with
  | None -> false
  | Some body -> is_tracer body || massive_count system > 1

let within low high value = Float.is_finite value && value >= low && value <= high
let valid_name name = String.trim name <> "" && String.length name <= 40
let valid_mass = within 1e-15 5.
let valid_radius = within 1e-10 0.05
let valid_spin_hours hours = hours = 0. || within 0.01 1e8 (abs_float hours)
let mass_error = "Mass must be between 1e-15 and 5 M☉."
let radius_error = "Body radius must be between 1e-10 and 0.05 AU."
let spin_hours_error = "Enter 0 for no spin, or a period between 0.01 and 100,000,000 hours."

let radius_of_size ~mass = function
  | Radius radius -> radius
  | Composition recipe -> Materials.radius_au ~mass recipe

let orbit_primary current ~parent ~radius ~distance ~phase =
  if not (within 0.0001 6. distance) then Error "Starting distance must be between 0.0001 and 6 AU."
  else if not (within 0. 360. phase) then Error "Starting angle must be between 0° and 360°."
  else
    match Array.find_opt (fun body -> body.id = parent) current.bodies with
    | None -> Error "Choose an existing body to orbit."
    | Some primary when is_tracer primary -> Error "Choose a massive body to orbit."
    | Some primary when distance <= primary.radius +. radius ->
      Error "Increase the starting distance so the new body starts clear of its primary."
    | Some primary -> Ok primary

let magnetism_for_recipe recipe (settings : Magnetism.settings) =
  if Option.is_some (Option.bind recipe Materials.layers) then settings
  else { settings with core = None }

let add ?(shape = Orbit_shape.circular) ?(magnetism = Magnetism.none) current (planet : planet) =
  let bodies = current.bodies in
  let name = String.trim planet.name in
  let tracer = planet.kind = Tracer in
  let mass = if tracer then 0. else planet.mass in
  let size = if tracer then Radius 0. else planet.size in
  let radius = radius_of_size ~mass size in
  let recipe = match size with Radius _ -> None | Composition recipe -> Some recipe in
  if not (can_add current planet.kind) then
    Error (Printf.sprintf "The system can hold up to %d %s."
      (if tracer then tracer_limit else massive_limit) (if tracer then "tracers" else "massive bodies"))
  else if not (valid_name name) then Error "Enter a name between 1 and 40 bytes."
  else if not tracer && not (valid_mass mass) then Error mass_error
  else if not tracer && not (valid_radius radius) then Error radius_error
  else if not tracer && not (valid_spin_hours planet.spin_hours) then Error spin_hours_error
  else
    match orbit_primary current ~parent:planet.parent ~radius ~distance:planet.distance ~phase:planet.phase with
    | Error message -> Error message
    | Ok parent ->
      let id = 1 + Array.fold_left (fun max_id body -> max max_id body.id) (-1) bodies in
      let phase = planet.phase *. Float.pi /. 180. in
      let spin = if tracer then 0. else spin_from_hours planet.spin_hours in
      let candidate = orbit ~shape parent ~distance:planet.distance ~phase { (body id name mass radius) with spin } in
      let updated = Array.append bodies [| candidate |] in
      match overlap updated with
      | Some _ -> Error "The new body overlaps an existing body at the start. Change its position or size."
      | None ->
        let recipes =
          match recipe with
          | None -> current.recipes
          | Some recipe -> (id, recipe) :: current.recipes
        in
        let settings =
          if tracer then Magnetism.none
          else magnetism_for_recipe recipe magnetism
        in
        let magnetism =
          if settings = Magnetism.none then current.magnetism else (id, settings) :: current.magnetism
        in
        Ok (system ~recipes ~elemental_references:current.elemental_references
          ~magnetism ~kinds:((id, planet.kind) :: current.kinds) updated)

let set_body_properties current ~id ~mass ~spin ~phase ~magnetism size =
  match Array.find_opt (fun body -> body.id = id) current.bodies with
  | Some body when not (is_tracer body) && not (valid_mass mass) ->
    Error mass_error
  | Some body when not (is_tracer body) && (not (Float.is_finite spin) || abs_float spin > spin_from_hours 0.01) ->
    Error spin_hours_error
  | Some body when not (is_tracer body) && (not (Float.is_finite phase) || abs_float phase > 2. *. Float.pi) ->
    Error "Starting orientation is out of range."
  | Some body when not (is_tracer body) ->
    let radius = radius_of_size ~mass size in
    if not (valid_radius radius) then
      Error radius_error
    else (
      let neighbor = Array.find_opt (fun other ->
        other.id <> id && not (is_tracer other)
        && distance body.position other.position < radius +. other.radius) current.bodies in
      match neighbor with
      | Some other -> Error ("The new radius would overlap " ^ other.name ^ " at the starting frame.")
      | None ->
        let bodies = Array.map (fun other -> if other.id = id then { body with mass; radius; spin; phase } else other) current.bodies in
        let recipe = match size with Radius _ -> None | Composition recipe -> Some recipe in
        let recipes =
          match recipe with
          | None -> List.remove_assoc id current.recipes
          | Some recipe ->
            if List.mem_assoc id current.recipes then
              List.map (fun (key, saved) -> key, if key = id then recipe else saved) current.recipes
            else (id, recipe) :: current.recipes
        in
        let settings = magnetism_for_recipe recipe magnetism in
        let magnetism =
          if settings = Magnetism.none then List.remove_assoc id current.magnetism
          else if List.mem_assoc id current.magnetism then
            List.map (fun (key, saved) -> key, if key = id then settings else saved) current.magnetism
          else (id, settings) :: current.magnetism
        in
        let elemental_references =
          if Option.is_none recipe then current.elemental_references
          else List.remove_assoc id current.elemental_references in
        Ok { current with bodies; recipes; elemental_references; magnetism })
  | _ -> Error "Only a massive body in the starting system can be edited."

let remove current ~id =
  if not (can_remove current ~id) then current
  else
    let bodies =
      current.bodies |> Array.to_list |> List.filter (fun body -> body.id <> id) |> Array.of_list
    in
    system ~recipes:(List.remove_assoc id current.recipes)
      ~elemental_references:(List.remove_assoc id current.elemental_references)
      ~magnetism:(List.remove_assoc id current.magnetism) ~kinds:(List.remove_assoc id current.kinds) bodies
