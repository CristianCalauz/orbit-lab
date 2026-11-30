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

type state =
  { bodies : body array
  ; groups : groups
  ; masses : float array
  ; x : float array
  ; y : float array
  ; vx : float array
  ; vy : float array
  ; ax : float array
  ; ay : float array
  }

let state bodies =
  let count = Array.length bodies in
  { bodies
  ; groups = groups bodies
  ; masses = Array.map (fun body -> body.mass) bodies
  ; x = Array.map (fun body -> body.position.x) bodies
  ; y = Array.map (fun body -> body.position.y) bodies
  ; vx = Array.map (fun body -> body.velocity.x) bodies
  ; vy = Array.map (fun body -> body.velocity.y) bodies
  ; ax = Array.make count 0.
  ; ay = Array.make count 0.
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
      total := !total +. (0.5 *. s.masses.(i) *. ((vx *. vx) +. (vy *. vy))))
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

let advance s dt =
  let half = 0.5 *. dt in
  for i = 0 to Array.length s.x - 1 do
    s.vx.(i) <- s.vx.(i) +. (half *. s.ax.(i));
    s.vy.(i) <- s.vy.(i) +. (half *. s.ay.(i));
    s.x.(i) <- s.x.(i) +. (dt *. s.vx.(i));
    s.y.(i) <- s.y.(i) +. (dt *. s.vy.(i))
  done;
  accelerations s;
  for i = 0 to Array.length s.x - 1 do
    s.vx.(i) <- s.vx.(i) +. (half *. s.ax.(i));
    s.vy.(i) <- s.vy.(i) +. (half *. s.ay.(i))
  done

let bodies_at s =
  Array.mapi
    (fun i body ->
      { body with position = { x = s.x.(i); y = s.y.(i) }; velocity = { x = s.vx.(i); y = s.vy.(i) } })
    s.bodies

let step ~dt bodies =
  let s = state bodies in
  accelerations s;
  advance s dt;
  bodies_at s

type run = { state : state; dt : float; substeps : int }

let prepare ~duration ~intervals ~max_step initial =
  let state = state initial in
  let sample_interval = duration /. float_of_int intervals in
  let substeps = max 1 (int_of_float (ceil (sample_interval /. max_step))) in
  accelerations state;
  { state; dt = sample_interval /. float_of_int substeps; substeps }

let next_frame run =
  for _ = 1 to run.substeps do advance run.state run.dt done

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

let trajectory ~duration ~intervals ~max_step initial =
  let run = prepare ~duration ~intervals ~max_step initial in
  Array.init (intervals + 1) (fun index ->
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
