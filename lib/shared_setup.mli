type rotation = Default | Off | Pair of int * int

type magnetic_probe =
  { distance_radii : float
  ; latitude_degrees : int
  ; left : bool
  ; pinned_distance_radii : float option
  ; latitude_profile_open : bool
  }

type tidal_telemetry =
  { reference_id : int
  ; pinned_frame : int option
  ; roche_open : bool
  }

type tidal_locking =
  { reference_id : int
  ; response_seconds : float
  ; forecast_step : int
  ; preview_span : int
  ; reduction_percent : float
  ; comparison_seconds : float option
  ; heat_target_percent : float option
  ; heat_interval : Tides.heat_interval option
  ; heating_open : bool
  ; curves_open : bool
  }

type t =
  { preset : Scenario.preset
  ; system : Scenario.system
  ; collision : Physics.collision_rule
  ; maneuvers : Physics.maneuver list
  ; selected : int
  ; frame : int option
  ; rotation : rotation
  ; magnetic_probe : magnetic_probe
  ; tidal_telemetry : tidal_telemetry option
  ; tidal_locking : tidal_locking option
  }

val default_magnetic_probe : magnetic_probe
val max_bytes : int
val encode : compact:bool -> t -> string
val decode : string -> (t, string) result
