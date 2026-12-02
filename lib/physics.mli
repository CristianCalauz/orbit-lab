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

val velocity_component_limit : float
val valid_velocity : vector -> bool
val valid_maneuver : intervals:int -> maneuver -> bool
val valid_maneuvers : intervals:int -> maneuver list -> bool
val norm : vector -> float
val add : vector -> vector -> vector
val subtract : vector -> vector -> vector
val scale : float -> vector -> vector
val distance : vector -> vector -> float
(** The perpendicular component of the cross product of two planar vectors. *)
val cross : vector -> vector -> float
val momentum : body array -> vector
val angular_momentum : body array -> float
val spin_from_hours : float -> float
val spin_hours : float -> float

(** Orientation relative to the simulation axes, in radians. *)
val orientation_at : time:float -> body -> float
val phase_from_degrees : float -> float
val orientation_degrees : float -> float
val center_of_mass : body array -> vector
(** Axial moment of inertia of a uniform sphere in the supplied units. *)
val inertia : mass:float -> radius:float -> float
val recenter : body array -> body array
val circular_orbit : around:body -> mass:float -> distance:float -> phase:float -> vector * vector
val periapsis_orbit :
  around:body -> mass:float -> distance:float -> apoapsis:float -> phase:float -> clockwise:bool -> vector * vector
val is_tracer : body -> bool
val gravity : float
val softening : float
(** Softened acceleration toward a mass at the given displacement. *)
val acceleration_toward : mass:float -> vector -> vector
val shortest_period : body array -> float
val energy : body array -> float
val step : ?collision:collision_rule -> dt:float -> body array -> body array
type run
val prepare : ?collision:collision_rule -> ?maneuvers:maneuver list -> duration:float -> intervals:int -> max_step:float -> body array -> run
val next_frame : run -> unit
val take_impacts : run -> impact list
val take_maneuvers : run -> maneuver_event list
val write_frame : run -> (int -> float -> unit) -> unit
(** An optional last frame stops sampling early on the original time grid. *)
val trajectory : ?collision:collision_rule -> ?maneuvers:maneuver list -> ?last_frame:int -> duration:float -> intervals:int -> max_step:float -> body array -> sample array
val overlap : body array -> (body * body) option
