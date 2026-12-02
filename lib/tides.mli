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
  ; inertia_kg_m2 : float
  }

(** Fixed circular orbit approximation with a uniform spherical satellite.
    Accepts bound, non-overlapping osculating orbits up to eccentricity 0.05.
    [response_seconds] is the Love number k₂ times the lag in seconds.
    Spin is signed in radians per year and relaxation is the e-folding time. *)
val synchronization :
  reference:Physics.body -> Physics.body -> Orbit_estimate.t ->
  response_seconds:float -> synchronization option

val spin_after : synchronization -> years:float -> float option

type forecast_fractions = { spin_remaining : float; power_remaining : float; heat_fraction : float }

(** Fractions of initial absolute spin offset, initial power, and limiting heat,
    respectively, at a nonnegative number of relaxation times. *)
val forecast_fractions : float -> forecast_fractions

type heating = { torque_nm : float; power_watts : float; heat_joules : float }

(** Positive torque acts counterclockwise. Heating is the energy dissipated
    by reducing the spin offset in the fixed orbit's co-rotating frame. *)
val heating_after : synchronization -> years:float -> heating option

(** Exports the 501 positions of the forecast slider from zero to five relaxation times. *)
val forecast_csv : body_id:int -> reference_id:int -> response_seconds:float -> synchronization -> string
