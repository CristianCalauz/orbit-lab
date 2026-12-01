type shape = Circle | Mild_ellipse | Eccentric | High_eccentricity
type resolution = Steps_120 | Steps_240 | Steps_480
type horizon = One_orbit | Four_orbits | Eight_orbits
type solver = Leapfrog | Rk4
type convergence_axis = Steps_per_orbit | Force_evaluations
type objective = Position_error | Energy_drift
type error_metric =
  | Distance | Kepler_phase | Radial | Transverse | Semimajor_axis | Eccentricity | Energy_change | Angular_momentum_change
type return_view = Position_mismatch | Error_growth
type phase_view = Selected_step | Half_step | Matched_work
type position_component = Total | Radial_component | Transverse_component
type share_target_pair = private { baseline_target : float; stricter_target : float }
type setup =
  { shape : shape; resolution : resolution; horizon : horizon; solver : solver; metric : error_metric
  ; axis : convergence_axis; objective : objective; round_trip : bool; return_view : return_view; turnaround : int option
  ; phase_view : phase_view; kepler_component : position_component; component_tolerance_km : float option
  ; max_above_percent : float option; share_targets : share_target_pair option
  ; budget_km : float option; force_budget : int64 option; frame : int option }

val default : setup
val eccentricity : shape -> float
val shape_key : shape -> string
val shape_of_key : string -> shape option
val resolutions : resolution list
val steps : resolution -> int
val resolution_of_key : string -> resolution option
val resolution_to_show : int -> resolution
val matched_resolution : solver -> resolution
val orbits : horizon -> int
val horizon_of_key : string -> horizon option
val solver_key : solver -> string
val solver_of_key : string -> solver
val solver_order : solver -> int
val axis_key : convergence_axis -> string
val axis_of_key : string -> convergence_axis
val objective_key : objective -> string
val objective_of_key : string -> objective
(** Force evaluations for the collision-free replay, including leapfrog's initial evaluation. *)
val force_evaluations : solver -> horizon -> int -> int
val force_evaluations_through_frame : solver -> int -> int -> int

type replay_pair_cap_fit = Both_within_cap | Selected_step_only | Both_over_cap
type replay_pair_work =
  { selected_evaluations : int; half_step_evaluations : int; cap_fit : replay_pair_cap_fit option }

(** Full-run costs for a resolution pair. Equality counts as within the cap. *)
val replay_pair_work : setup -> resolution -> replay_pair_work

val metric_key : error_metric -> string
val metric_of_key : string -> error_metric
val return_view_key : return_view -> string
val return_view_of_key : string -> return_view option
val phase_view_key : phase_view -> string
val phase_view_of_key : string -> phase_view
val position_component_key : position_component -> string
val position_component_of_key : string -> position_component
val component_metric : position_component -> error_metric
val budget_of_key : string -> float option
val budget_key : float -> string
val share_percent_of_key : string -> float option
val share_target_pair : baseline:float -> stricter:float -> share_target_pair option
val force_budget_of_key : string -> int64 option
val intervals_per_orbit : int
val intervals : horizon -> int
val turnaround_frame : setup -> int
val reference_semimajor_axis : float
val period : float
val time : int -> float
val elapsed_days : int -> float
val query : setup -> string
val from_query : string -> setup option

type reading =
  { position : Physics.vector; velocity : Physics.vector; error : float; radial_error : float; transverse_error : float
  ; semimajor_error : float option; eccentricity_error : float option
  ; energy_drift_percent : float; angular_momentum_drift_percent : float }
type run =
  { readings : reading array; final_bodies : Physics.body array
  ; peak_frame : int; radial_peak_frame : int; transverse_peak_frame : int
  ; semimajor_peak_frame : int; eccentricity_peak_frame : int
  ; energy_peak_frame : int; angular_momentum_peak_frame : int; peak_energy_drift : float }
type result = { reference : Physics.vector array; coarse : run; fine : run }

(** Kepler reference angle from periapsis in degrees at the given forward frame. *)
val reference_angle : result -> int -> float

(** Compare the selected integrator at two step sizes to an unsoftened Kepler
    orbit. Position and velocity are star-relative in AU and AU/year. Position
    errors use AU. Energy drift is signed per sample and absolute at its peak. *)
val compare : setup -> result

val peak_error : run -> float

(** Distance and semimajor axis errors use AU. Eccentricity is dimensionless.
    Energy and specific angular momentum drift use signed percentages of
    their initial magnitudes. Specific angular momentum uses the star-relative
    position and velocity cross product.
    Radial is positive outward from the star.
    Transverse is positive perpendicular to the reference radius in the
    direction of increasing orbital angle. Element errors measure the signed
    difference from the Kepler reference. An unavailable element returns [None]. *)
val error_value : error_metric -> reading -> float option
val error_peak_frame : error_metric -> run -> int
val peak_magnitude : error_metric -> run -> float option

type sweep
type convergence_sample = { steps : int; peak_error : float; objective_peak : float; observed_order : float option }

(** Evaluate the same start at 120, 240, 480 and 960 steps per reference orbit. *)
val sweep : ?solver:solver -> ?horizon:horizon -> shape -> sweep

(** Leapfrog and RK4 sweeps sharing the same initial state and Kepler reference. *)
val solver_sweeps : horizon:horizon -> shape -> sweep * sweep

(** Reuse the two trajectories from the sweep that match this resolution. *)
val comparison : sweep -> resolution -> result

type return_sample =
  { returned_position : Physics.vector; restored_velocity : Physics.vector
  ; position_error : float; velocity_error : float }
type return_run =
  { samples : return_sample array; return_peak_frame : int; growth_peak_frame : int; growth_peak_magnitude : float }
type retrace = { coarse_return : return_run; fine_return : return_run }

(** Start at the chosen forward frame, or at the endpoint by default, with
    reversed velocities. Sample the return
    in elapsed return time. Errors compare each state with the corresponding
    forward frame, after restoring the return velocity's direction. Units are
    AU and AU/year. *)
val retrace : ?turnaround:int -> sweep -> resolution -> retrace

(** Signed change in position mismatch over the preceding saved interval,
    in kilometers per day. At the turnaround there is no preceding interval. *)
val return_growth : return_run -> int -> float option

type phase_sample = { frame : int; angle : float; value : float }
type phase_cycle = { points : phase_sample array; peak_index : int }

(** Group rate samples by the matched forward interval. Cycles and their points
    follow the forward replay, starting with periapsis. The turnaround has no
    rate sample. Ties for the highest rate use the earliest return frame. *)
val phase_cycles : result -> return_run -> phase_cycle array

type phase_work_run =
  { solver : solver; resolution : resolution; evaluations : int; cycles : phase_cycle array; magnitude : float }

(** Compare leapfrog at 480 steps per orbit with RK4 at 120. [evaluations]
    counts one pass to or from the turnaround. The studies come from
    [solver_sweeps] for the shared shape and forward horizon. *)
val matched_phase_work : turnaround:int -> sweep * sweep -> phase_work_run * phase_work_run

(** Compare one-way Kepler position error in kilometers over the full forward
    horizon. Both runs use the same pair as [matched_phase_work]. A shared
    periapsis closes one curve at 360 degrees and starts the next at zero.
    Component peaks use their largest absolute magnitude and keep the sign. *)
val matched_kepler_phase : ?component:position_component -> sweep * sweep -> phase_work_run * phase_work_run

type kepler_peak_set = { distance : phase_sample; radial : phase_sample; transverse : phase_sample }
type kepler_eccentricity_sample = { shape : shape; leapfrog_peaks : kepler_peak_set; rk4_peaks : kepler_peak_set }

val component_peak : position_component -> kepler_peak_set -> phase_sample

(** Measure all three position peaks for the matched pair across the four
    supported eccentricities. Values are signed kilometers, and the closing
    periapsis of each complete orbit is reported as 360 degrees. *)
val kepler_eccentricity_sweep : horizon:horizon -> kepler_eccentricity_sample array

type kepler_error_history
type component_work_sample = { steps : int; evaluations : int; peaks : kepler_peak_set; history : kepler_error_history }
type component_work_study
type kepler_work_cache
type tolerance_result = { run : component_work_sample; meets : bool }
type eccentricity_tolerance_sample = { shape : shape; leapfrog_fit : tolerance_result; rk4_fit : tolerance_result }

(** Measure both solvers at all tested step sizes and shapes for this horizon. *)
val kepler_work_study : kepler_work_cache -> horizon:horizon -> component_work_study

(** Reuse measured work, peaks and signed errors across the planner views. *)
val create_kepler_work_cache : unit -> kepler_work_cache

(** Choose the least work that meets the magnitude limit for each solver and
    shape. If no tested run meets it, report the closest tested run, with ties
    favoring less work. *)
val component_tolerance_plan :
  component_work_study -> component:position_component -> limit:float -> eccentricity_tolerance_sample array

type tolerance_breakpoint = { tolerance_km : float; run : component_work_sample }

(** The exact inclusive tolerance thresholds at which each solver's least
    tested work changes, in increasing order of tolerance. *)
val component_tolerance_curve :
  component_work_study -> shape:shape -> component:position_component -> tolerance_breakpoint array * tolerance_breakpoint array

type horizon_work_study
type horizon_outcome = Within_limits | Outside_tolerance | Above_work_cap
type horizon_fit = { run : component_work_sample; outcome : horizon_outcome }
type horizon_tolerance_sample = { horizon : horizon; leapfrog_horizon : horizon_fit; rk4_horizon : horizon_fit }
type tolerance_crossing = First_crossing of phase_sample | Within_tolerance | Unavailable

(** For an affordable run, find the first saved frame whose absolute error is
    strictly greater than the positive tolerance. *)
val horizon_crossing : component:position_component -> limit:float -> horizon_fit -> tolerance_crossing

type tolerance_excursion = { crossing : phase_sample; recovery : phase_sample option; interval_count : int }
type tolerance_exposure = { excursions : tolerance_excursion list; above_intervals : int }

(** Measure both limits on the selected-step run or its half-step counterpart. *)
val replay_tolerance_exposures : ?half_step:bool -> result -> component:position_component -> primary:float -> comparison:float ->
  tolerance_exposure * tolerance_exposure

type replay_step_above = Selected_step_above | Half_step_above
type tolerance_disagreement = { start_frame : int; end_frame : int; above : replay_step_above }

(** Compare exposures measured over the same saved intervals. Consecutive
    intervals with the same run above are grouped. End frames are exclusive. *)
val tolerance_disagreements : total_intervals:int -> tolerance_exposure -> tolerance_exposure -> tolerance_disagreement list

val disagreement_interval_count : tolerance_disagreement list -> int

type replay_disagreement_sample =
  { resolution : resolution; primary_intervals : int; comparison_intervals : int
  ; primary_both_above_intervals : int; comparison_both_above_intervals : int
  ; primary_both_within_intervals : int; comparison_both_within_intervals : int }

(** Count the intervals where adjacent step sizes disagree, both exceed, or both meet each limit.
    The sweep supplies four existing trajectories for three resolution pairs. *)
val replay_disagreement_sweep : sweep -> component:position_component -> primary:float -> comparison:float ->
  replay_disagreement_sample list

(** Each excursion starts at the first saved error above the tolerance and ends
    at the next sample within tolerance or the final saved frame. An excursion
    that begins at the final frame has zero duration. Unaffordable runs return [None]. *)
val horizon_exposure : component:position_component -> limit:float -> horizon_fit -> tolerance_exposure option

val kepler_horizon_study : kepler_work_cache -> shape:shape -> horizon_work_study

(** For 1, 4 and 8 orbits, choose each solver's least tested work within both
    limits. If the tolerance cannot be met within the cap, return the closest
    affordable run. If even the cheapest run exceeds the cap, return it. *)
val horizon_tolerance_plan :
  horizon_work_study -> component:position_component -> limit:float -> force_limit:int64 -> horizon_tolerance_sample array

type exposure_fit = { exposure_run : component_work_sample; exposure : tolerance_exposure option }
type eccentricity_exposure_sample = { shape : shape; leapfrog_exposure : exposure_fit; rk4_exposure : exposure_fit }

(** Select the same runs as the horizon planner for one fixed run length. *)
val exposure_by_eccentricity : kepler_work_cache -> horizon:horizon -> component:position_component -> limit:float ->
  force_limit:int64 -> eccentricity_exposure_sample array

val exposure_percent : horizon:horizon -> tolerance_exposure -> float

(** Open the first crossing when present, or the component's peak. *)
val exposure_replay : component:position_component -> component_work_sample -> tolerance_exposure -> phase_sample

type exposure_breakpoint = { work_run : component_work_sample; work_exposure : tolerance_exposure }

(** For each solver, return the first affordable run and each subsequent
    change in the planner's choice at its exact, inclusive evaluation count. *)
val exposure_by_force_cap : kepler_work_cache -> shape:shape -> horizon:horizon -> component:position_component ->
  limit:float -> exposure_breakpoint array * exposure_breakpoint array

type share_work_study
type share_fit = { chosen : exposure_breakpoint; meets_share : bool }
type eccentricity_share_sample = { shape : shape; leapfrog_share : share_fit; rk4_share : share_fit }

(** Measure the sampled share above the tolerance at every tested resolution. *)
val share_work_study : kepler_work_cache -> horizon:horizon -> component:position_component -> limit:float -> share_work_study

(** Choose the least work meeting the inclusive maximum, or the smallest
    measured share with ties favoring less work. *)
val share_target_plan : share_work_study -> maximum:float -> eccentricity_share_sample array

type share_horizon_study
type share_horizon_outcome = Within_share_limits | Outside_share_target | Above_share_work_cap
type share_horizon_fit = { share_choice : exposure_breakpoint; share_outcome : share_horizon_outcome }
type share_horizon_sample =
  { share_length : horizon; leapfrog_share_horizon : share_horizon_fit; rk4_share_horizon : share_horizon_fit }

val share_horizon_outcome_key : share_horizon_outcome -> string
val share_horizon_study : kepler_work_cache -> shape:shape -> component:position_component -> limit:float -> share_horizon_study
val share_horizon_studies : kepler_work_cache -> component:position_component -> limit:float -> (shape * share_horizon_study) array

(** The cheapest run offering each new minimum sampled share as the cap rises. *)
val share_cap_curve : share_horizon_study -> horizon:horizon -> exposure_breakpoint array * exposure_breakpoint array

(** The same frontier ordered by increasing share, with the least attainable target first. *)
val share_work_thresholds :
  exposure_breakpoint array * exposure_breakpoint array -> exposure_breakpoint array * exposure_breakpoint array

(** Select the cheapest fit on a frontier in increasing share order. *)
val required_work_at_target : exposure_breakpoint array -> horizon:horizon -> maximum:float -> exposure_breakpoint option

type share_work_comparison =
  { baseline_run : exposure_breakpoint option; stricter_run : exposure_breakpoint option; additional_evaluations : int option }

(** Return the cap minus the stricter fit's work when both values are available. *)
val stricter_work_cap_margin : force_cap:int64 option -> share_work_comparison -> int64 option

type share_cost_filter = All_results | Stricter_within_cap | Stricter_over_cap | Stricter_missing

(** Match one solver result in a cap filter. Equality counts as within the cap. *)
val share_cost_matches : filter:share_cost_filter -> force_cap:int64 option -> share_work_comparison -> bool

(** Compare the two inclusive targets without applying the current cap. *)
val compare_share_work :
  exposure_breakpoint array * exposure_breakpoint array -> horizon:horizon -> share_target_pair ->
  share_work_comparison * share_work_comparison

type eccentricity_share_cost = { shape : shape; leapfrog_cost : share_work_comparison; rk4_cost : share_work_comparison }

(** Compare the same pair at each eccentricity under the chosen run length. *)
val compare_share_work_by_eccentricity :
  (shape * share_horizon_study) array -> horizon:horizon -> share_target_pair -> eccentricity_share_cost array

(** Group share costs by run length, with all eccentricities for each length. *)
val compare_share_work_by_length :
  (shape * share_horizon_study) array -> share_target_pair -> (horizon * eccentricity_share_cost array) array

type share_cost_cap_counts = { within_cap : int; over_cap : int; missing_fits : int }

(** Count stricter outcomes for Leapfrog and RK4 across the supplied grid. With no cap, only missing fits are counted. *)
val summarize_share_cost_caps :
  force_cap:int64 option -> (horizon * eccentricity_share_cost array) array -> share_cost_cap_counts * share_cost_cap_counts

type share_cost_cap_status = Within_cap of int | Over_cap of int | No_tested_fit

type share_cost_cap_change =
  { change_horizon : horizon; change_shape : shape; change_solver : solver
  ; primary_status : share_cost_cap_status; comparison_status : share_cost_cap_status }

(** Compare cap statuses for matching run lengths and shapes in primary grid order. *)
val compare_share_cost_cap_changes :
  force_cap:int64 ->
  primary:(horizon * eccentricity_share_cost array) array ->
  comparison:(horizon * eccentricity_share_cost array) array -> share_cost_cap_change list

type share_cost_cap_step = { cap_evaluations : int; leapfrog_within : int; rk4_within : int }

(** Return the inclusive counts at each distinct stricter fit cost, in ascending cap order. *)
val share_cost_cap_steps : (horizon * eccentricity_share_cost array) array -> share_cost_cap_step array

(** Count available stricter fits at an inclusive work cap using the ordered steps. *)
val share_cost_cap_total_at : force_cap:int64 -> share_cost_cap_step array -> int

type share_cost_ranking = Added_evaluations | Percentage_increase
type share_cost_increase = { extra_evaluations : int; baseline_evaluations : int }

val share_cost_increase : share_work_comparison -> share_cost_increase option
val share_cost_percent : share_cost_increase -> float

type share_cost_summary =
  { largest_increase : share_cost_increase option
  ; largest_cases : ((horizon * shape) * share_cost_increase) list
  ; baseline_only : (horizon * shape) list; neither_fits : (horizon * shape) list }

(** Summarize both solvers, retaining positive ties under the chosen ranking. *)
val summarize_share_costs :
  ?rank_by:share_cost_ranking -> (horizon * eccentricity_share_cost array) array -> share_cost_summary * share_cost_summary

type share_horizon_requirement = { required_length : horizon; leapfrog_required : share_fit; rk4_required : share_fit }

(** Find the minimum required work at each tested length, or the closest tested share. *)
val share_horizon_requirements : share_horizon_study -> maximum:float -> share_horizon_requirement array

(** Compute the required work at every eccentricity and run length. *)
val share_requirements_by_eccentricity :
  (shape * share_horizon_study) array -> maximum:float -> (shape * share_horizon_requirement array) array

(** Choose the least affordable work meeting the share at each tested length.
    If none fits, use the smallest affordable share or the cheapest run above the cap. *)
val share_horizon_plan : share_horizon_study -> maximum:float -> force_limit:int64 -> share_horizon_sample array
val longest_share_horizon : share_horizon_sample array -> solver -> horizon option

type longest_share_fit = { fit_length : horizon; fit_choice : exposure_breakpoint }
type share_horizon_breakpoint = { minimum_percent : float; qualified : longest_share_fit }

(** Exact inclusive share thresholds where each solver's longest fit changes. *)
val share_horizon_curve : share_horizon_study -> force_limit:int64 -> share_horizon_breakpoint array * share_horizon_breakpoint array

type eccentricity_share_horizon_sample =
  { shape : shape; leapfrog_longest_share : longest_share_fit option; rk4_longest_share : longest_share_fit option }

(** Keep each longest qualifying decision and its least tested work. *)
val longest_share_by_eccentricity : (shape * share_horizon_sample array) array -> eccentricity_share_horizon_sample array

type longest_horizon_fit = { fit_horizon : horizon; fit_run : component_work_sample }
type eccentricity_horizon_sample =
  { shape : shape; leapfrog_longest : longest_horizon_fit option; rk4_longest : longest_horizon_fit option }

val longest_fitting_horizon : horizon_tolerance_sample array -> solver -> longest_horizon_fit option

(** The longest tested run within both limits, and its least tested work,
    for each solver at all four supported eccentricities. *)
val horizon_plan_by_eccentricity :
  kepler_work_cache -> component:position_component -> limit:float -> force_limit:int64 -> eccentricity_horizon_sample array
val meters_per_second : float -> float

type turnaround_sample = { turn_frame : int; coarse_end : return_sample; fine_end : return_sample }

(** Final return states and errors at eight evenly spaced turnarounds through
    the forward horizon. Each return uses the original integration grid. *)
val turnaround_sweep : sweep -> resolution -> turnaround_sample array

(** Position error is in AU, and energy drift is a percentage. The observed
    order compares the selected peak with the preceding resolution's peak. *)
val convergence : ?objective:objective -> sweep -> convergence_sample array

val meets_budget : budget_km:float -> convergence_sample -> bool

(** The first tested resolution in the convergence sweep whose measured peak
    error is at most the positive budget in kilometers. *)
val resolution_within_budget : budget_km:float -> convergence_sample array -> convergence_sample option

type work_sample = { solver : solver; steps : int; evaluations : int; peak_error : float; objective_peak : float }
type force_plan = { leapfrog : work_sample option; rk4 : work_sample option; best : work_sample option }

(** Choose among runs whose total force evaluations are at most the limit.
    The sweeps come from [solver_sweeps]. Rank by the objective's measured
    peak, then by evaluation count if the peaks are equal. *)
val force_plan : ?objective:objective -> limit:int64 -> sweep * sweep -> force_plan
