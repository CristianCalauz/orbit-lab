type positions = { original : Physics.vector option; modified : Physics.vector option }
type bounds = { minimum : Physics.vector; maximum : Physics.vector }
type separation = { frame : int; distance : float }
type t

val create : original:Replay.t -> modified:Replay.t -> Physics.maneuver -> t
val positions : t -> frame:int -> positions
val separation : positions -> float option

(** Reads newly available frames in both replays. Bounds include either path,
    and the largest separation uses shared frames from the maneuver onward. *)
val refresh : t -> unit
val available : t -> int
val bounds : t -> bounds option
val widest : t -> separation option
