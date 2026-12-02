type metric = Speed of int | Separation of int * int | Near_tide of int * int | Energy_drift
type point = { frame : int; value : float }
type bounds = { lowest : point; highest : point }
type csv = { filename : string; contents : string }
type encounter =
  { first_frame : int
  ; last_frame : int
  ; closest : point
  ; relative_speed : float option
  }
type t

val create : Replay.t -> metric -> t
val refresh : t -> unit
val available : t -> int
val bounds : t -> bounds option
val value : t -> frame:int -> float option
(** Groups consecutive saved separation readings at or below a positive distance in AU.
    Gaps end a pass. The earliest minimum wins ties. Relative speed is in AU/year. *)
val encounters : t -> within:float -> encounter list
(** Exports all available saved frames, leaving a value empty when the measurement is unavailable. *)
val csv : t -> csv
