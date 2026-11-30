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
