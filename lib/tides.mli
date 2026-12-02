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
