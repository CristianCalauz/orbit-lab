type t =
  { preset : Scenario.preset
  ; system : Scenario.system
  ; selected : int
  ; frame : int option
  }

val max_bytes : int
val encode : compact:bool -> t -> string
val decode : string -> (t, string) result
