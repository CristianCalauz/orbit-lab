(** Export the current photometry result and saved experiment query.
    Rows are ordered by frame. Flux is relative to the unobscured star, and
    residuals use parts per million. A setup without photometry has no export. *)
val render : Transit.setup -> Photometry.result -> string option

(** Export the completed coverage trials for this setup at its current nominal
    level. Timing is in seconds relative to nominal midpoint and depth is in
    parts per million. Bounds are JSON arrays of [start, end] pairs inside CSV
    fields. A missing estimate leaves its field empty. *)
val render_coverage : Transit.setup -> Photometry.coverage_trial array -> string option
