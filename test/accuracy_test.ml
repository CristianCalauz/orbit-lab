open Orbit

let require condition message = if not condition then failwith message
let near tolerance first second = abs_float (first -. second) <= tolerance
let peak = Accuracy.peak_error

let () =
  let shapes = [ Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity ] in
  let resolutions = [ Accuracy.Steps_120; Steps_240; Steps_480 ] in
  let one_orbit = Accuracy.intervals Accuracy.One_orbit in
  List.iter (fun shape ->
    let e = Accuracy.eccentricity shape in
    let sweep = Accuracy.sweep shape in
    let rows = Accuracy.convergence sweep in
    require (Array.map (fun (row : Accuracy.convergence_sample) -> row.steps) rows = [| 120; 240; 480; 960 |]
             && rows.(0).observed_order = None)
      "the sweep should use the four doubling resolutions in order";
    List.iteri (fun index resolution ->
      let setup = { Accuracy.default with shape; resolution; frame = Some one_orbit } in
      require (Accuracy.from_query (Accuracy.query setup) = Some setup)
        "accuracy links should round-trip all presets and their saved frame";
      let result = Accuracy.compare setup in
      require (Accuracy.comparison sweep resolution = result && rows.(index).peak_error = peak result.coarse
               && rows.(index + 1).peak_error = peak result.fine)
        "the sweep should use the same trajectories and peaks as the existing pair";
      let last = one_orbit in
      let start = result.reference.(0) and far = result.reference.(last / 2) in
      require (near 1e-12 start.x (1. -. e) && near 1e-12 far.x (-1. -. e)
               && near 1e-12 far.y 0. && result.reference.(last) = start)
        "the reference should reach both apsides and close after one orbit";
      List.iter (fun (run : Accuracy.run) ->
        require (Array.length run.readings = last + 1 && run.readings.(0).error < 1e-12
                 && Float.is_finite run.peak_energy_drift && run.peak_energy_drift >= 0.
                 && Array.for_all (fun (reading : Accuracy.reading) ->
                     Float.is_finite reading.error && reading.error <= peak run
                     && near 1e-12 (Float.hypot reading.radial_error reading.transverse_error) reading.error) run.readings)
          "each run should start at the reference and report its largest finite sampled error";
        let initial = run.readings.(0) in
        require (near 1e-12 (Option.get initial.semimajor_error) 0.
                 && near 1e-12 (Option.get initial.eccentricity_error) 0.)
          "the fitted initial size and eccentricity should agree with the reference";
        Array.iter (fun (reading : Accuracy.reading) ->
          let axis = Accuracy.reference_semimajor_axis +. Option.get reading.semimajor_error in
          let eccentricity = e +. Option.get reading.eccentricity_error in
          require (eccentricity >= 0. && eccentricity < 1.
                   && near 1e-10 (axis *. (1. -. eccentricity *. eccentricity)) (1. -. e *. e))
            "the fitted ellipse should recover the conserved angular momentum") run.readings)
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
  let low_e = Accuracy.convergence (Accuracy.sweep Eccentric)
  and high_e = Accuracy.convergence (Accuracy.sweep High_eccentricity) in
  let recommend samples budget_km =
    Accuracy.resolution_within_budget ~budget_km samples
    |> Option.map (fun (sample : Accuracy.convergence_sample) -> sample.steps) in
  require (recommend low_e 25_000_000. = Some 240 && recommend high_e 25_000_000. = Some 960
           && recommend high_e 1_000_000. = None && recommend high_e 1e12 = Some 120)
    "the planner should choose the fewest measured steps within budget or show no qualifying run";
  let exact = Materials.kilometers low_e.(1).peak_error in
  require (recommend low_e exact = Some 240 && recommend low_e (exact -. 1.) = Some 480
           && recommend low_e infinity = None)
    "the planner should accept an equal peak and reject invalid budgets";
  let short = Accuracy.sweep Eccentric in
  List.iter (fun horizon ->
    let count = Accuracy.orbits horizon in
    let last = Accuracy.intervals horizon in
    let long = Accuracy.sweep ~horizon Eccentric in
    let setup = { Accuracy.default with horizon; frame = Some last; budget_km = Some 25_000_000. } in
    require (last = count * one_orbit && near 1e-12 (Accuracy.time last) (float_of_int count *. Accuracy.period)
             && Accuracy.from_query (Accuracy.query setup) = Some setup)
      "a longer bookmark should keep its elapsed time, step budget, and last valid frame";
    List.iter (fun resolution ->
      let first = Accuracy.comparison short resolution and extended = Accuracy.comparison long resolution in
      require (extended = Accuracy.compare { setup with resolution }
               && Array.length extended.reference = last + 1
               && Array.for_all Fun.id (Array.mapi (fun frame position ->
                 position = first.reference.(frame mod one_orbit)) extended.reference))
        "the exact reference should repeat at the same pace over the extended run";
      List.iter (fun ((prefix : Accuracy.run), (run : Accuracy.run)) ->
        require (Array.length run.readings = last + 1
                 && Array.sub run.readings 0 (one_orbit + 1) = prefix.readings
                 && peak run >= peak prefix && run.peak_energy_drift >= prefix.peak_energy_drift)
          "extending the horizon should preserve the original readings and include later peaks")
        [ first.coarse, extended.coarse; first.fine, extended.fine ]) resolutions)
    [ Four_orbits; Eight_orbits ];
  let long_e = Accuracy.convergence (Accuracy.sweep ~horizon:Eight_orbits Eccentric) in
  require (recommend long_e 25_000_000. = Some 960)
    "the same error budget should account for the longer measurement horizon";
  let extended =
    { Accuracy.default with horizon = Eight_orbits; resolution = Steps_480
    ; budget_km = Some 25_000_000.; frame = Some 960 } in
  let comparison = Accuracy.compare extended in
  let reference = comparison.reference.(960) in
  let end_reading = comparison.coarse.readings.(960) in
  let offset = Physics.subtract end_reading.position reference in
  require (near 1e-12 end_reading.radial_error offset.x
           && near 1e-12 end_reading.transverse_error offset.y
           && end_reading.radial_error < 0. && end_reading.transverse_error < 0.)
    "at the periapsis on the positive x axis, inward and behind should be negative";
  List.iter (fun metric ->
    let setup = { extended with metric } in
    require (Accuracy.from_query (Accuracy.query setup) = Some setup
             && Accuracy.compare setup = comparison)
      "each shared error view should reproduce the same trajectories";
    List.iter (fun (run : Accuracy.run) ->
      let peak_frame = Accuracy.error_peak_frame metric run in
      let peak = Option.get (Accuracy.peak_magnitude metric run) in
      let magnitude reading = Option.map abs_float (Accuracy.error_value metric reading) in
      require (magnitude run.readings.(peak_frame) = Some peak
               && Array.for_all (fun reading -> Option.fold ~none:true ~some:(fun value -> value <= peak) (magnitude reading)) run.readings)
        "the peak frame should select the largest available magnitude over the run")
      [ comparison.coarse; comparison.fine ]) [ Radial; Transverse; Semimajor_axis; Eccentricity ];
  List.iter (fun budget ->
    let setup = { Accuracy.default with budget_km = Some budget; frame = Some 60 } in
    require (Accuracy.from_query (Accuracy.query setup) = Some setup
             && Accuracy.budget_of_key (Accuracy.budget_key budget) = Some budget)
      "a shared plan should preserve its positive finite budget without rounding")
    [ 25_000_000.; 0.1234567890123456; 1e20 ];
  List.iter (fun value ->
    require (Accuracy.budget_of_key value = None
             && Accuracy.from_query ("?accuracy=orbit-v1&budgetKm=" ^ value) = Some Accuracy.default)
      "empty, nonpositive, and nonfinite budgets should leave the planner blank")
    [ ""; "-0.1"; "0"; "NaN"; "1e999"; "oops" ];
  require (Accuracy.from_query "?accuracy=orbit-v1&eccentricity=1&steps=0&frame=121" = Some Accuracy.default
           && Accuracy.from_query "?accuracy=unknown" = None
           && Accuracy.from_query "?accuracy=orbit-v1&component=unknown" = Some Accuracy.default
           && Accuracy.from_query "?accuracy=orbit-v1&component=radial&element=unknown"
              = Some { Accuracy.default with metric = Radial }
           && Accuracy.from_query "?accuracy=orbit-v1&orbits=9&frame=960" = Some Accuracy.default
           && Accuracy.from_query "?accuracy=orbit-v1&orbits=4&frame=481"
              = Some { Accuracy.default with horizon = Four_orbits })
    "invalid settings should fall back to the experiment defaults"
