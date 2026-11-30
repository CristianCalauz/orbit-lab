type preset = Solar | Binary | Encounter

type planet =
  { name : string
  ; mass : float
  ; radius : float
  ; parent : int
  ; distance : float
  ; phase : float
  }

val presets : preset list
val key : preset -> string
val label : preset -> string
val description : preset -> string
val initial : preset -> Physics.body array
val limit : int
val add : Physics.body array -> planet -> (Physics.body array, string) result
val remove : Physics.body array -> id:int -> Physics.body array
