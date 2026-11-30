type direction = Counterclockwise | Clockwise
type t = private { eccentricity : float; direction : direction }

type estimate = { periapsis : float; apoapsis : float; period : float }

val make : eccentricity:float -> direction:direction -> (t, string) result
val circular : t

(** Distances are in AU. The period is the ideal two-body period in years. *)
val estimate : t -> primary_mass:float -> mass:float -> distance:float -> estimate
val initial_state :
  t -> around:Physics.body -> mass:float -> distance:float -> phase:float -> Physics.vector * Physics.vector
