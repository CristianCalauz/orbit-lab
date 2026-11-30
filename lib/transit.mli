type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type brightness = Uniform | Limb_darkening
type setup =
  { radius : radius; tilt : tilt; brightness : brightness; fit_overlay : bool; frame : int option }

val default : setup
val star_radius : float
val planet_radius : radius -> float
val radius_key : radius -> string
val radius_of_key : string -> radius option
val tilt_key : tilt -> string
val tilt_of_key : string -> tilt option
val brightness_key : brightness -> string
val brightness_of_key : string -> brightness option
(** Surface intensity relative to the centre at a given fraction of the stellar radius. *)
val intensity : brightness -> float -> float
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

type reading = { sky : Physics.vector; flux : float; uniform_flux : float }
type moments = { ingress : int; deepest : int; egress : int; duration_hours : float }
type kind = Full | Grazing | Miss
type result =
  { samples : reading array
  ; moments : moments option
  ; depth : float
  ; uniform_depth : float
  ; kind : kind
  }

val observe : trajectory -> setup -> result

type fit = private { brightness : brightness; jupiter_radii : float }
type fits = { uniform : fit; limb_darkened : fit }

(** Fit the depths of both brightness profiles at the deepest saved sample, with
    known projected separation and stellar radius. A flat curve gives no fit. *)
val fit_radius : result -> fits option

(** Render the fitted radius over the same solved orbit and viewing angle. *)
val fitted_flux : trajectory -> tilt:tilt -> fit -> float array
