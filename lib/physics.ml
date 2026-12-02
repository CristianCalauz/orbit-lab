type vector = { x : float; y : float }

type body =
  { id : int
  ; name : string
  ; mass : float
  ; radius : float
  ; position : vector
  ; velocity : vector
  ; spin : float
  ; phase : float
  }

type sample = { time : float; bodies : body array; energy : float }
type collision_rule = Merge | Elastic | Fragmentation
type impact_outcome =
  | Merger of body
  | Elastic_rebound of { normal_speed : float }
  | Breakup of { remnant : body; debris : body }
type impact =
  { time : float
  ; first_slot : int
  ; second_slot : int
  ; outcome : impact_outcome
  ; kinetic_loss : float
  ; energy_change : float
  }

type maneuver = { frame : int; body_id : int; delta : vector }
type maneuver_outcome = Applied of float | Body_missing | Velocity_out_of_range
type maneuver_event = { frame : int; outcome : maneuver_outcome }

let velocity_component_limit = 1e6
let valid_velocity v = abs_float v.x <= velocity_component_limit && abs_float v.y <= velocity_component_limit

let valid_maneuver ~intervals (maneuver : maneuver) =
  maneuver.frame > 0 && maneuver.frame <= intervals && maneuver.body_id >= 0
  && Float.is_finite maneuver.delta.x && Float.is_finite maneuver.delta.y
  && (maneuver.delta.x <> 0. || maneuver.delta.y <> 0.)

let valid_maneuvers ~intervals maneuvers =
  let rec ordered previous = function
    | [] -> true
    | (plan : maneuver) :: remaining ->
      plan.frame > previous && valid_maneuver ~intervals plan && ordered plan.frame remaining
  in
  ordered 0 maneuvers

let zero = { x = 0.; y = 0. }
let add a b = { x = a.x +. b.x; y = a.y +. b.y }
let subtract a b = { x = a.x -. b.x; y = a.y -. b.y }
let scale factor v = { x = factor *. v.x; y = factor *. v.y }
let norm_squared v = (v.x *. v.x) +. (v.y *. v.y)
let norm v = sqrt (norm_squared v)
let distance a b = norm (subtract a b)
let cross a b = (a.x *. b.y) -. (a.y *. b.x)
let inertia ~mass ~radius = 0.4 *. mass *. radius *. radius
let spin_from_hours hours = if hours = 0. then 0. else 2. *. Float.pi *. 8766. /. hours
let spin_hours spin = if spin = 0. then 0. else 2. *. Float.pi *. 8766. /. abs_float spin

let orientation_at ~time body = body.phase +. body.spin *. time

let wrap_degrees angle =
  let angle = mod_float angle 360. in
  let angle = if angle < 0. then angle +. 360. else angle in
  if angle = 0. || angle = 360. then 0. else angle

let phase_from_degrees angle = wrap_degrees angle *. Float.pi /. 180.
let orientation_degrees angle = wrap_degrees (mod_float angle (2. *. Float.pi) *. 180. /. Float.pi)
let spin_momentum body = inertia ~mass:body.mass ~radius:body.radius *. body.spin

let angular_momentum bodies =
  Array.fold_left
    (fun sum body -> sum +. (body.mass *. cross body.position body.velocity) +. spin_momentum body)
    0. bodies

let gravity = 4. *. Float.pi *. Float.pi
let softening = 0.000001
let softening_squared = softening *. softening
let softened_distance_squared displacement = norm_squared displacement +. softening_squared
let acceleration_toward ~mass displacement =
  let squared = softened_distance_squared displacement in
  let factor = gravity /. (squared *. sqrt squared) in
  { x = mass *. (displacement.x *. factor); y = mass *. (displacement.y *. factor) }

let is_tracer body = body.mass = 0.

let weighted_sum project =
  Array.fold_left (fun total body -> add total (scale body.mass (project body))) zero

let momentum = weighted_sum (fun body -> body.velocity)
let total_mass = Array.fold_left (fun mass body -> mass +. body.mass) 0.

let center_of_mass bodies =
  let mass = total_mass bodies in
  if mass = 0. then zero
  else scale (1. /. mass) (weighted_sum (fun body -> body.position) bodies)

let recenter bodies =
  let mass = total_mass bodies in
  if mass = 0. then Array.copy bodies
  else
    let origin = center_of_mass bodies in
    let drift = scale (1. /. mass) (momentum bodies) in
    Array.map
      (fun body ->
        { body with
          position = subtract body.position origin
        ; velocity = subtract body.velocity drift
        })
      bodies

let tangential_orbit ~around ~distance ~phase ~speed =
  let radial = { x = cos phase; y = sin phase } in
  let tangent = { x = -.radial.y; y = radial.x } in
  (add around.position (scale distance radial), add around.velocity (scale speed tangent))

let circular_speed ~around ~mass ~distance =
  let squared = (distance *. distance) +. softening_squared in
  let angular_speed = sqrt (gravity *. (around.mass +. mass) /. (squared *. sqrt squared)) in
  distance *. angular_speed

let circular_orbit ~around ~mass ~distance ~phase =
  tangential_orbit ~around ~distance ~phase ~speed:(circular_speed ~around ~mass ~distance)

let periapsis_orbit ~around ~mass ~distance ~apoapsis ~phase ~clockwise =
  let speed =
    if apoapsis = distance then circular_speed ~around ~mass ~distance
    else
      (* Equal energy at both apsides in the softened potential, after cancelling
         the difference of their squared radii. *)
      let near = sqrt ((distance *. distance) +. softening_squared) in
      let far = sqrt ((apoapsis *. apoapsis) +. softening_squared) in
      sqrt (2. *. gravity *. (around.mass +. mass) *. apoapsis *. apoapsis /. (near *. far *. (near +. far)))
  in
  tangential_orbit ~around ~distance ~phase ~speed:(if clockwise then -.speed else speed)

type groups = { massive : int array; tracers : int array }

let groups bodies =
  let massive = ref [] and tracers = ref [] in
  Array.iteri
    (fun i body ->
      if is_tracer body then tracers := i :: !tracers else massive := i :: !massive)
    bodies;
  { massive = Array.of_list (List.rev !massive); tracers = Array.of_list (List.rev !tracers) }

let for_each_massive_pair { massive; _ } f =
  let count = Array.length massive in
  for i = 0 to count - 2 do
    for j = i + 1 to count - 1 do
      f massive.(i) massive.(j)
    done
  done

let for_each_tracer_pair groups f =
  Array.iter (fun tracer -> Array.iter (fun massive -> f tracer massive) groups.massive) groups.tracers

type state =
  { bodies : body array
  ; mutable groups : groups
  ; active : bool array
  ; fragmented : bool array
  ; masses : float array
  ; x : float array
  ; y : float array
  ; vx : float array
  ; vy : float array
  ; ax : float array
  ; ay : float array
  ; mutable next_id : int
  }

let state bodies =
  let count = Array.length bodies in
  { bodies = Array.copy bodies
  ; groups = groups bodies
  ; active = Array.make count true
  ; fragmented = Array.make count false
  ; masses = Array.map (fun body -> body.mass) bodies
  ; x = Array.map (fun body -> body.position.x) bodies
  ; y = Array.map (fun body -> body.position.y) bodies
  ; vx = Array.map (fun body -> body.velocity.x) bodies
  ; vy = Array.map (fun body -> body.velocity.y) bodies
  ; ax = Array.make count 0.
  ; ay = Array.make count 0.
  ; next_id = 1 + Array.fold_left (fun high body -> max high body.id) (-1) bodies
  }

let accelerations s =
  let { massive; tracers } = s.groups in
  let x = s.x and y = s.y and ax = s.ax and ay = s.ay and masses = s.masses in
  for p = 0 to Array.length massive - 1 do
    let i = massive.(p) in
    ax.(i) <- 0.;
    ay.(i) <- 0.
  done;
  for p = 0 to Array.length massive - 2 do
    let i = massive.(p) in
    let xi = x.(i) and yi = y.(i) and mi = masses.(i) in
    for q = p + 1 to Array.length massive - 1 do
      let j = massive.(q) in
      let dx = x.(j) -. xi and dy = y.(j) -. yi in
      let squared = (dx *. dx) +. (dy *. dy) +. softening_squared in
      let factor = gravity /. (squared *. sqrt squared) in
      let fx = dx *. factor and fy = dy *. factor in
      let mj = masses.(j) in
      ax.(i) <- ax.(i) +. (mj *. fx);
      ay.(i) <- ay.(i) +. (mj *. fy);
      ax.(j) <- ax.(j) -. (mi *. fx);
      ay.(j) <- ay.(j) -. (mi *. fy)
    done
  done;
  for p = 0 to Array.length tracers - 1 do
    let i = tracers.(p) in
    let xi = x.(i) and yi = y.(i) in
    let sx = ref 0. and sy = ref 0. in
    for q = 0 to Array.length massive - 1 do
      let j = massive.(q) in
      let dx = x.(j) -. xi and dy = y.(j) -. yi in
      let squared = (dx *. dx) +. (dy *. dy) +. softening_squared in
      let factor = gravity /. (squared *. sqrt squared) in
      sx := !sx +. (masses.(j) *. (dx *. factor));
      sy := !sy +. (masses.(j) *. (dy *. factor))
    done;
    ax.(i) <- !sx;
    ay.(i) <- !sy
  done

let state_energy s =
  let total = ref 0. in
  Array.iter
    (fun i ->
      let vx = s.vx.(i) and vy = s.vy.(i) in
      let body = s.bodies.(i) in
      total := !total +. (0.5 *. s.masses.(i) *. ((vx *. vx) +. (vy *. vy)))
               +. (0.5 *. spin_momentum body *. body.spin))
    s.groups.massive;
  for_each_massive_pair s.groups (fun i j ->
    let dx = s.x.(j) -. s.x.(i) and dy = s.y.(j) -. s.y.(i) in
    let distance = sqrt ((dx *. dx) +. (dy *. dy) +. softening_squared) in
    total := !total -. (gravity *. s.masses.(i) *. s.masses.(j) /. distance));
  !total

let energy bodies = state_energy (state bodies)

let shortest_period bodies =
  let groups = groups bodies in
  let shortest = ref infinity in
  let estimate i j =
    let first = bodies.(i) and second = bodies.(j) in
    let squared = softened_distance_squared (subtract first.position second.position) in
    let period = 2. *. Float.pi *. sqrt (squared *. sqrt squared /. (gravity *. (first.mass +. second.mass))) in
    shortest := min !shortest period
  in
  for_each_massive_pair groups estimate;
  for_each_tracer_pair groups estimate;
  !shortest

let kick s dt =
  for i = 0 to Array.length s.x - 1 do
    if s.active.(i) then (
      s.vx.(i) <- s.vx.(i) +. (dt *. s.ax.(i));
      s.vy.(i) <- s.vy.(i) +. (dt *. s.ay.(i)))
  done

let drift s dt =
  for i = 0 to Array.length s.x - 1 do
    if s.active.(i) then (
      s.x.(i) <- s.x.(i) +. (dt *. s.vx.(i));
      s.y.(i) <- s.y.(i) +. (dt *. s.vy.(i)))
  done

(* During a leapfrog drift, relative positions move along a line. Solve for
   the first contact along that segment, including a pass through the sphere. *)
let first_contact ~collision s dt =
  let earliest = ref infinity in
  let pair = ref None in
  for_each_massive_pair s.groups (fun i j ->
    let dx = s.x.(j) -. s.x.(i) and dy = s.y.(j) -. s.y.(i) in
    let vx = s.vx.(j) -. s.vx.(i) and vy = s.vy.(j) -. s.vy.(i) in
    let radius = s.bodies.(i).radius +. s.bodies.(j).radius in
    let c = (dx *. dx) +. (dy *. dy) -. (radius *. radius) in
    let approach = (dx *. vx) +. (dy *. vy) in
    let time =
      if c <= 0. then (if collision = Merge || approach < 0. then 0. else infinity)
      else if approach >= 0. then infinity
      else
        let discriminant = (approach *. approach) -. (((vx *. vx) +. (vy *. vy)) *. c) in
        if discriminant < 0. || (collision = Elastic && discriminant = 0.) then infinity
        else c /. (sqrt discriminant -. approach)
    in
    if time <= dt && time < !earliest then (
      earliest := time;
      pair := Some (i, j)));
  Option.map (fun (i, j) -> !earliest, i, j) !pair

let body_at s i =
  { s.bodies.(i) with
    position = { x = s.x.(i); y = s.y.(i) }
  ; velocity = { x = s.vx.(i); y = s.vy.(i) }
  }

let occupy s i body =
  s.bodies.(i) <- body;
  s.masses.(i) <- body.mass;
  s.x.(i) <- body.position.x;
  s.y.(i) <- body.position.y;
  s.vx.(i) <- body.velocity.x;
  s.vy.(i) <- body.velocity.y

let merge s ~time i j =
  let before = state_energy s in
  let a = body_at s i and b = body_at s j in
  let mass = a.mass +. b.mass in
  let reduced = a.mass *. b.mass /. mass in
  let delta_p = subtract b.position a.position in
  let delta_v = subtract b.velocity a.velocity in
  let angular = spin_momentum a +. spin_momentum b +. (reduced *. cross delta_p delta_v) in
  let kinetic = 0.5 *. ((reduced *. norm_squared delta_v) +. (spin_momentum a *. a.spin) +. (spin_momentum b *. b.spin)) in
  let size = Float.cbrt ((a.radius ** 3.) +. (b.radius ** 3.)) in
  (* A compact remnant can require extra rotational energy in a grazing impact.
     Expand the sphere if needed to store its angular momentum without that gain. *)
  let minimum_radius = if kinetic = 0. then 0. else abs_float angular /. sqrt (0.8 *. mass *. kinetic) in
  let radius = max size minimum_radius in
  let moment = inertia ~mass ~radius in
  let spin = if moment = 0. then 0. else angular /. moment in
  let combine a_value b_value = add (scale (a.mass /. mass) a_value) (scale (b.mass /. mass) b_value) in
  let remnant =
    { id = s.next_id; name = ""; mass; radius
    ; position = combine a.position b.position
    ; velocity = combine a.velocity b.velocity
    ; spin; phase = atan2 delta_p.y delta_p.x -. (spin *. time)
    }
  in
  s.next_id <- s.next_id + 1;
  occupy s i remnant;
  s.fragmented.(i) <- s.fragmented.(i) || s.fragmented.(j);
  s.active.(j) <- false;
  let massive = Array.to_list s.groups.massive |> List.filter (fun slot -> slot <> j) |> Array.of_list in
  s.groups <- { s.groups with massive };
  { time; first_slot = i; second_slot = j; outcome = Merger remnant
  ; kinetic_loss = max 0. (kinetic -. (0.5 *. moment *. spin *. spin))
  ; energy_change = state_energy s -. before
  }

let breakup s ~time i j =
  let a = body_at s i and b = body_at s j in
  let delta_p = subtract b.position a.position in
  let separation = norm delta_p in
  if s.fragmented.(i) || s.fragmented.(j) || separation = 0. then None
  else
    let normal = scale (1. /. separation) delta_p in
    let delta_v = subtract b.velocity a.velocity in
    let closing = -.((normal.x *. delta_v.x) +. (normal.y *. delta_v.y)) in
    let total = a.mass +. b.mass in
    let reduced = a.mass *. b.mass /. total in
    let contact_distance = a.radius +. b.radius in
    let escape_speed_squared = 2. *. gravity *. total /. Float.hypot contact_distance softening in
    let closing_squared = closing *. closing in
    if closing <= 0. || closing_squared <= escape_speed_squared then None
    else
      let share = 0.5 *. (1. -. (escape_speed_squared /. closing_squared)) in
      (* A single resolved debris body represents the ejected mass. *)
      if share < 0.01 then None
      else
        let debris_mass = total *. share in
        let mass = total -. debris_mass in
        let volume = (a.radius ** 3.) +. (b.radius ** 3.) in
        let radius = Float.cbrt (volume *. (1. -. share)) in
        let debris_radius = Float.cbrt (volume *. share) in
        let angular = spin_momentum a +. spin_momentum b +. (reduced *. cross delta_p delta_v) in
        let moment = inertia ~mass ~radius +. inertia ~mass:debris_mass ~radius:debris_radius in
        let spin = angular /. moment in
        let incoming = 0.5 *. ((reduced *. norm_squared delta_v)
          +. (spin_momentum a *. a.spin) +. (spin_momentum b *. b.spin)) in
        let eject_energy = 0.25 *. reduced *. (closing_squared -. escape_speed_squared) in
        let outgoing = eject_energy +. (0.5 *. moment *. spin *. spin) in
        if not (Float.is_finite outgoing) || outgoing > incoming then None
        else
          let combine first second =
            add (scale (a.mass /. total) first) (scale (b.mass /. total) second)
          in
          let center = combine a.position b.position and velocity = combine a.velocity b.velocity in
          let gap = max separation ((radius +. debris_radius) *. (1. +. 1e-9)) in
          let speed = sqrt (2. *. eject_energy /. (mass *. share)) in
          let product id mass radius side =
            { id; name = ""; mass; radius; spin
            ; position = add center (scale (side *. gap) normal)
            ; velocity = add velocity (scale (side *. speed) normal)
            ; phase = atan2 normal.y normal.x -. (spin *. time)
            }
          in
          let remnant = product s.next_id mass radius (-.share) in
          let debris = product (s.next_id + 1) debris_mass debris_radius (1. -. share) in
          let overlaps_other product =
            Array.exists (fun slot ->
              slot <> i && slot <> j
              && distance product.position { x = s.x.(slot); y = s.y.(slot) }
                 < product.radius +. s.bodies.(slot).radius) s.groups.massive
          in
          if not (valid_velocity remnant.velocity && valid_velocity debris.velocity)
             || overlaps_other remnant || overlaps_other debris then None
          else
            let before = state_energy s in
            s.next_id <- s.next_id + 2;
            s.fragmented.(i) <- true;
            s.fragmented.(j) <- true;
            occupy s i remnant;
            occupy s j debris;
            Some { time; first_slot = i; second_slot = j; outcome = Breakup { remnant; debris }
                 ; kinetic_loss = incoming -. outgoing; energy_change = state_energy s -. before }

let fragment_or_merge s ~time i j =
  match breakup s ~time i j with
  | Some impact -> impact
  | None -> merge s ~time i j

let rec advance_inelastic resolve s ~time ~on_impact dt =
  let half = 0.5 *. dt in
  kick s half;
  match (if dt >= 0. then first_contact ~collision:Merge s dt else None) with
  | None ->
    drift s dt;
    accelerations s;
    kick s half
  | Some (elapsed, i, j) ->
    drift s elapsed;
    (* Contact was found along the predicted drift. Rephase the velocity
       kicks to the shorter interval before measuring impact energy. *)
    let contact_half = 0.5 *. elapsed in
    kick s (contact_half -. half);
    accelerations s;
    kick s contact_half;
    let time = time +. elapsed in
    on_impact (resolve s ~time i j);
    accelerations s;
    advance_inelastic resolve s ~time ~on_impact (dt -. elapsed)

let rebound s ~time i j =
  let dx = s.x.(j) -. s.x.(i) and dy = s.y.(j) -. s.y.(i) in
  let vx = s.vx.(j) -. s.vx.(i) and vy = s.vy.(j) -. s.vy.(i) in
  let separation = Float.hypot dx dy in
  let closing = -.((dx *. vx) +. (dy *. vy)) /. separation in
  if closing > 0. then (
    let nx = dx /. separation and ny = dy /. separation in
    let total = s.masses.(i) +. s.masses.(j) in
    let first = 2. *. closing *. (s.masses.(j) /. total) in
    let second = 2. *. closing *. (s.masses.(i) /. total) in
    s.vx.(i) <- s.vx.(i) -. (first *. nx);
    s.vy.(i) <- s.vy.(i) -. (first *. ny);
    s.vx.(j) <- s.vx.(j) +. (second *. nx);
    s.vy.(j) <- s.vy.(j) +. (second *. ny);
    Some { time; first_slot = i; second_slot = j; outcome = Elastic_rebound { normal_speed = closing }
         ; kinetic_loss = 0.; energy_change = 0. })
  else None

let drift_elastic s ~time ~on_impact dt contact =
  let count = Array.length s.groups.massive in
  let rec bounce time remaining simultaneous = function
    | None -> drift s remaining
    | Some (elapsed, i, j) ->
      drift s elapsed;
      let time = time +. elapsed in
      Option.iter on_impact (rebound s ~time i j);
      let rest = remaining -. elapsed in
      let simultaneous = if rest < remaining then 0 else simultaneous + 1 in
      if simultaneous > count * count then failwith "Elastic contacts did not separate";
      bounce time rest simultaneous (first_contact ~collision:Elastic s rest)
  in
  bounce time dt 0 contact

let advance_elastic s ~time ~on_impact dt =
  let rec integrate time dt refinements =
    let half = 0.5 *. dt in
    kick s half;
    let contact = if dt >= 0. then first_contact ~collision:Elastic s dt else None in
    match contact with
    | Some _ when refinements > 0 && half > 0. ->
      (* A rebound can reverse a large velocity within the step. Local subdivision
         puts the gravity kicks closer to the contact on either side. *)
      kick s (-.half);
      integrate time half (refinements - 1);
      integrate (time +. half) half (refinements - 1)
    | _ ->
      drift_elastic s ~time ~on_impact dt contact;
      accelerations s;
      kick s half
  in
  integrate time dt 7

let advance collision =
  match collision with
  | Merge -> advance_inelastic merge
  | Elastic -> advance_elastic
  | Fragmentation -> advance_inelastic fragment_or_merge

let bodies_at s =
  let active = ref [] in
  for i = Array.length s.bodies - 1 downto 0 do
    if s.active.(i) then active := body_at s i :: !active
  done;
  Array.of_list !active

let step ?(collision = Merge) ~dt bodies =
  let s = state bodies in
  accelerations s;
  advance collision s ~time:0. ~on_impact:ignore dt;
  bodies_at s

let apply_maneuver s (maneuver : maneuver) =
  let rec find i =
    if i = Array.length s.bodies then Body_missing
    else if s.active.(i) && s.bodies.(i).id = maneuver.body_id then
      let previous = { x = s.vx.(i); y = s.vy.(i) } in
      let velocity = add previous maneuver.delta in
      if not (valid_velocity velocity) || velocity = previous then Velocity_out_of_range
      else
        let change = subtract velocity previous and sum = add velocity previous in
        let energy = 0.5 *. s.masses.(i) *. ((change.x *. sum.x) +. (change.y *. sum.y)) in
        if not (Float.is_finite energy) then Velocity_out_of_range
        else (
          s.vx.(i) <- velocity.x;
          s.vy.(i) <- velocity.y;
          Applied energy)
    else find (i + 1)
  in
  find 0

type run =
  { state : state
  ; collision : collision_rule
  ; dt : float
  ; substeps : int
  ; mutable remaining_maneuvers : maneuver list
  ; mutable frame : int
  ; mutable time : float
  ; mutable impacts : impact list
  ; mutable maneuver_events : maneuver_event list
  }

let prepare ?(collision = Merge) ?(maneuvers = []) ~duration ~intervals ~max_step initial =
  if not (valid_maneuvers ~intervals maneuvers) then invalid_arg "Invalid scheduled maneuvers";
  let state = state initial in
  let sample_interval = duration /. float_of_int intervals in
  let substeps = max 1 (int_of_float (ceil (sample_interval /. max_step))) in
  accelerations state;
  { state; collision; dt = sample_interval /. float_of_int substeps; substeps
  ; remaining_maneuvers = maneuvers; frame = 0; time = 0.; impacts = []; maneuver_events = [] }

let next_frame run =
  for _ = 1 to run.substeps do
    advance run.collision run.state ~time:run.time ~on_impact:(fun impact -> run.impacts <- impact :: run.impacts) run.dt;
    run.time <- run.time +. run.dt
  done;
  run.frame <- run.frame + 1;
  match run.remaining_maneuvers with
  | maneuver :: remaining when maneuver.frame = run.frame ->
    run.remaining_maneuvers <- remaining;
    run.maneuver_events <- { frame = run.frame; outcome = apply_maneuver run.state maneuver } :: run.maneuver_events
  | _ -> ()

let take_impacts run =
  let impacts = List.rev run.impacts in
  run.impacts <- [];
  impacts

let take_maneuvers run =
  let events = List.rev run.maneuver_events in
  run.maneuver_events <- [];
  events

let write_frame run write =
  let s = run.state in
  write 0 (state_energy s);
  for i = 0 to Array.length s.x - 1 do
    let offset = 1 + (i * 4) in
    write offset s.x.(i);
    write (offset + 1) s.y.(i);
    write (offset + 2) s.vx.(i);
    write (offset + 3) s.vy.(i)
  done

let trajectory ?(collision = Merge) ?maneuvers ?last_frame ~duration ~intervals ~max_step initial =
  let last_frame = Option.value last_frame ~default:intervals in
  if last_frame < 0 || last_frame > intervals then invalid_arg "Trajectory endpoint outside the time grid";
  let run = prepare ~collision ?maneuvers ~duration ~intervals ~max_step initial in
  Array.init (last_frame + 1) (fun index ->
    if index > 0 then next_frame run;
    { time = duration *. float_of_int index /. float_of_int intervals
    ; bodies = bodies_at run.state
    ; energy = state_energy run.state
    })

let overlap bodies =
  let result = ref None in
  for_each_massive_pair (groups bodies) (fun i j ->
    let first = bodies.(i) and second = bodies.(j) in
    if !result = None && distance first.position second.position < first.radius +. second.radius
    then result := Some (first, second));
  !result
