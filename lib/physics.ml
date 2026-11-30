type vector = { x : float; y : float }

type body =
  { id : int
  ; name : string
  ; mass : float
  ; radius : float
  ; position : vector
  ; velocity : vector
  }

type sample = { time : float; bodies : body array; energy : float }

let zero = { x = 0.; y = 0. }
let add a b = { x = a.x +. b.x; y = a.y +. b.y }
let subtract a b = { x = a.x -. b.x; y = a.y -. b.y }
let scale factor v = { x = factor *. v.x; y = factor *. v.y }
let norm_squared v = (v.x *. v.x) +. (v.y *. v.y)
let norm v = sqrt (norm_squared v)
let distance a b = norm (subtract a b)

let gravity = 4. *. Float.pi *. Float.pi
let softening = 0.000001
let softening_squared = softening *. softening
let softened_distance_squared displacement = norm_squared displacement +. softening_squared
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

let circular_orbit ~around ~mass ~distance ~phase =
  let radial = { x = cos phase; y = sin phase } in
  let tangent = { x = -.radial.y; y = radial.x } in
  let squared = (distance *. distance) +. softening_squared in
  let angular_speed = sqrt (gravity *. (around.mass +. mass) /. (squared *. sqrt squared)) in
  ( add around.position (scale distance radial)
  , add around.velocity (scale (distance *. angular_speed) tangent) )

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

let field first second =
  let displacement = subtract second.position first.position in
  let squared = softened_distance_squared displacement in
  scale (gravity /. (squared *. sqrt squared)) displacement

let accelerations groups bodies =
  let result = Array.make (Array.length bodies) zero in
  for_each_massive_pair groups (fun i j ->
    let first = bodies.(i) and second = bodies.(j) in
    let acceleration = field first second in
    result.(i) <- add result.(i) (scale second.mass acceleration);
    result.(j) <- subtract result.(j) (scale first.mass acceleration));
  for_each_tracer_pair groups (fun i j ->
    let primary = bodies.(j) in
    result.(i) <- add result.(i) (scale primary.mass (field bodies.(i) primary)));
  result

let energy_with_groups groups bodies =
  let kinetic =
    Array.fold_left
      (fun total i ->
        let body = bodies.(i) in
        total +. (0.5 *. body.mass *. norm_squared body.velocity))
      0. groups.massive
  in
  let potential = ref 0. in
  for_each_massive_pair groups (fun i j ->
    let first = bodies.(i) and second = bodies.(j) in
    let distance = sqrt (softened_distance_squared (subtract second.position first.position)) in
    potential := !potential -. (gravity *. first.mass *. second.mass /. distance));
  kinetic +. !potential

let energy bodies = energy_with_groups (groups bodies) bodies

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

let advance groups ~dt bodies acceleration =
  let half_dt = 0.5 *. dt in
  let drifted =
    Array.mapi
      (fun i body ->
        let velocity = add body.velocity (scale half_dt acceleration.(i)) in
        { body with velocity; position = add body.position (scale dt velocity) })
      bodies
  in
  let next_acceleration = accelerations groups drifted in
  let advanced =
    Array.mapi
      (fun i body -> { body with velocity = add body.velocity (scale half_dt next_acceleration.(i)) })
      drifted
  in
  advanced, next_acceleration

let step ~dt bodies =
  let groups = groups bodies in
  fst (advance groups ~dt bodies (accelerations groups bodies))

let trajectory ~duration ~intervals ~max_step initial =
  let groups = groups initial in
  let sample_interval = duration /. float_of_int intervals in
  let substeps = max 1 (int_of_float (ceil (sample_interval /. max_step))) in
  let dt = sample_interval /. float_of_int substeps in
  let bodies = ref (Array.copy initial) in
  let acceleration = ref (accelerations groups !bodies) in
  Array.init (intervals + 1) (fun index ->
    if index > 0 then (
      for _ = 1 to substeps do
        let next, field = advance groups ~dt !bodies !acceleration in
        bodies := next;
        acceleration := field
      done);
    { time = duration *. float_of_int index /. float_of_int intervals
    ; bodies = !bodies
    ; energy = energy_with_groups groups !bodies
    })

let overlap bodies =
  let result = ref None in
  for_each_massive_pair (groups bodies) (fun i j ->
    let first = bodies.(i) and second = bodies.(j) in
    if !result = None && distance first.position second.position < first.radius +. second.radius
    then result := Some (first, second));
  !result
