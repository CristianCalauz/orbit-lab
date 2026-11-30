(** Positions are in AU, velocities in AU/year, and masses in solar masses. *)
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

val norm : vector -> float
val subtract : vector -> vector -> vector
val distance : vector -> vector -> float
val momentum : body array -> vector
val center_of_mass : body array -> vector
val recenter : body array -> body array
val circular_orbit : around:body -> mass:float -> distance:float -> phase:float -> vector * vector
val is_tracer : body -> bool
val softening : float
val shortest_period : body array -> float
val energy : body array -> float
val step : dt:float -> body array -> body array
type run
val prepare : duration:float -> intervals:int -> max_step:float -> body array -> run
val next_frame : run -> unit
val write_frame : run -> (int -> float -> unit) -> unit
val trajectory : duration:float -> intervals:int -> max_step:float -> body array -> sample array
val overlap : body array -> (body * body) option
