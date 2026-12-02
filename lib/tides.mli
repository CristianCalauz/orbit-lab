type t =
  { separation : float
  ; near_outward : float
  ; far_outward : float
  ; surface_gravity : float
  ; fluid_roche_distance : float option
  }

(** Newtonian acceleration relative to the selected body's center. Distances
    are in AU and accelerations are in m/s². The Roche estimate is available
    for a non-overlapping pair with a reference at least ten times heavier. *)
val estimate : reference:Physics.body -> Physics.body -> t option

type synchronization = private
  { initial_spin : float
  ; synchronous_spin : float
  ; relaxation_years : float
  }

(** Fixed circular orbit approximation with a uniform spherical satellite.
    Accepts bound, non-overlapping osculating orbits up to eccentricity 0.05.
    [response_seconds] is the Love number k₂ times the lag in seconds.
    Spin is signed in radians per year and relaxation is the e-folding time. *)
val synchronization :
  reference:Physics.body -> Physics.body -> Orbit_estimate.t ->
  response_seconds:float -> synchronization option

val spin_after : synchronization -> years:float -> float option
