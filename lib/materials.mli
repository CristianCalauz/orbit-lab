type element = Iron | Nickel | Silicon | Carbon

type material =
  { symbol : string
  ; name : string
  ; density : float
  }

type recipe
type error = Invalid_percentage | Repeated_element | Total of int

val elements : element list
(** Density in the solid reference state, in grams per cubic centimeter. *)
val describe : element -> material

(** Parts are hundredths of one percent by mass. An empty form field counts as zero. *)
val parse_percentage : string -> int option
val make_recipe : (element * int) list -> (recipe, error) result
val ingredients : recipe -> (element * int) list

type inventory = { known : (element * float) list; unknown : float }
val inventory : mass:float -> recipe option -> inventory
val combine : inventory -> inventory -> inventory

val density : recipe -> float
val radius_au : mass:float -> recipe -> float
val bulk_density : mass:float -> radius:float -> float
val kilometers : float -> float
