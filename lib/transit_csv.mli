(** Export the current photometry result and saved experiment query.
    Rows are ordered by frame. Flux is relative to the unobscured star, and
    residuals use parts per million. A setup without photometry has no export. *)
val render : Transit.setup -> Photometry.result -> string option
