type side = Behind | Ahead

val sides : side list
val key : side -> string
val probe_id : side -> int
val sun_id : int
val giant_id : int
val checkpoint_distance : float
val initial_bodies : unit -> Physics.body array

type reading =
  { frame : int
  ; distance : float
  ; sun_speed : float
  ; giant_speed : float
  }

type pass = { approach : reading; closest : reading; departure : reading }

val read : Replay.t -> side -> frame:int -> reading option

(** Departure is the first saved sample outside the approach distance. *)
val analyze : Replay.t -> side -> pass option
