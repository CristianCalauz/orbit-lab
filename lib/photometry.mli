type setup = private { noise_ppm : int; visits : int; seed : int }

val default : setup
val make : noise_ppm:int -> visits:int -> seed:int -> setup option
val next_sample : setup -> setup

type depth_fit =
  { depth_ppm : float; standard_error_ppm : float; fitted_flux : float array }

type depth_comparison = { first_depth : depth_fit; average_depth : depth_fit }

type result =
  { first : float array
  ; average : float array
  ; first_rms_ppm : float
  ; average_rms_ppm : float
  ; expected_rms_ppm : float
  ; depths : depth_comparison option
  }

(** Add independent Gaussian noise per sample and per visit. Flux values
    are fractions of unobscured brightness. The average combines visits at
    corresponding sample times, with RMS measured against the input flux.
    Given a varying input transit shape, the depth fit solves for its
    amplitude and a constant baseline. Its standard error uses the supplied
    per-sample noise level. *)
val observe : setup -> flux:float array -> result
