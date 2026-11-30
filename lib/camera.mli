type pair = private { primary : int; secondary : int; fraction : float }
type frame = private { origin : Physics.vector; axis : Physics.vector }

val pair : Physics.body array -> primary:int -> secondary:int -> pair option
val default_pair : Physics.body array -> pair option

(** Barycentric coordinates in AU with +x pointing from the primary to the secondary. *)
val frame_at : pair -> (int -> Physics.vector option) -> frame option
val local : frame -> Physics.vector -> Physics.vector
