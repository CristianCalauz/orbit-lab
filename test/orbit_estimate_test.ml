open Orbit
open Physics
open Orbit_estimate

let require condition message = if not condition then failwith message
let close a b = abs_float (a -. b) < 1e-9 *. max 1. (abs_float b)

let world id mass x y vx vy =
  { id; name = "Test"; mass; radius = 0.; position = { x; y }; velocity = { x = vx; y = vy }
  ; spin = 0.; phase = 0.
  }

let primary = world 0 1. 0. 0. 0. 0.
let at_periapsis e sign =
  world 1 0. 1. 0. 0. (sign *. sqrt (Physics.gravity *. (1. +. e)))

let around reference body = Option.get (estimate ~reference body)
let curve_radius point = Float.hypot point.x point.y

let test_closed () =
  let retrograde = around primary (at_periapsis 0. (-1.)) in
  require (retrograde.direction = Some Orbit_shape.Clockwise && close (Option.get retrograde.eccentricity) 0.)
    "circular retrograde direction and eccentricity";
  require (close (Option.get retrograde.period) 1.) "one AU circular period";
  let e = 0.6 in
  let plan = around primary (at_periapsis e 1.) in
  require (close (Option.get plan.eccentricity) e && close (Option.get plan.periapsis) 1.)
    "elliptic eccentricity and periapsis";
  require (close (Option.get plan.apoapsis) 4. && close (Option.get plan.period) (sqrt (2.5 ** 3.)))
    "elliptic apoapsis and period";
  let curve = curve plan in
  require (close curve.(0).x 1. && close curve.(64).x (-4.) && distance curve.(0) curve.(128) < 1e-9)
    "ellipse should close and include both apsides";
  let a = 2.5 in
  let at_apoapsis = world 1 0. (-4.) 0. 0. (-.sqrt (Physics.gravity *. (2. /. 4. -. 1. /. a))) in
  let later = around primary at_apoapsis in
  require (close (Option.get later.eccentricity) e && close (Option.get later.periapsis) 1.
           && close (Option.get later.apoapsis) 4.)
    "estimating from apoapsis should return the same ellipse"

let test_open () =
  List.iter (fun e ->
    let orbit = around primary (at_periapsis e 1.) in
    require (orbit.period = None && orbit.apoapsis = None && close (Option.get orbit.periapsis) 1.)
      "open conics only have a periapsis";
    (match orbit.path with
     | Parabolic when e = 1. -> ()
     | Hyperbolic _ when e > 1. -> require (orbit.specific_energy > 0.) "hyperbolic specific energy"
     | _ -> failwith "incorrect open orbit classification");
    let points = curve orbit in
    require (Array.length points = 129 && close (curve_radius points.(0)) 3.5
             && close points.(64).x 1. && close (curve_radius points.(128)) 3.5)
      "open conics should be sampled around periapsis out to the drawing limit")
    [ 1.; 1.000000001; 2. ];
  let radial = around primary (world 1 0. 1. 0. (-.Float.pi) 0.) in
  require (radial.path = Radial && radial.direction = None && curve radial = [||])
    "a zero-angular-momentum state should have no conic drawing"

let test_reference () =
  let body = at_periapsis 0.6 1. in
  let moved_primary = world 0 1. 2. (-3.) 4. 0.5 in
  let moved_body = world 1 0. 3. (-3.) 4. (body.velocity.y +. 0.5) in
  let a = around primary body and b = around moved_primary moved_body in
  require (close a.specific_energy b.specific_energy && close (Option.get a.eccentricity) (Option.get b.eccentricity))
    "a common position and velocity offset must leave the estimate invariant";
  require (estimate ~reference:primary primary = None
           && estimate ~reference:primary (world 1 0. 0. 0. 0. 0.) = None
           && estimate ~reference:body primary = None)
    "self, coincident, and massless references should be rejected"

let () =
  test_closed ();
  test_open ();
  test_reference ()
