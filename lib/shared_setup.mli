type rotation = Default | Off | Pair of int * int

type t =
  { preset : Scenario.preset
  ; system : Scenario.system
  ; collision : Physics.collision_rule
  ; maneuvers : Physics.maneuver list
  ; selected : int
  ; frame : int option
  ; rotation : rotation
  }

val max_bytes : int
val encode : compact:bool -> t -> string
val decode : string -> (t, string) result
