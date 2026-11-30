val primary_id : int
val secondary_id : int
val l1_probe_id : int
val l4_probe_id : int
val l1 : Physics.vector
val l4 : Physics.vector
val offset : float
val initial_bodies : unit -> Physics.body array

val frame_at : (int -> Physics.vector option) -> Camera.frame option
val displacement : Camera.frame -> equilibrium:Physics.vector -> Physics.vector -> float
