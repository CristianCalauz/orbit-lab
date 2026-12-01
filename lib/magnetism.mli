type field
type conditions = { conducting_liquid : bool; convection : bool }
type settings = { field : field; core : conditions option }

(** Magnitude in microteslas, unit direction in the meridian plane with right
    and north positive, and inclination from the local horizontal, positive inward. *)
type sample = { magnitude : float; direction : float * float; inclination_degrees : float }

val unspecified : field
val none : settings
val dipole : float -> field option
val surface_strength : field -> float option
val sample_at : radius_ratio:float -> latitude_degrees:float -> field -> sample option

(** Ideal exterior dipole magnitude in microteslas at a distance in body radii
    and a magnetic latitude in degrees from the equator. *)
val strength_at : radius_ratio:float -> latitude_degrees:float -> field -> float option

(** Equatorial strength in microteslas. Distance is from the center, in body radii. *)
val equatorial_at : radius_ratio:float -> field -> float option

(** Current strength divided by pinned strength when both readings give a
    finite, positive ratio. *)
val strength_ratio : current:float option -> pinned:float option -> float option

(** Ideal dipole inclination in degrees, positive inward. It depends only
    on magnetic latitude for the illustrated polarity. *)
val inclination_at : latitude_degrees:float -> float option

val missing_conditions : rotating:bool -> conditions option -> string list
