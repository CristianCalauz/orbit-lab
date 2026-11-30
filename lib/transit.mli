type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type setup = { radius : radius; tilt : tilt; frame : int option }

val default : setup
val star_radius : float
val planet_radius : radius -> float
val radius_key : radius -> string
val radius_of_key : string -> radius option
val tilt_key : tilt -> string
val tilt_of_key : string -> tilt option
val intervals : int
val midpoint : int
val hours : int -> float
val query : setup -> string
val from_query : string -> setup option

(** Fraction of a uniform stellar disc covered by an opaque planet. Radius and separation
    are expressed in stellar radii. *)
val covered_fraction : planet_ratio:float -> separation:float -> float
type trajectory
val trajectory : unit -> trajectory

type reading = { sky : Physics.vector; flux : float }
type moments = { ingress : int; deepest : int; egress : int; duration_hours : float }
type kind = Full | Grazing | Miss
type result =
  { samples : reading array
  ; moments : moments option
  ; depth : float
  ; kind : kind
  }

val observe : trajectory -> setup -> result
