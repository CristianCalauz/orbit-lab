type preset = Solar | Solar_system | Binary | Encounter | Composition_demo | Moon_demo | Tidal_demo | Tidal_lock_demo | Belt_demo | Large_belt | Impact_demo | Fragmentation_demo | Interior_demo | Eccentric_demo | Lagrange_demo | Flyby_demo
type kind = Star | Planet | Moon | Asteroid | Tracer

type system =
  { bodies : Physics.body array
  ; recipes : (int * Materials.recipe) list
  ; elemental_references : (int * Materials.elemental_reference) list
  ; magnetism : (int * Magnetism.settings) list
  ; kinds : (int * kind) list
  }

type timeline = { duration : float; intervals : int; max_step : float }

type size = Radius of float | Composition of Materials.recipe

type planet =
  { name : string
  ; kind : kind
  ; mass : float
  ; size : size
  ; parent : int
  ; distance : float
  ; phase : float
  ; spin_hours : float
  }

val presets : preset list
val key : preset -> string
val of_key : string -> preset option
val label : preset -> string
val description : preset -> string
val revision : preset -> int
val initial : preset -> system
val legacy_initial : preset -> system
val lagrange_baseline : system -> bool
val flyby_baseline : system -> bool
val timeline : preset -> system -> timeline
val kind : system -> int -> kind
val kind_label : kind -> string
val massive_limit : int
val tracer_limit : int
val can_add : system -> kind -> bool
val can_remove : system -> id:int -> bool
val valid_name : string -> bool
val valid_mass : float -> bool
val valid_radius : float -> bool
val valid_spin_hours : float -> bool
val solar_system_baseline : system -> bool
val mass_error : string
val radius_error : string
val spin_hours_error : string
val radius_of_size : mass:float -> size -> float
val orbit_primary : system -> parent:int -> radius:float -> distance:float -> phase:float -> (Physics.body, string) result
val add : ?shape:Orbit_shape.t -> ?magnetism:Magnetism.settings -> system -> planet -> (system, string) result

(** Edit a starting massive body. Spin uses radians per year and phase uses radians. *)
val set_body_properties :
  system -> id:int -> mass:float -> spin:float -> phase:float -> magnetism:Magnetism.settings -> size -> (system, string) result
val remove : system -> id:int -> system
