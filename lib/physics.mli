(** Positions are in AU, velocities in AU/year, and masses in solar masses. *)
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
type impact =
  { time : float
  ; first_slot : int
  ; second_slot : int
  ; remnant : body
  ; kinetic_loss : float
  ; energy_change : float
  }

val norm : vector -> float
val subtract : vector -> vector -> vector
val distance : vector -> vector -> float
val momentum : body array -> vector
val angular_momentum : body array -> float
val spin_from_hours : float -> float
val spin_hours : float -> float
val center_of_mass : body array -> vector
val recenter : body array -> body array
val circular_orbit : around:body -> mass:float -> distance:float -> phase:float -> vector * vector
val periapsis_orbit :
  around:body -> mass:float -> distance:float -> apoapsis:float -> phase:float -> clockwise:bool -> vector * vector
val is_tracer : body -> bool
val softening : float
val shortest_period : body array -> float
val energy : body array -> float
val step : dt:float -> body array -> body array
type run
val prepare : duration:float -> intervals:int -> max_step:float -> body array -> run
val next_frame : run -> unit
val take_impacts : run -> impact list
val write_frame : run -> (int -> float -> unit) -> unit
val trajectory : duration:float -> intervals:int -> max_step:float -> body array -> sample array
val overlap : body array -> (body * body) option
