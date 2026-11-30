open Orbit

let require condition message = if not condition then failwith message
let near tolerance first second = abs_float (first -. second) <= tolerance
let peak = Accuracy.peak_error

let () =
  let shapes = [ Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity ] in
  let resolutions = [ Accuracy.Steps_120; Steps_240; Steps_480 ] in
  List.iter (fun shape ->
    let e = Accuracy.eccentricity shape in
    let sweep = Accuracy.sweep shape in
    let rows = Accuracy.convergence sweep in
    require (Array.map (fun (row : Accuracy.convergence_sample) -> row.steps) rows = [| 120; 240; 480; 960 |]
             && rows.(0).observed_order = None)
      "the sweep should use the four doubling resolutions in order";
    List.iteri (fun index resolution ->
      let setup : Accuracy.setup = { shape; resolution; frame = Some Accuracy.intervals } in
      require (Accuracy.from_query (Accuracy.query setup) = Some setup)
        "accuracy links should round-trip all presets and their saved frame";
      let result = Accuracy.compare setup in
      require (Accuracy.comparison sweep resolution = result && rows.(index).peak_error = peak result.coarse
               && rows.(index + 1).peak_error = peak result.fine)
        "the sweep should use the same trajectories and peaks as the existing pair";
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
        "halving the step should reduce peak error in these experiments";
      let order = Option.get rows.(index + 1).observed_order in
      require (near 1e-12 (2. ** order) (peak result.coarse /. peak result.fine))
        "the observed order should reproduce the measured error ratio";
      if shape = Eccentric then
        require (near 0.05 order 2.) "the default ellipse should be close to second order at every resolution") resolutions) shapes;
  let tested = Accuracy.compare Accuracy.default in
  let refined = Accuracy.compare { Accuracy.default with resolution = Steps_240 } in
  require (tested.fine = refined.coarse && near 0.2 (peak tested.coarse /. peak tested.fine) 4.)
    "the same step size should give the same result and exhibit second-order convergence";
  require (Accuracy.from_query "?accuracy=orbit-v1&eccentricity=1&steps=0&frame=121" = Some Accuracy.default
           && Accuracy.from_query "?accuracy=unknown" = None)
    "invalid settings should fall back to the experiment defaults"
