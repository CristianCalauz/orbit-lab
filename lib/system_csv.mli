type t = { filename : string; contents : string }

type row =
  { kind : string
  ; body : Physics.body
  ; remnant_inventory : Materials.inventory option
  }

(** Export a frame in the solver's AU-based units with each body's type and
    composition. Mass fractions include the unknown part of each massive body. *)
val snapshot : system:Scenario.system -> preset:Scenario.preset -> frame:int -> time:float -> row list -> t
