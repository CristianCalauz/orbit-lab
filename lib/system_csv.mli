type t = { filename : string; contents : string }

type row =
  { kind : string
  ; body : Physics.body
  ; remnant_inventory : Materials.inventory option
  }

(** Export a frame in the solver's AU-based units with each body's type and
    composition. Mass fractions include the unknown part of each massive body. *)
val snapshot : system:Scenario.system -> preset:Scenario.preset -> frame:int -> time:float -> row list -> t

(** Export samples every 0.05 body radii from 1 to 4 at the given magnetic
    latitude, marking the probe's distance. Invalid readings leave the field
    and inclination cells empty. Bodies without a dipole have no profile. *)
val field_profile :
  system:Scenario.system -> preset:Scenario.preset -> frame:int -> time:float ->
  probe_radius_ratio:float -> latitude_degrees:float -> Physics.body -> t option

(** Export the same columns at each integer latitude from -90 to 90, using
    the probe's distance and marking its latitude. *)
val field_latitude_profile :
  system:Scenario.system -> preset:Scenario.preset -> frame:int -> time:float ->
  probe_radius_ratio:float -> latitude_degrees:float -> Physics.body -> t option

(** Export both sweep strengths and their ratio at every integer latitude.
    Unavailable readings and ratios leave only their own cells empty. *)
val field_latitude_comparison :
  pinned_radius_ratio:float -> system:Scenario.system -> preset:Scenario.preset -> frame:int -> time:float ->
  probe_radius_ratio:float -> latitude_degrees:float -> Physics.body -> t option
