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
let softening_squared = 0.003 *. 0.003
let softened_distance_squared displacement = norm_squared displacement +. softening_squared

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

let for_each_pair bodies f =
  let count = Array.length bodies in
  for i = 0 to count - 2 do
    for j = i + 1 to count - 1 do
      f i j bodies.(i) bodies.(j)
    done
  done

let accelerations bodies =
  let result = Array.make (Array.length bodies) zero in
  for_each_pair bodies (fun i j first second ->
    let displacement = subtract second.position first.position in
    let squared = softened_distance_squared displacement in
    let field = scale (gravity /. (squared *. sqrt squared)) displacement in
    result.(i) <- add result.(i) (scale second.mass field);
    result.(j) <- subtract result.(j) (scale first.mass field));
  result

let energy bodies =
  let kinetic =
    Array.fold_left
      (fun total body -> total +. (0.5 *. body.mass *. norm_squared body.velocity))
      0. bodies
  in
  let potential = ref 0. in
  for_each_pair bodies (fun _ _ first second ->
    let distance = sqrt (softened_distance_squared (subtract second.position first.position)) in
    potential := !potential -. (gravity *. first.mass *. second.mass /. distance));
  kinetic +. !potential

let advance ~dt bodies acceleration =
  let half_dt = 0.5 *. dt in
  let drifted =
    Array.mapi
      (fun i body ->
        let velocity = add body.velocity (scale half_dt acceleration.(i)) in
        { body with velocity; position = add body.position (scale dt velocity) })
      bodies
  in
  let next_acceleration = accelerations drifted in
  let advanced =
    Array.mapi
      (fun i body -> { body with velocity = add body.velocity (scale half_dt next_acceleration.(i)) })
      drifted
  in
  advanced, next_acceleration

let step ~dt bodies = fst (advance ~dt bodies (accelerations bodies))

let trajectory ~years initial =
  let substeps = 8 in
  let frames_per_year = 120 in
  let dt = 1. /. float_of_int (frames_per_year * substeps) in
  let bodies = ref (Array.copy initial) in
  let acceleration = ref (accelerations !bodies) in
  Array.init ((years * frames_per_year) + 1) (fun index ->
    if index > 0 then (
      for _ = 1 to substeps do
        let next, field = advance ~dt !bodies !acceleration in
        bodies := next;
        acceleration := field
      done);
    { time = float_of_int index /. float_of_int frames_per_year
    ; bodies = !bodies
    ; energy = energy !bodies
    })

let overlap bodies =
  let result = ref None in
  for_each_pair bodies (fun _ _ first second ->
    if !result = None && distance first.position second.position < first.radius +. second.radius
    then result := Some (first, second));
  !result
