type t =
  { separation : float
  ; near_outward : float
  ; far_outward : float
  ; surface_gravity : float
  ; fluid_roche_distance : float option
  }

(** Newtonian acceleration relative to the selected body's center. Distances
    are in AU and accelerations are in m/s². The Roche estimate is available
    for a non-overlapping pair with a reference at least ten times heavier. *)
val estimate : reference:Physics.body -> Physics.body -> t option

type synchronization = private
  { initial_spin : float
  ; synchronous_spin : float
  ; relaxation_years : float
  ; inertia_kg_m2 : float
  }

(** Fixed circular orbit approximation with a uniform spherical satellite.
    Accepts bound, non-overlapping osculating orbits up to eccentricity 0.05.
    [response_seconds] is the Love number k₂ times the lag in seconds.
    Spin is signed in radians per year and relaxation is the e-folding time. *)
val synchronization :
  reference:Physics.body -> Physics.body -> Orbit_estimate.t ->
  response_seconds:float -> synchronization option

val spin_after : synchronization -> years:float -> float option

val is_synchronous : synchronization -> bool
val preview_steps : int
val default_preview_span : int
val valid_preview_span : int -> bool
val relaxation_times_at_step : ?span:int -> int -> float
(** Smallest supported span at least [minimum] with a finite endpoint that
    includes the requested elapsed time. *)
val preview_span_covering : minimum:int -> synchronization -> years:float -> int option

(** The fitting span and the sample nearest the requested elapsed time. *)
val nearest_preview_sample : minimum:int -> synchronization -> years:float -> (int * int) option

val default_reduction_percent : float
val valid_target_percent : float -> bool
val valid_reduction_percent : float -> bool

type response_goal = Spin_reduction | Heat_fraction

type forecast_target = { elapsed_years : float; relaxation_times : float; preview_step : int option }

(** Exact model time for a reduction of the starting absolute spin offset
    or a share of the limiting heat.
    [preview_step] is the first slider sample at or after that time. [preview_clock]
    sets the relaxation time for the slider when comparing a second response. *)
val forecast_target :
  ?goal:response_goal -> ?span:int -> ?preview_clock:synchronization -> synchronization -> percent:float -> forecast_target option

type spin_target = forecast_target
val spin_reduction_target :
  ?span:int -> ?preview_clock:synchronization -> synchronization -> percent:float -> spin_target option

(** Required response in seconds to reduce the starting spin difference by
    a given percentage or generate a percentage of the limiting heat by a
    positive elapsed time. *)
val response_for_target :
  ?goal:response_goal -> synchronization -> response_seconds:float -> percent:float -> years:float -> float option

type forecast_fractions = { spin_remaining : float; power_remaining : float; heat_fraction : float }

(** Fractions of initial absolute spin offset, initial power, and limiting heat,
    respectively, at a nonnegative number of relaxation times. *)
val forecast_fractions : float -> forecast_fractions

(** Percentage of the starting absolute spin offset, or zero for an already
    synchronous start. *)
val spin_remaining_percent : synchronization -> relaxation_times:float -> float

type heating = { torque_nm : float; power_watts : float; heat_joules : float }

(** Limiting dissipated energy in the fixed orbit's co-rotating frame. *)
val heat_limit_joules : synchronization -> float option

(** Spin energy still available to dissipate as heat at the given elapsed time. *)
val heat_remaining_after : synchronization -> years:float -> float option

type heat_interval = private { start_years : float; end_years : float }

(** Both elapsed times must be finite and nonnegative, and the end must be at or after the start. *)
val heat_interval : start_years:float -> end_years:float -> heat_interval option

val heat_interval_duration : heat_interval -> float

(** Move the interval to a new start time while keeping its duration. A nonfinite
    endpoint or a positive duration that rounds to zero makes the move unavailable. *)
val move_heat_interval : heat_interval -> start_years:float -> heat_interval option

(** Heat generated in joules during the interval, including intervals beyond the preview. *)
val heat_in_interval : synchronization -> heat_interval -> float option

type heat_interval_comparison =
  { primary_joules : float option
  ; comparison_joules : float option
  ; comparison_minus_primary_joules : float option
  }

(** Compare the joules generated over the same elapsed interval. The signed
    difference is available when both heat totals are finite. *)
val compare_interval_heat : synchronization -> synchronization -> heat_interval -> heat_interval_comparison

type heat_interval_sample =
  { sample_start_years : float
  ; measurement : (heat_interval * heat_interval_comparison) option
  }

(** Place the same interval at each of the 501 sampled start times. A sample
    keeps its start time when the moved interval cannot be represented. *)
val heat_interval_sweep :
  span:int -> primary:synchronization -> comparison:synchronization -> heat_interval -> heat_interval_sample array

type heat_interval_peak = { step : int; interval : heat_interval; gap_joules : float }

type heat_interval_peaks =
  { primary_peak : heat_interval_peak option
  ; comparison_peak : heat_interval_peak option
  }

(** The largest sampled lead for each response. Use the earliest sample when
    two positions give the same lead and omit a peak when that response never leads. *)
val heat_interval_sweep_peaks : heat_interval_sample array -> heat_interval_peaks

(** Place a positive-length interval where two distinct responses with the
    same available spin energy generate equal heat. *)
val equal_heat_interval : synchronization -> synchronization -> heat_interval -> heat_interval option

type heat_interval_model_peaks =
  { primary_maximum : (heat_interval * float) option
  ; comparison_maximum : (heat_interval * float) option
  }

(** Strongest leads between the start and end of the preview, measured at
    its boundaries and the analytic turning point. Each result includes the
    interval and the signed difference in joules. As with [equal_heat_interval],
    the responses must start with the same available spin energy. *)
val heat_interval_model_peaks :
  span:int -> primary:synchronization -> comparison:synchronization -> heat_interval -> heat_interval_model_peaks

(** Strongest leads over all interval starts and lengths from zero to the
    preview horizon. Each result contains the interval and the signed gap. *)
val heat_duration_model_peaks :
  span:int -> primary:synchronization -> comparison:synchronization -> heat_interval_model_peaks

type heat_duration_sample =
  { duration_years : float
  ; model_peaks : heat_interval_model_peaks
  }

val heat_duration_steps : int

(** Model both strongest leads at evenly spaced lengths from zero to the
    preview horizon. Return no sweep when the shared heat limit is unavailable. *)
val heat_duration_sweep :
  span:int -> primary:synchronization -> comparison:synchronization -> heat_duration_sample array option

type heat_duration_peak = { duration_step : int; lead_joules : float }

type heat_duration_peaks =
  { primary_duration_peak : heat_duration_peak option
  ; comparison_duration_peak : heat_duration_peak option
  }

(** Select each response's largest lead from the length sweep. Ties select
    the first sample, and a response that never leads has no peak. *)
val heat_duration_sweep_peaks : heat_duration_sample array -> heat_duration_peaks

(** Export both lead magnitudes and the exact measured endpoints for each
    duration. An absent lead leaves its three fields empty. *)
val heat_duration_csv :
  span:int -> body_id:int -> reference_id:int -> primary_seconds:float -> comparison_seconds:float ->
  heat_duration_sample array -> string

(** Energy for the given share of a positive available heat limit. *)
val heat_target_joules : synchronization -> percent:float -> float option

(** Share of the heat limit for a positive energy strictly below that limit. *)
val heat_target_percent : synchronization -> joules:float -> float option

(** Positive torque acts counterclockwise. Heating is the energy dissipated
    by reducing the spin offset in the fixed orbit's co-rotating frame. *)
val heating_after : synchronization -> years:float -> heating option

(** Elapsed time where heating power crosses for two distinct responses of
    the same body, starting spin, and orbit. *)
val heating_power_crossing_years : synchronization -> synchronization -> float option

type heat_difference_peak = { peak_years : float; comparison_minus_primary_joules : float }

(** Largest absolute difference in accumulated heat for two responses of the
    same body, starting spin, and orbit. The signed difference gives the lead. *)
val peak_heat_difference : synchronization -> synchronization -> heat_difference_peak option

(** Exports one interval with exact endpoints, both heat totals, and their signed difference. *)
val heat_interval_csv :
  body_id:int -> reference_id:int -> primary:float * synchronization ->
  comparison:float * synchronization -> heat_interval -> string

(** Export each available modelled optimum with its exact endpoints, duration,
    both heat totals, and signed difference. Use [heat_duration_model_peaks]
    with the same span and responses to produce the intervals. *)
val heat_duration_model_peaks_csv :
  span:int -> body_id:int -> reference_id:int -> primary:float * synchronization ->
  comparison:float * synchronization -> heat_interval_model_peaks -> string

(** Export both heat totals and the signed difference at every sampled interval start. *)
val heat_interval_sweep_csv :
  span:int -> body_id:int -> reference_id:int -> primary:float * synchronization ->
  comparison:float * synchronization -> heat_interval -> string

(** Exports the 501 positions of the forecast slider over the chosen span in
    relaxation times. The default span is five. *)
val forecast_csv : ?span:int -> body_id:int -> reference_id:int -> response_seconds:float -> synchronization -> string

(** Exports both responses in columns at the 501 physical times of the
    primary slider. Appends the chosen heat target and exact crossing times,
    including crossings beyond the preview. *)
val comparison_csv :
  span:int -> body_id:int -> reference_id:int -> reduction_percent:float option ->
  heat_target_percent:float option ->
  primary:float * synchronization -> comparison:float * synchronization -> string
