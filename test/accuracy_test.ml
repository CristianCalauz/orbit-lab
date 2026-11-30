open Orbit

let require condition message = if not condition then failwith message
let near tolerance first second = abs_float (first -. second) <= tolerance
let peak (run : Accuracy.run) = run.readings.(run.peak_frame).error

let () =
  let shapes = [ Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity ] in
  let resolutions = [ Accuracy.Steps_120; Steps_240; Steps_480 ] in
  List.iter (fun shape ->
    let e = Accuracy.eccentricity shape in
    List.iter (fun resolution ->
      let setup : Accuracy.setup = { shape; resolution; frame = Some Accuracy.intervals } in
      require (Accuracy.from_query (Accuracy.query setup) = Some setup)
        "accuracy links should round-trip all presets and their saved frame";
      let result = Accuracy.compare setup in
      let last = Accuracy.intervals in
      let start = result.reference.(0) and far = result.reference.(last / 2) in
      require (near 1e-12 start.x (1. -. e) && near 1e-12 far.x (-1. -. e)
               && near 1e-12 far.y 0. && result.reference.(last) = start)
        "the reference should reach both apsides and close after one orbit";
      List.iter (fun (run : Accuracy.run) ->
        require (Array.length run.readings = last + 1 && run.readings.(0).error < 1e-12
                 && Float.is_finite run.peak_energy_drift && run.peak_energy_drift >= 0.
                 && Array.for_all (fun (reading : Accuracy.reading) ->
                     Float.is_finite reading.error && reading.error <= peak run) run.readings)
          "each run should start at the reference and report its largest finite sampled error")
        [ result.coarse; result.fine ];
      require (peak result.fine < peak result.coarse)
        "halving the step should reduce peak error in these experiments") resolutions) shapes;
  let tested = Accuracy.compare Accuracy.default in
  let refined = Accuracy.compare { Accuracy.default with resolution = Steps_240 } in
  require (tested.fine = refined.coarse && near 0.2 (peak tested.coarse /. peak tested.fine) 4.)
    "the same step size should give the same result and exhibit second-order convergence";
  require (Accuracy.from_query "?accuracy=orbit-v1&eccentricity=1&steps=0&frame=121" = Some Accuracy.default
           && Accuracy.from_query "?accuracy=unknown" = None)
    "invalid settings should fall back to the experiment defaults"
