type preset = Solar | Binary | Encounter | Composition_demo

type system =
  { bodies : Physics.body array
  ; recipes : (int * Materials.recipe) list
  }

type size = Radius of float | Composition of Materials.recipe

type planet =
  { name : string
  ; mass : float
  ; size : size
  ; parent : int
  ; distance : float
  ; phase : float
  }

val presets : preset list
val key : preset -> string
val label : preset -> string
val description : preset -> string
val initial : preset -> system
val limit : int
val valid_mass : float -> bool
val add : system -> planet -> (system, string) result
val remove : system -> id:int -> system
