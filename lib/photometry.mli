type noise_model = Independent | Correlated
type coverage_target = Depth | Midpoint
type coverage_level = One_sigma | Ninety | Ninety_five

type setup = private
  { noise_ppm : int; visits : int; seed : int; timing_offset : int option
  ; noise_model : noise_model; fit_noise_model : noise_model option
  ; coverage_target : coverage_target; coverage_level : coverage_level; coverage_trials : int }

val default : setup
val make : noise_ppm:int -> visits:int -> seed:int -> timing_offset:int option -> setup option
val timing_offset_of_key : string -> int option
val noise_model_key : noise_model -> string
val noise_model_of_key : string -> noise_model option
val correlation : noise_model -> float
val with_noise_model : noise_model -> setup -> setup
val with_fit_noise_model : noise_model option -> setup -> setup
val assumed_noise_model : setup -> noise_model
val coverage_target_key : coverage_target -> string
val coverage_target_of_key : string -> coverage_target
val with_coverage_target : coverage_target -> setup -> setup
val coverage_level_key : coverage_level -> string
val coverage_level_of_key : string -> coverage_level
val with_coverage_level : coverage_level -> setup -> setup
val coverage_multiplier : coverage_level -> float

(** Select a repeat count. The extended run uses 512 trials and other inputs
    fall back to the default of 128 trials. *)
val with_coverage_trials : int -> setup -> setup

val next_sample : setup -> setup

type timing_range = { first_offset : int; last_offset : int }

type timing_fit =
  { midpoint_offset : int; ranges : timing_range list; reaches_limit : bool }

type depth_fit =
  { depth_ppm : float; standard_error_ppm : float; fitted_flux : float array
  ; residual : float array
  (** Measured minus fitted relative flux at each sample. *)
  ; transformed_residual : float array
  (** The same residuals after the assumed covariance transform. *)
  ; timing : timing_fit option
  ; residual_lag : float option
  (** Lag-one autocorrelation after applying the assumed fit covariance. *)
  }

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

(** Add Gaussian noise, with independent visits and either independent samples
    or stationary first-order autoregressive noise within each visit. The noise
    level is the marginal standard deviation in both cases. Flux values are
    fractions of unobscured brightness. The average combines visits at
    corresponding sample times, with RMS measured against the input flux.
    Given a varying input transit shape, the depth fit solves for its
    amplitude and a constant baseline. Its standard error uses the supplied
    per-sample noise level. A timing offset shifts the injection by that many
    samples and enables a search over integer shifts up to 40 samples on
    either side of nominal. For a positive dip, timing ranges group adjacent
    trial offsets within one chi-square unit of the best fit. With zero noise,
    they group equal minima. Fits use the assumed covariance, which defaults
    to the simulated model. *)
val observe : setup -> flux:float array -> result

type coverage_errors =
  | Depth_errors of { rmse_ppm : float; reported_error_ppm : float }
  | Midpoint_errors of { rmse_samples : float option; estimates : int }

type coverage_counts = { covered : int; edge_intervals : int }
type coverage_summary
val counts_at : coverage_level -> coverage_summary -> coverage_counts
val coverage_errors : coverage_summary -> coverage_errors

(** The two-sided 95% Wilson score interval for a measured coverage rate.
    Returns bounds as fractions of 1, or [None] for invalid counts. *)
val coverage_confidence_interval : covered:int -> trials:int -> (float * float) option

type coverage_overlap
type coverage_history
type coverage_result = private
  { trials : int; matching : coverage_summary; selected : coverage_summary
  ; overlap : coverage_overlap; history : coverage_history }

type coverage_trial
type coverage_outcome = Both_cover | Matching_only | Selected_only | Neither_covers

type inspected_fit =
  { estimate : float; intervals : (float * float) list; covers_truth : bool; at_limit : bool }

type inspected_trial =
  { target : coverage_target; truth : float
  ; matching_interval : inspected_fit option; selected_interval : inspected_fit option }

(** Completed trials in draw order. Inspection values are in ppm for depth
    and in samples relative to nominal midpoint for timing. *)
val coverage_history : coverage_result -> coverage_trial array
val coverage_outcome : coverage_level -> coverage_trial -> coverage_outcome
val coverage_outcome_key : coverage_outcome -> string
val inspect_coverage_trial : coverage_level -> coverage_trial -> inspected_trial
val timing_limit : int

type paired_counts =
  { both_covered : int; matching_only : int; selected_only : int; neither_covered : int }

val paired_counts_at : coverage_level -> coverage_result -> paired_counts

(** A two-sided 95% Newcombe hybrid score interval (method 10) for the
    matching fit's coverage rate minus the selected fit's. Returns bounds
    as fractions of 1, or [None] for an empty or invalid table. *)
val paired_confidence_interval : paired_counts -> (float * float) option

type coverage_run

(** Prepare a repeat experiment. Each trial uses a new synthetic stack shared
    by both fits. Depth coverage fixes timing, and midpoint coverage searches
    the shift grid. Returns [None] for zero noise or an unidentifiable depth. *)
val start_coverage : setup -> flux:float array -> coverage_run option

(** Advance the same seeded stream and report cumulative coverage at every
    level. For critical value [z], depth uses [z] reported standard errors and
    midpoint uses a profiled chi-square increase of at most [z * z].
    Midpoint RMSE uses fitted midpoints. All trials count toward coverage. *)
val advance_coverage : coverage_run -> count:int -> coverage_result
