type ingredient = Iron | Nickel | Silicon | Carbon | Quartz | Forsterite

type material =
  { symbol : string
  ; name : string
  ; density : float
  }

type layers = { core : ingredient; mantle : ingredient; core_share : int }
type recipe
type error = Invalid_percentage | Repeated_element | Total of int

val catalog : ingredient list
(** Density in the solid reference state, in grams per cubic centimeter. *)
val describe : ingredient -> material
val key : ingredient -> string
val find : string -> ingredient option

(** Parts are hundredths of one percent by mass. An empty form field counts as zero. *)
val parse_percentage : string -> int option
val make_recipe : (ingredient * int) list -> (recipe, error) result
val make_layers : core:ingredient -> mantle:ingredient -> core_share:int -> (recipe, error) result
val ingredients : recipe -> (ingredient * int) list
val layers : recipe -> layers option
val core_radius_fraction : layers -> float

type element = Fe | Ni | Si | C | Mg | O | S | Ca | Al | H | He

type elemental_reference = Earth_bulk | Solar_photosphere | Moon_silicate
val reference_key : elemental_reference -> string
val reference_of_key : string -> elemental_reference option

type inventory =
  { known : (ingredient * float) list
  ; elemental : (element * float) list
  ; other : float
  ; unknown : float
  }

(** The chart inventory for the reference's stated scope, with fractions scaled by [mass]. *)
val reference_inventory : mass:float -> elemental_reference -> inventory
(** Whole-body inventory from an editable recipe or a whole-body reference. *)
val inventory : ?reference:elemental_reference -> mass:float -> recipe option -> inventory
val combine : inventory -> inventory -> inventory
val portion : float -> inventory -> inventory

(** Known masses of the catalog's elements in the inventory's units.
    Minerals contribute their ideal stoichiometric shares. *)
val elemental_masses : inventory -> (element * float) list

val density : recipe -> float
val radius_au : mass:float -> recipe -> float
val bulk_density : mass:float -> radius:float -> float
val kilometers : float -> float
val kilograms : float -> float
val au_of_kilometers : float -> float
val solar_masses_of_kilograms : float -> float
