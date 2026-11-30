type buffer = (float, Bigarray.float64_elt, Bigarray.c_layout) Bigarray.Array1.t
type t

val buffer : int -> buffer
val width : int -> int
val create : duration:float -> intervals:int -> Physics.sample -> t
val append : t -> start:int -> buffer -> bool
val available : t -> int
val complete : t -> bool
val bytes : t -> int
val position : t -> frame:int -> body:int -> Physics.vector
val sample : t -> int -> Physics.sample
