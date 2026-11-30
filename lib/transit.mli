type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type brightness = Uniform | Limb_darkening
type fit_method = Deepest | Whole_curve
type setup =
  { radius : radius; tilt : tilt; brightness : brightness
  ; fit_method : fit_method; fit_overlay : bool; frame : int option }

val default : setup
val star_radius : float
val planet_radius : radius -> float
val radius_key : radius -> string
val radius_of_key : string -> radius option
val tilt_key : tilt -> string
val tilt_of_key : string -> tilt option
val brightness_key : brightness -> string
val brightness_of_key : string -> brightness option
val fit_method_key : fit_method -> string
val fit_method_of_key : string -> fit_method option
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

type reading = { sky : Physics.vector; in_front : bool; flux : float; uniform_flux : float }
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

type fit = private { jupiter_radii : float; rms_ppm : float; flux : float array }
type fits = { uniform : fit; limb_darkened : fit }

(** Fit both brightness profiles using known geometry and stellar radius.
    RMS uses all saved samples over the observing window for either method.
    A flat curve gives no fit. *)
val fit_radius : fit_method:fit_method -> result -> fits option
