type setup = private { noise_ppm : int; visits : int; seed : int; timing_offset : int option }

val default : setup
val make : noise_ppm:int -> visits:int -> seed:int -> timing_offset:int option -> setup option
val timing_offset_of_key : string -> int option
val next_sample : setup -> setup

type depth_fit =
  { depth_ppm : float; standard_error_ppm : float; fitted_flux : float array
  ; midpoint_offset : int option }

type depth_comparison = { first_depth : depth_fit; average_depth : depth_fit }

type result =
  { reference_flux : float array
  ; first : float array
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
    per-sample noise level. A timing offset shifts the injection by that many
    samples and enables a search over integer shifts up to 40 samples on
    either side of nominal. A midpoint is reported for a positive dip. *)
val observe : setup -> flux:float array -> result
