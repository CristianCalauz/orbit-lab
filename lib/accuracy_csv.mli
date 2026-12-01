(** Export the computed replay for this setup. Each frame contains the selected
    resolution followed by its half-step run. The setup query saves the display
    options and playhead. Unavailable orbit elements leave their fields empty. *)
val render : Accuracy.setup -> Accuracy.result -> string

(** Export paired forward and return states from the same replay at each
    return frame. Restored velocities are expressed in the forward direction.
    The growth view adds the signed rate and matched Kepler reference angle. *)
val render_retrace : Accuracy.setup -> Accuracy.result -> Accuracy.retrace -> string

(** Export final round-trip errors at each sampled turnaround and step size.
    Each setup query opens the corresponding return endpoint. *)
val render_turnaround_sweep : Accuracy.setup -> Accuracy.turnaround_sample array -> string

(** Export both solvers' peak rates per matched orbit, or their one-way Kepler
    position errors with [forward]. *)
val render_matched_phase : ?forward:bool -> Accuracy.setup -> (Accuracy.phase_work_run * Accuracy.phase_work_run) -> string

(** Export the selected component's peak for both solvers at each eccentricity. *)
val render_eccentricity_sweep : Accuracy.setup -> Accuracy.kepler_eccentricity_sample array -> string

(** Export each least-work fit or closest tested result and its replay link. *)
val render_component_tolerance :
  Accuracy.setup -> limit:float -> Accuracy.eccentricity_tolerance_sample array -> string

(** Export the exact least-work thresholds for both solvers and linked peaks. *)
val render_tolerance_curve :
  Accuracy.setup -> (Accuracy.tolerance_breakpoint array * Accuracy.tolerance_breakpoint array) -> string

(** Export the least-work fit or the applicable fallback for each horizon and solver. *)
val render_horizon_tolerance :
  Accuracy.setup -> limit:float -> force_limit:int64 -> Accuracy.horizon_tolerance_sample array -> string

(** Export every shape's longest fits and explicit no-fit results. *)
val render_longest_horizons :
  Accuracy.setup -> limit:float -> force_limit:int64 -> Accuracy.eccentricity_horizon_sample array -> string

(** Export the first saved tolerance crossing for each affordable planner run. *)
val render_horizon_crossings :
  Accuracy.setup -> limit:float -> force_limit:int64 -> Accuracy.horizon_tolerance_sample array -> string

(** Export each excursion, its run-wide total and the entry and recovery replays. *)
val render_horizon_excursions :
  Accuracy.setup -> limit:float -> force_limit:int64 -> Accuracy.horizon_tolerance_sample array -> string

(** Export one measured share or above-cap result for each shape and solver. *)
val render_eccentricity_exposure :
  Accuracy.setup -> limit:float -> force_limit:int64 -> Accuracy.eccentricity_exposure_sample array -> string

(** Export each work-cap breakpoint with the replay that applies that cap. *)
val render_force_exposure :
  Accuracy.setup -> limit:float -> Accuracy.exposure_breakpoint array * Accuracy.exposure_breakpoint array -> string

(** Export the chosen run for each solver and eccentricity and its share target. *)
val render_share_target :
  Accuracy.setup -> limit:float -> maximum:float -> Accuracy.eccentricity_share_sample array -> string

(** Export both solvers' decisions and replay links for the tested lengths. *)
val render_share_horizons :
  Accuracy.setup -> limit:float -> maximum:float -> Accuracy.share_horizon_sample array -> string

(** Export each longest fit or the missing fit under the three shared limits. *)
val render_longest_share_horizons :
  Accuracy.setup -> limit:float -> maximum:float -> Accuracy.eccentricity_share_horizon_sample array -> string

(** Export each exact target where the longest tested fit changes. *)
val render_share_horizon_curve :
  Accuracy.setup -> limit:float -> Accuracy.share_horizon_breakpoint array * Accuracy.share_horizon_breakpoint array -> string

(** Export the exact cap and share at each measurable improvement. *)
val render_share_cap_curve :
  ?by_target:bool -> Accuracy.setup -> limit:float -> Accuracy.exposure_breakpoint array * Accuracy.exposure_breakpoint array -> string

(** Export the required work and exact replay for each tested length and solver. *)
val render_share_horizon_requirements :
  Accuracy.setup -> limit:float -> maximum:float -> Accuracy.share_horizon_requirement array -> string

(** Export the required work and exact replay for all tested shapes and lengths. *)
val render_share_requirements_by_eccentricity :
  Accuracy.setup -> limit:float -> maximum:float -> (Accuracy.shape * Accuracy.share_horizon_requirement array) array -> string

val share_cost_fragment : string
val share_cost_sweep_fragment : string
val share_cost_length_fragment : string
val share_cost_cap_curve_fragment : string
val share_cost_cap_changes_fragment : string
val replay_crossings_fragment : string
val replay_solver_comparison_fragment : string
val replay_half_step_key : string
val replay_half_step_suffix : bool -> string
val share_cost_compare_tolerance_key : string
val share_cost_compare_tolerance_suffix : float option -> string

(** Export both tolerances on each displayed trajectory, with links to each crossing and return. *)
val render_replay_crossings :
  ?half_step:(Accuracy.tolerance_exposure * Accuracy.tolerance_exposure) ->
  Accuracy.setup -> primary:float -> comparison:float -> Accuracy.tolerance_exposure * Accuracy.tolerance_exposure -> string

(** Export every disagreement for both tolerance tracks, with links to the inclusive
    start and exclusive end frames. *)
val render_replay_disagreements :
  Accuracy.setup -> primary:float -> comparison:float ->
  Accuracy.tolerance_disagreement list * Accuracy.tolerance_disagreement list -> string

(** Export the resolution comparison with both tolerance counts, work costs,
    cap status, and a setup link for each pair. *)
val render_replay_resolution_comparison :
  Accuracy.setup -> primary:float -> comparison:float -> Accuracy.replay_disagreement_sample list -> string

(** Export the resolution rows for both solvers with their shared cap, links
    that reopen the solver comparison, and counts when both runs exceed each limit. *)
val render_replay_solver_comparison :
  Accuracy.setup -> primary:float -> comparison:float ->
  (Accuracy.solver * Accuracy.replay_disagreement_sample list) list -> string

(** Export both comparisons, measured intervals and feasible replay links. *)
val render_share_work_comparison :
  Accuracy.setup -> limit:float -> Accuracy.share_target_pair ->
  Accuracy.share_work_comparison * Accuracy.share_work_comparison -> string

(** Export both solvers' comparisons for every eccentricity. *)
val render_share_work_cost_sweep :
  Accuracy.setup -> limit:float -> Accuracy.share_target_pair -> Accuracy.eccentricity_share_cost array -> string

(** Export both solvers' comparisons and links across the selected shape's run lengths. *)
val render_share_work_cost_lengths :
  Accuracy.setup -> limit:float -> Accuracy.share_target_pair ->
  (Accuracy.horizon * Accuracy.eccentricity_share_cost) array -> string

(** Export every measured comparison and replay in run-length, eccentricity and solver order.
    A supplied cap adds stricter fit margins and is restored by the replay links. *)
val render_share_work_cost_grid :
  ?force_cap:int64 -> Accuracy.setup -> limit:float -> Accuracy.share_target_pair ->
  (Accuracy.horizon * Accuracy.eccentricity_share_cost array) array -> string

(** Export the selected solver cells and restore the visible view and its comparison cap. *)
val render_visible_share_work_costs :
  Accuracy.setup -> limit:float -> view_suffix:string -> Accuracy.share_target_pair ->
  (Accuracy.horizon * Accuracy.shape * Accuracy.share_work_comparison option * Accuracy.share_work_comparison option) array ->
  string

(** Export the ordered cap thresholds and counts, with links that apply each threshold to the current comparison. *)
val render_share_cost_cap_thresholds :
  ?compare_tolerance:float -> Accuracy.setup -> limit:float -> case_count:int ->
  Accuracy.share_target_pair -> Accuracy.share_cost_cap_step array -> string

(** Export changed cases with the fitted work at each tolerance and their comparison setup links. *)
val render_share_cost_cap_changes :
  Accuracy.setup -> limit:float -> compare_tolerance:float -> force_cap:int64 ->
  Accuracy.share_target_pair -> Accuracy.share_cost_cap_change list -> string
