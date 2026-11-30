type direction = Along_velocity | Against_velocity | Radial_out | Radial_in

val speed_km_s : Physics.vector -> float
val increment :
  reference:Physics.body -> Physics.body -> direction:direction -> delta_km_s:float -> (Physics.vector, string) result

(** Adds a velocity increment in the chosen reference body's frame.
    The returned velocity uses the original simulation coordinates. *)
val change :
  reference:Physics.body -> Physics.body -> direction:direction -> delta_km_s:float -> (Physics.vector, string) result
