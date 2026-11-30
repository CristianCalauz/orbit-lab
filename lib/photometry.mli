type setup = private { noise_ppm : int; visits : int; seed : int }

val default : setup
val make : noise_ppm:int -> visits:int -> seed:int -> setup option
val next_sample : setup -> setup

type result =
  { first : float array
  ; average : float array
  ; first_rms_ppm : float
  ; average_rms_ppm : float
  ; expected_rms_ppm : float
  }

(** Add independent Gaussian noise per sample and per visit. Flux values
    are fractions of unobscured brightness. The average combines visits at
    corresponding sample times, with RMS measured against the input flux. *)
val observe : setup -> flux:float array -> result
