type path = Elliptic of float | Parabolic | Hyperbolic of float | Radial

type t = private
  { path : path
  ; eccentricity : float option
  ; direction : Orbit_shape.direction option
  ; periapsis : float option
  ; apoapsis : float option
  ; period : float option
  ; specific_energy : float
  ; position : Physics.vector
  ; axis : Physics.vector
  ; parameter : float
  }

(** Instantaneous inverse-square two-body orbit in the reference body's frame. *)
val estimate : reference:Physics.body -> Physics.body -> t option

(** Points relative to the reference body. Open paths are drawn only around the encounter. *)
val curve : t -> Physics.vector array
