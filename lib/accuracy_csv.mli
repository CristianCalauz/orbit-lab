(** Export the computed replay for this setup. Each frame contains the selected
    resolution followed by its half-step run. The setup query saves the display
    options and playhead. Unavailable orbit elements leave their fields empty. *)
val render : Accuracy.setup -> Accuracy.result -> string
