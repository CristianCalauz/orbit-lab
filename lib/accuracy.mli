type shape = Circle | Mild_ellipse | Eccentric | High_eccentricity
type resolution = Steps_120 | Steps_240 | Steps_480
type setup = { shape : shape; resolution : resolution; frame : int option }

val default : setup
val eccentricity : shape -> float
val shape_key : shape -> string
val shape_of_key : string -> shape option
val steps : resolution -> int
val resolution_of_key : string -> resolution option
val intervals : int
val period : float
val time : int -> float
val query : setup -> string
val from_query : string -> setup option

type reading = { position : Physics.vector; error : float }
type run = { readings : reading array; peak_frame : int; peak_energy_drift : float }
type result = { reference : Physics.vector array; coarse : run; fine : run }

(** Compare the sandbox integrator at two step sizes to an unsoftened Kepler
    orbit. All positions are star-relative. Position errors use AU and peak
    energy drift is an absolute percentage measured at the saved frames. *)
val compare : setup -> result

val peak_error : run -> float

type sweep
type convergence_sample = { steps : int; peak_error : float; observed_order : float option }

(** Evaluate the same orbit at 120, 240, 480 and 960 steps. *)
val sweep : shape -> sweep

(** Reuse the two trajectories from the sweep that match this resolution. *)
val comparison : sweep -> resolution -> result

(** Report peak errors in AU. The observed order compares each error with
    the preceding resolution's error under a factor-of-two step refinement. *)
val convergence : sweep -> convergence_sample array
