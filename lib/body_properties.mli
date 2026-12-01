type density_basis = Composition | Mass_radius
type direction = Clockwise | Counterclockwise
type rotation = No_spin | Spinning of float * direction

(** Density in grams per cubic centimetre and the basis for the estimate. *)
val density : Scenario.system -> Physics.body -> (float * density_basis) option

(** Rotation period in hours and direction in the simulation plane. *)
val rotation : Physics.body -> rotation

val magnetism : Scenario.system -> int -> Magnetism.settings
