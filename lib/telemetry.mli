type metric = Speed of int | Separation of int * int | Energy_drift
type point = { frame : int; value : float }
type bounds = { lowest : point; highest : point }
type csv = { filename : string; contents : string }
type t

val create : Replay.t -> metric -> t
val refresh : t -> unit
val available : t -> int
val bounds : t -> bounds option
val value : t -> frame:int -> float option
(** Exports all available saved frames, leaving a value empty when the measurement is unavailable. *)
val csv : t -> csv
