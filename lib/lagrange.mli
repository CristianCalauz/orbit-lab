type frame = private { origin : Physics.vector; axis : Physics.vector }

val primary_id : int
val secondary_id : int
val l1_probe_id : int
val l4_probe_id : int
val l1 : Physics.vector
val l4 : Physics.vector
val offset : float
val initial_bodies : unit -> Physics.body array

(** Coordinates in AU about the pair's barycenter, with +x toward the secondary. *)
val frame : primary:Physics.vector -> secondary:Physics.vector -> frame option
val frame_at : (int -> Physics.vector option) -> frame option
val local : frame -> Physics.vector -> Physics.vector
val displacement : frame -> equilibrium:Physics.vector -> Physics.vector -> float
