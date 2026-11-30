type target = Inner | Outer | Wide
type burn_percent
type setup = { target : target; arrival_burn : burn_percent; frame : int option }

val default : setup
val skip_burn : burn_percent
val nominal_burn : burn_percent
val max_burn_percent : int
val burn_percent : int -> burn_percent option
val percent : burn_percent -> int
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
  ; forecast : Orbit_estimate.t option
  ; timeline : Scenario.timeline
  ; initial : Physics.sample
  ; maneuvers : Physics.maneuver list
  }

val plan : setup -> plan
val time : plan -> int -> float
val position : Replay.t -> frame:int -> Physics.vector option

type reading = { radius : float; orbit : Orbit_estimate.t option }
val read : Replay.t -> frame:int -> reading option
