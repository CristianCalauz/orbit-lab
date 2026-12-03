type buffer = (float, Bigarray.float64_elt, Bigarray.c_layout) Bigarray.Array1.t
type t
type event =
  { frame : int
  ; impact : Physics.impact
  ; first : Physics.body
  ; second : Physics.body
  }

val remnant : event -> Physics.body option
val products : event -> Physics.body list
val buffer : int -> buffer
val width : int -> int
val create : ?maneuvers:Physics.maneuver list ->
  ?elemental_references:(int * Materials.elemental_reference) list ->
  duration:float -> intervals:int -> recipes:(int * Materials.recipe) list -> Physics.sample -> t
val append : ?maneuvers:Physics.maneuver_event list -> t -> start:int -> impacts:(int * Physics.impact) list -> buffer -> bool
val available : t -> int
val intervals : t -> int
(** Simulation time in years at a frame index. *)
val time_at : t -> int -> float
val complete : t -> bool
val bytes : t -> int
val position : t -> frame:int -> body:int -> Physics.vector option
val velocity : t -> frame:int -> body:int -> Physics.vector option
(** Looks up a body by its exact saved identity at the requested frame. *)
val body : t -> frame:int -> int -> Physics.body option
(** Visits available positions in the requested inclusive range, in frame order. *)
val iter_positions : t -> body:int -> first:int -> last:int -> (int -> Physics.vector -> unit) -> unit
val sample : t -> int -> Physics.sample
(** Frame of the most recent change to body identities, or zero for the starting layout. *)
val topology_frame : t -> int -> int
val events : t -> event list
val event_count : t -> int
val recent_events : t -> int -> event list
val maneuver_event : t -> frame:int -> Physics.maneuver_event option
val energy_change : t -> int -> float
(** Percent change relative to the initial energy magnitude, accounting for impacts and maneuvers. *)
val energy_drift : t -> frame:int -> float option
val resolve : t -> frame:int -> int -> int option
val remnant_inventory : t -> int -> Materials.inventory option
