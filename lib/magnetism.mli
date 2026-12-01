type field
type conditions = { conducting_liquid : bool; convection : bool }
type settings = { field : field; core : conditions option }

val unspecified : field
val none : settings
val dipole : float -> field option
val surface_strength : field -> float option

(** Ideal exterior dipole magnitude in microteslas at a distance in body radii
    and a magnetic latitude in degrees from the equator. *)
val strength_at : radius_ratio:float -> latitude_degrees:float -> field -> float option

(** Equatorial strength in microteslas. Distance is from the center, in body radii. *)
val equatorial_at : radius_ratio:float -> field -> float option
val missing_conditions : rotating:bool -> conditions option -> string list
