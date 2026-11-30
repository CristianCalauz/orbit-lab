type target = Inner | Outer | Wide
type setup = { target : target; circularize : bool; frame : int option }

val default : setup
val parking_radius : float
val departure : int
val arrival : int
val later : int
val intervals : int
val target_key : target -> string
val target_of_key : string -> target option
val query : setup -> string
val from_query : string -> setup option

type plan =
  { radius : float
  ; coast : float
  ; departure_delta : float
  ; arrival_delta : float
  ; timeline : Scenario.timeline
  ; initial : Physics.sample
  ; maneuvers : Physics.maneuver list
  }

val plan : setup -> plan
val time : plan -> int -> float
val position : Replay.t -> frame:int -> Physics.vector option

type reading = { radius : float; eccentricity : float option }
val read : Replay.t -> frame:int -> reading option
