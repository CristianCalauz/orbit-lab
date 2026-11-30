type radius = Small | Jupiter | Large
type tilt = Edge_on | Two | Five_half | Eight
type brightness = Uniform | Limb_darkening
type fit_method = Deepest | Whole_curve | Radius_and_angle
type setup =
  { radius : radius; tilt : tilt; brightness : brightness
  ; fit_method : fit_method; fit_overlay : bool; trial : int option
  ; photometry : Photometry.setup option; frame : int option }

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

(** A bookmark identifies a one-based trial in a seeded coverage experiment.
    The link records the experiment settings and omits the animation frame. *)
val coverage_trial_query : setup -> number:int -> string option
val coverage_trial_from_query : setup -> string -> int option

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

type fit = private { jupiter_radii : float; angle_degrees : float option; rms_ppm : float; flux : float array }
type fits = { uniform : fit; limb_darkened : fit }

(** Fit both brightness profiles with a known orbit and stellar radius.
    The joint fit matches the measured depth and chooses an angle by whole-curve RMS.
    RMS uses all saved samples over the observing window.
    A flat curve gives no fit. *)
val fit_radius : fit_method:fit_method -> trajectory -> result -> fits option

(** Trial indices uniformly sample 0° to 8°, including both endpoints. *)
val trial_steps : int
val trial_degrees : int -> float

type trial_error = { uniform_ppm : float; limb_ppm : float }

(** Profile the whole-curve RMS residual at each trial, matching the observed
    maximum dimming by adjusting the radius separately for each brightness profile. *)
val fit_sensitivity : trajectory -> result -> trial_error array option

(** Radius and predicted curve for each stellar model at a trial angle. *)
val fit_trial : index:int -> trajectory -> result -> fits option
