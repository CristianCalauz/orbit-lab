type metric = Speed of int | Separation of int * int | Energy_drift
type point = { frame : int; value : float }
type bounds = { lowest : point; highest : point }
type t

val create : Replay.t -> metric -> t
val refresh : t -> unit
val available : t -> int
val bounds : t -> bounds option
val value : t -> frame:int -> float option
