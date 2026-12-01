type t = { filename : string; contents : string }

(** Export a frame with a type key for each matching body. Positions and
    velocities use the simulation frame and the solver's AU-based units. *)
val snapshot : system:Scenario.system -> preset:Scenario.preset -> frame:int -> time:float -> (string * Physics.body) list -> t
