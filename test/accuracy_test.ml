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
      [ comparison.coarse; comparison.fine ])
    [ Radial; Transverse; Semimajor_axis; Eccentricity; Energy_change; Angular_momentum_change ];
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

let () =
  let setup =
    { Accuracy.default with shape = High_eccentricity; horizon = Four_orbits; metric = Semimajor_axis
    ; budget_km = Some 25_000_000.; frame = Some 272 } in
  let result = Accuracy.compare setup in
  let csv = Accuracy_csv.render setup result in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  let rows = 2 * (Accuracy.intervals setup.horizon + 1) in
  require (Array.length lines = rows + 2 && lines.(rows + 1) = ""
           && String.starts_with ~prefix:"frame,elapsed_days,steps_per_orbit," lines.(0)
           && String.ends_with ~suffix:",energy_drift_percent,setup_query\r" lines.(0))
    "the CSV should contain its header and exactly two data rows per saved frame";
  let fields row =
    let line = lines.(row + 1) in
    require (String.ends_with ~suffix:"\r" line) "every CSV row should end in CRLF";
    String.split_on_char ',' (String.sub line 0 (String.length line - 1)) in
  let km = Materials.kilometers in
  let query = ref "" in
  for row = 0 to rows - 1 do
    match fields row with
    | [ frame; elapsed; steps; rx; ry; x; y; vx; vy; distance; radial; transverse; axis; eccentricity; drift; quoted ] ->
      let index = row / 2 in
      let run, count = if row mod 2 = 0 then result.coarse, 120 else result.fine, 240 in
      let reading = run.readings.(index) and reference = result.reference.(index) in
      require (int_of_string frame = index && int_of_string steps = count
               && float_of_string elapsed = Accuracy.elapsed_days index
               && List.map float_of_string [ rx; ry; x; y; vx; vy; distance; radial; transverse; axis; eccentricity; drift ]
                  = [ reference.x; reference.y; reading.position.x; reading.position.y; reading.velocity.x; reading.velocity.y
                    ; km reading.error; km reading.radial_error; km reading.transverse_error
                    ; km (Option.get reading.semimajor_error); Option.get reading.eccentricity_error; reading.energy_drift_percent ])
        "exported samples should round-trip without rounding or misaligning either resolution";
      require (quoted = "\"" ^ Accuracy.query setup ^ "\"") "the query should capture the selected view and frame";
      query := String.sub quoted 1 (String.length quoted - 2)
    | _ -> failwith "each CSV sample should contain all sixteen fields"
  done;
  let restored = Option.get (Accuracy.from_query !query) in
  require (Accuracy_csv.render restored (Accuracy.compare restored) = csv)
    "the exported query should reproduce the file exactly";
  let readings = Array.copy result.coarse.readings in
  readings.(0) <- { readings.(0) with semimajor_error = None; eccentricity_error = None };
  let missing = { result with coarse = { result.coarse with readings } } in
  let first_row = List.nth (String.split_on_char '\n' (Accuracy_csv.render setup missing)) 1 in
  let fields = String.split_on_char ',' first_row in
  require (List.nth fields 12 = "" && List.nth fields 13 = "" && List.length fields = 16)
    "unavailable element fits should leave two empty cells without moving later fields"

let () =
  let setup = { Accuracy.default with solver = Rk4; horizon = Four_orbits; frame = Some 480 } in
  let work_view = { setup with axis = Force_evaluations } in
  let steps_link = "?accuracy=orbit-v1&eccentricity=0.6&steps=120&orbits=4&solver=rk4&frame=480" in
  let work_link = "?accuracy=orbit-v1&eccentricity=0.6&steps=120&orbits=4&solver=rk4&axis=force&frame=480" in
  require (Accuracy.query setup = steps_link && Accuracy.query work_view = work_link
           && Accuracy.from_query work_link = Some work_view
           && Accuracy.from_query (steps_link ^ "&axis=unknown") = Some setup)
    "work bookmarks should save their axis and preserve the meaning of old links";
  require (Accuracy.from_query (Accuracy.query setup) = Some setup
           && Accuracy.from_query "?accuracy=orbit-v1&solver=unknown" = Some Accuracy.default
           && Accuracy.solver_order Leapfrog = 2 && Accuracy.solver_order Rk4 = 4
           && Accuracy.force_evaluations Leapfrog Four_orbits 480 = 1921
           && Accuracy.force_evaluations Rk4 Four_orbits 120 = 1920)
    "RK4 links, order, and comparable force counts should use the chosen solver";
  let leapfrog, rk4 = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  let leapfrog_reference = Accuracy.comparison leapfrog setup.resolution in
  let runge_kutta = Accuracy.comparison rk4 setup.resolution in
  require (runge_kutta = Accuracy.compare setup && runge_kutta.reference = leapfrog_reference.reference
           && runge_kutta = Accuracy.compare work_view
           && leapfrog_reference = Accuracy.compare { setup with solver = Leapfrog }
           && runge_kutta.coarse.readings.(0) = leapfrog_reference.coarse.readings.(0)
           && runge_kutta.coarse.readings.(1) <> leapfrog_reference.coarse.readings.(1))
    "both solvers should use the same initial and reference states and produce distinct trajectories";
  let rows = Accuracy.convergence rk4 in
  let observed = Option.get rows.(3).observed_order in
  require (observed > 3.5 && observed < 5.5
           && rows.(3).peak_error < rows.(2).peak_error
           && rows.(2).peak_error < rows.(1).peak_error
           && rows.(1).peak_error < rows.(0).peak_error)
    "refining the eccentric RK4 replay should approach fourth-order convergence";
  List.iter (fun shape ->
    let short = Accuracy.sweep ~solver:Rk4 shape in
    let long = Accuracy.sweep ~solver:Rk4 ~horizon:Eight_orbits shape in
    List.iter (fun resolution ->
      let first = Accuracy.comparison short resolution and extended = Accuracy.comparison long resolution in
      List.iter (fun ((prefix : Accuracy.run), (run : Accuracy.run)) ->
        require (Array.length run.readings = 961 && Array.sub run.readings 0 121 = prefix.readings
                 && Array.for_all (fun (reading : Accuracy.reading) ->
                    Physics.norm reading.position > 0.005 && Float.is_finite reading.energy_drift_percent
                    && near 1e-12 reading.error (Float.hypot reading.radial_error reading.transverse_error)) run.readings)
          "the RK4 replay should remain collision-free, finite, and reproducible at every supported resolution")
        [ first.coarse, extended.coarse; first.fine, extended.fine ])
      [ Steps_120; Steps_240; Steps_480 ]) [ Circle; Mild_ellipse; Eccentric; High_eccentricity ]

let () =
  let setup =
    { Accuracy.default with axis = Force_evaluations; horizon = Four_orbits; budget_km = Some 1_000_000.
    ; force_budget = Some 1921L; frame = Some 480 } in
  let query = "?accuracy=orbit-v1&eccentricity=0.6&steps=120&orbits=4&axis=force&budgetKm=1000000&budgetForce=1921&frame=480" in
  require (Accuracy.query setup = query && Accuracy.from_query query = Some setup
           && Accuracy.force_budget_of_key " 001921 " = Some 1921L
           && Accuracy.force_budget_of_key "9223372036854775807" = Some Int64.max_int)
    "a bookmark should round-trip the exact force limit beside the position budget";
  List.iter (fun value ->
    require (Accuracy.force_budget_of_key value = None
             && Accuracy.from_query ("?accuracy=orbit-v1&budgetForce=" ^ value) = Some Accuracy.default)
      "empty, nonpositive, fractional and overflowed budgets should leave the force planner blank")
    [ ""; "0"; "-1"; "1.5"; "1e3"; "0xEF"; "1,921"; "9223372036854775808" ];
  let sweeps = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  let inputs = Option.map (fun (sample : Accuracy.work_sample) -> sample.steps, sample.evaluations) in
  let winner (plan : Accuracy.force_plan) = Option.map (fun (sample : Accuracy.work_sample) -> sample.solver) plan.best in
  let plan limit = Accuracy.force_plan ~limit sweeps in
  require ((plan 480L).best = None && inputs (plan 481L).leapfrog = Some (120, 481)
           && (plan 481L).rk4 = None && winner (plan 481L) = Some Leapfrog)
    "the cheapest work boundary should include leapfrog at exactly 481 evaluations";
  let below = plan 1920L and equal = plan 1921L in
  require (inputs below.leapfrog = Some (240, 961)
           && inputs equal.leapfrog = Some (480, 1921)
           && inputs equal.rk4 = Some (120, 1920) && winner equal = Some Rk4
           && inputs (plan Int64.max_int).best = Some (960, 15360))
    "the planner should compare each solver's most accurate qualifying samples, including exact ties to the cap";
  let eight_orbits = Accuracy.solver_sweeps ~horizon:Eight_orbits setup.shape in
  let long = Accuracy.force_plan ~limit:1921L eight_orbits in
  require (inputs long.leapfrog = Some (240, 1921) && long.rk4 = None && winner long = Some Leapfrog)
    "the force limit should apply over the entire selected horizon";
  let replay = Accuracy.compare { setup with solver = Rk4 } in
  require (Option.map (fun (sample : Accuracy.work_sample) -> sample.peak_error) equal.best = Some (peak replay.coarse)
           && Accuracy.compare { setup with solver = Rk4; force_budget = None } = replay)
    "the selected result should use the same trajectories and measured peak as the replay"

let () =
  let setup =
    { Accuracy.default with shape = Circle; horizon = Four_orbits; solver = Rk4; axis = Force_evaluations
    ; objective = Energy_drift; force_budget = Some 1921L; budget_km = Some 1_000_000.; frame = Some 480 } in
  let query = "?accuracy=orbit-v1&eccentricity=0&steps=120&orbits=4&solver=rk4&axis=force&objective=energy&budgetKm=1000000&budgetForce=1921&frame=480" in
  require (Accuracy.query setup = query && Accuracy.from_query query = Some setup
           && Accuracy.from_query "?accuracy=orbit-v1&objective=unknown" = Some Accuracy.default)
    "the objective should round-trip alongside both budgets and fall back for unknown values";
  let ((leapfrog, rk4) as sweeps) = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  let replay = Accuracy.compare setup in
  require (replay = Accuracy.compare { setup with objective = Position_error })
    "choosing energy should reuse the same numerical experiment";
  let energy = Accuracy.convergence ~objective:Energy_drift rk4 in
  let position = Accuracy.convergence rk4 in
  let peak_energy (run : Accuracy.run) =
    Array.fold_left (fun maximum (sample : Accuracy.reading) -> max maximum (abs_float sample.energy_drift_percent)) 0. run.readings in
  require (energy.(0).objective_peak = peak_energy replay.coarse
           && energy.(1).objective_peak = peak_energy replay.fine
           && near 1e-12 (2. ** Option.get energy.(1).observed_order) (energy.(0).objective_peak /. energy.(1).objective_peak))
    "the energy sweep should use the absolute sampled drift and its measured refinement ratio";
  let resolution rows = Accuracy.resolution_within_budget ~budget_km:1_000_000. rows
    |> Option.map (fun (sample : Accuracy.convergence_sample) -> sample.steps) in
  require (resolution position = resolution energy) "the kilometer budget should use position error under either objective";
  let position_best = Option.get (Accuracy.force_plan ~limit:1921L sweeps).best in
  let energy_best = Option.get (Accuracy.force_plan ~objective:Energy_drift ~limit:1921L sweeps).best in
  let leapfrog_match = Accuracy.comparison leapfrog Steps_480 in
  require (position_best.solver = Rk4 && position_best.steps = 120 && position_best.evaluations = 1920
           && energy_best.solver = Leapfrog && energy_best.steps = 480 && energy_best.evaluations = 1921
           && energy_best.objective_peak = peak_energy leapfrog_match.coarse)
    "at the same cap, the circular example should select different runs for position and energy";
  let replay_setup = { setup with metric = Energy_change; frame = Some 60 } in
  let replay_query = "?accuracy=orbit-v1&eccentricity=0&steps=120&orbits=4&solver=rk4&axis=force&objective=energy&diagnostic=energy&budgetKm=1000000&budgetForce=1921&frame=60" in
  require (Accuracy.query replay_setup = replay_query && Accuracy.from_query replay_query = Some replay_setup
           && Accuracy.compare replay_setup = replay
           && Accuracy.from_query "?accuracy=orbit-v1&diagnostic=unknown&component=radial"
              = Some { Accuracy.default with metric = Radial })
    "the energy replay view and sweep objective should round-trip independently without changing the trajectories";
  let value run frame = Option.get (Accuracy.error_value Energy_change run.Accuracy.readings.(frame)) in
  let rk4_peak = Accuracy.error_peak_frame Energy_change replay.coarse in
  let leapfrog_peak = Accuracy.error_peak_frame Energy_change leapfrog_match.coarse in
  require (value replay.coarse 0 = 0. && value leapfrog_match.coarse 0 = 0.
           && rk4_peak = 480 && value replay.coarse rk4_peak < 0.
           && leapfrog_peak < 480 && value leapfrog_match.coarse leapfrog_peak > 0.
           && abs_float (value leapfrog_match.coarse 480) < 0.01 *. value leapfrog_match.coarse leapfrog_peak)
    "the signed readout should distinguish an accumulated loss from a peak that nearly returns to zero";
  List.iter (fun (run : Accuracy.run) ->
    let frame = Accuracy.error_peak_frame Energy_change run in
    require (abs_float (value run frame) = run.peak_energy_drift && run.peak_energy_drift = peak_energy run)
      "the replay jump, original summary and absolute energy objective should agree")
    [ replay.coarse; replay.fine; leapfrog_match.coarse; leapfrog_match.fine ];
  let momentum_setup = { setup with metric = Angular_momentum_change } in
  let momentum_query = "?accuracy=orbit-v1&eccentricity=0&steps=120&orbits=4&solver=rk4&axis=force&objective=energy&diagnostic=angular-momentum&budgetKm=1000000&budgetForce=1921&frame=480" in
  require (Accuracy.query momentum_setup = momentum_query && Accuracy.from_query momentum_query = Some momentum_setup
           && Accuracy.compare momentum_setup = replay)
    "the angular momentum view should round-trip independently of the solver, sweep objective and budgets";
  let angular_momentum (sample : Accuracy.reading) =
    sample.position.x *. sample.velocity.y -. sample.position.y *. sample.velocity.x in
  let drift (sample : Accuracy.reading) = sample.angular_momentum_drift_percent in
  let check_momentum (run : Accuracy.run) =
    let initial = angular_momentum run.readings.(0) in
    require (near 1e-12 initial (sqrt (Physics.gravity *. 1.000003))
             && drift run.readings.(0) = 0.) "the circular start should have the expected specific angular momentum";
    Array.iter (fun reading ->
      let expected = 100. *. (angular_momentum reading -. initial) /. abs_float initial in
      require (drift reading = expected) "position and velocity should reproduce the sampled momentum drift") run.readings;
    let frame = Accuracy.error_peak_frame Angular_momentum_change run in
    let peak = Array.fold_left (fun previous reading -> max previous (abs_float (drift reading))) 0. run.readings in
    require (abs_float (drift run.readings.(frame)) = peak) "the peak jump should select the largest angular momentum drift";
    peak in
  let leapfrog_drift = check_momentum leapfrog_match.coarse in
  let rk4_drift = check_momentum replay.coarse in
  require (leapfrog_drift < 1e-10 && rk4_drift > 1e-7 && drift replay.coarse.readings.(480) < 0.)
    "leapfrog should conserve specific angular momentum to round-off and RK4 should show a signed loss for this run"

let () =
  let setup =
    { Accuracy.default with shape = Circle; horizon = Four_orbits; round_trip = true
    ; axis = Force_evaluations; objective = Energy_drift; force_budget = Some 1921L; frame = Some 480 } in
  let query = "?accuracy=orbit-v1&eccentricity=0&steps=120&orbits=4&axis=force&objective=energy&diagnostic=round-trip&budgetForce=1921&frame=480" in
  require (Accuracy.query setup = query && Accuracy.from_query query = Some setup
           && Accuracy.compare setup = Accuracy.compare { setup with round_trip = false })
    "the return view should share independently from the forward comparison";
  let last = Accuracy.intervals setup.horizon in
  let check (forward : Accuracy.run) (run : Accuracy.return_run) =
    require (Array.length run.samples = last + 1 && run.samples.(0).position_error = 0.
             && run.samples.(0).velocity_error = 0.
             && run.samples.(0).returned_position = forward.readings.(last).position)
      "each return starts at the exact forward endpoint";
    let peak = run.samples.(run.return_peak_frame).position_error in
    Array.iteri (fun frame (sample : Accuracy.return_sample) ->
      let matched = forward.readings.(last - frame) in
      require (sample.position_error = Physics.distance sample.returned_position matched.position
               && sample.velocity_error = Physics.distance sample.restored_velocity matched.velocity
               && Float.is_finite sample.velocity_error && sample.position_error <= peak)
        "each return sample should compare with its mirrored forward frame") run.samples;
    run.samples.(last) in
  let leapfrog = Accuracy.sweep ~horizon:setup.horizon setup.shape in
  let rk4 = Accuracy.sweep ~solver:Rk4 ~horizon:setup.horizon setup.shape in
  let first = Accuracy.retrace leapfrog Steps_480 and second = Accuracy.retrace rk4 Steps_120 in
  let forward_leapfrog = Accuracy.comparison leapfrog Steps_480 and forward_rk4 = Accuracy.comparison rk4 Steps_120 in
  let lf = check forward_leapfrog.coarse first.coarse_return in
  ignore (check forward_leapfrog.fine first.fine_return);
  let coarse = check forward_rk4.coarse second.coarse_return in
  let fine = check forward_rk4.fine second.fine_return in
  require (lf.position_error < 1e-10 && lf.velocity_error < 1e-9
           && coarse.position_error > 1e-7 && coarse.position_error > fine.position_error
           && coarse.velocity_error > fine.velocity_error)
    "leapfrog should return near round-off and RK4 should improve with step refinement in this experiment";
  let csv_setup = { setup with solver = Rk4 } in
  let csv = Accuracy_csv.render_retrace csv_setup forward_rk4 second in
  let restored = Option.get (Accuracy.from_query (Accuracy.query csv_setup)) in
  require (csv = Accuracy_csv.render_retrace restored forward_rk4 (Accuracy.retrace rk4 restored.resolution)
           && String.starts_with ~prefix:"return_frame,return_elapsed_days,forward_frame,steps_per_orbit," csv
           && List.length (String.split_on_char '\n' csv) = 2 * (last + 1) + 2)
    "a return export should reproduce both resolution rows at every elapsed frame"

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; round_trip = true; turnaround = Some 173; frame = Some 90 } in
  let route = "?accuracy=orbit-v1&eccentricity=0.6&steps=120&orbits=4&diagnostic=round-trip&turnaround=173" in
  require (Accuracy.turnaround_frame setup = 173 && Accuracy.query setup = route ^ "&frame=90"
           && Accuracy.from_query (Accuracy.query setup) = Some setup
           && Accuracy.from_query (route ^ "&frame=174") = Some { setup with frame = None }
           && Accuracy.from_query "?accuracy=orbit-v1&turnaround=30&frame=31"
              = Some { Accuracy.default with frame = Some 31 }
           && Accuracy.from_query "?accuracy=orbit-v1&diagnostic=round-trip&turnaround=0&frame=120"
              = Some { Accuracy.default with round_trip = true; frame = Some 120 })
    "a custom turnaround should round-trip and bound the return playhead";
  require (Accuracy.force_evaluations_through_frame Leapfrog 173 240 = 347
           && Accuracy.force_evaluations_through_frame Rk4 173 240 = 1384)
    "each shortened pass should count steps on the original grid";
  List.iter (fun solver ->
    let sweep = Accuracy.sweep ~solver ~horizon:setup.horizon setup.shape in
    let forward = Accuracy.comparison sweep setup.resolution in
    let returned = Accuracy.retrace ~turnaround:173 sweep setup.resolution in
    let check (run : Accuracy.run) (returned : Accuracy.return_run) =
      require (Array.length returned.samples = 174 && returned.samples.(0).position_error = 0.
               && returned.samples.(0).velocity_error = 0.
               && returned.samples.(0).returned_position = run.readings.(173).position)
        "an off-period turnaround should match the exact forward state";
      Array.iteri (fun frame (sample : Accuracy.return_sample) ->
        let matched = run.readings.(173 - frame) in
        require (sample.position_error = Physics.distance matched.position sample.returned_position
                 && sample.velocity_error = Physics.distance matched.velocity sample.restored_velocity)
          "every shortened return reading should compare with the matching forward sample") returned.samples in
    check forward.coarse returned.coarse_return;
    check forward.fine returned.fine_return;
    require (Accuracy.retrace ~turnaround:120 sweep setup.resolution
             = Accuracy.retrace (Accuracy.sweep ~solver setup.shape) setup.resolution
             && Array.length (Accuracy.retrace ~turnaround:1 sweep setup.resolution).coarse_return.samples = 2)
      "cutting at one orbit should match an independent one-orbit study, and the shortest return should have two states";
    let csv = Accuracy_csv.render_retrace { setup with solver } forward returned in
    let lines = String.split_on_char '\n' csv |> Array.of_list in
    require (Array.length lines = 350 && String.starts_with ~prefix:"0,0,173,120," lines.(1)
             && String.starts_with ~prefix:"173," lines.(347))
      "the return export should stop at the chosen turnaround depth") [ Leapfrog; Rk4 ]

let () =
  let horizon = Accuracy.Four_orbits and resolution = Accuracy.Steps_120 in
  List.iter (fun solver ->
    let setup = { Accuracy.default with shape = Circle; solver; horizon; resolution; frame = Some 11 } in
    let sweep = Accuracy.sweep ~solver ~horizon setup.shape in
    let samples = Accuracy.turnaround_sweep sweep resolution in
    require (Array.length samples = 8) "the turnaround chart should sample eight times";
    Array.iteri (fun index (sample : Accuracy.turnaround_sample) ->
      let frame = sample.turn_frame in
      let replay = Accuracy.retrace ~turnaround:frame sweep resolution in
      require (frame = (index + 1) * 60
               && sample.coarse_end = replay.coarse_return.samples.(frame)
               && sample.fine_end = replay.fine_return.samples.(frame))
        "every turnaround measurement should match the individual replay exactly") samples;
    let csv = Accuracy_csv.render_turnaround_sweep setup samples in
    let lines = String.split_on_char '\n' csv |> Array.of_list in
    require (Array.length lines = 18 && String.starts_with ~prefix:"turnaround_frame,turnaround_elapsed_days," lines.(0))
      "the sweep should export two rows per turnaround";
    Array.iteri (fun index (sample : Accuracy.turnaround_sample) ->
      let check row steps (ending : Accuracy.return_sample) =
        match String.split_on_char ',' (String.trim lines.(row)) with
        | [ turn; days; count; force; position; velocity; query ] ->
          let restored = Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) in
          require (int_of_string turn = sample.turn_frame && float_of_string days = Accuracy.elapsed_days sample.turn_frame
                   && int_of_string count = steps
                   && int_of_string force = Accuracy.force_evaluations_through_frame solver sample.turn_frame steps
                   && float_of_string position = Materials.kilometers ending.position_error
                   && float_of_string velocity = Accuracy.meters_per_second ending.velocity_error
                   && Option.fold ~none:false ~some:(fun (saved : Accuracy.setup) ->
                     saved.round_trip && saved.solver = solver && saved.horizon = horizon && saved.resolution = resolution
                     && Accuracy.turnaround_frame saved = sample.turn_frame && saved.frame = Some sample.turn_frame) restored)
            "the sweep CSV should preserve the exact errors, work count and replay endpoint"
        | _ -> failwith "invalid turnaround sweep row" in
      check (2 * index + 1) 120 sample.coarse_end;
      check (2 * index + 2) 240 sample.fine_end) samples) [ Leapfrog; Rk4 ]

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; round_trip = true
    ; return_view = Error_growth; turnaround = Some 240; frame = Some 52 } in
  let query = "?accuracy=orbit-v1&eccentricity=0.6&steps=120&orbits=4&solver=rk4&diagnostic=round-trip-growth&turnaround=240&frame=52" in
  require (Accuracy.query setup = query && Accuracy.from_query query = Some setup)
    "the saved growth view should preserve its solver, turnaround and return playhead";
  let study = Accuracy.sweep ~solver:setup.solver ~horizon:setup.horizon setup.shape in
  let forward = Accuracy.comparison study setup.resolution in
  let turnaround = Accuracy.turnaround_frame setup in
  let returned = Accuracy.retrace ~turnaround study setup.resolution in
  let check (run : Accuracy.return_run) =
    require (Accuracy.return_growth run 0 = None) "the turnaround has no preceding interval";
    let peak = Option.get (Accuracy.return_growth run run.growth_peak_frame) in
    let minimum = ref 0. in
    for frame = 1 to turnaround do
      let growth = Option.get (Accuracy.return_growth run frame) in
      let change = run.samples.(frame).position_error -. run.samples.(frame - 1).position_error in
      require (growth = Materials.kilometers change /. Accuracy.elapsed_days 1
               && (growth < peak || growth = peak && frame >= run.growth_peak_frame))
        "growth should be the signed change over the preceding interval with the first maximum selected";
      minimum := min !minimum growth
    done;
    require (peak > 0. && run.growth_peak_magnitude = max peak (-. !minimum))
      "the peak magnitude should cover the full signed range";
    !minimum in
  let coarse_min = check returned.coarse_return and fine_min = check returned.fine_return in
  require (min coarse_min fine_min < 0.) "the eccentric return should include a contracting gap";
  require (Accuracy.reference_angle forward 0 = 0.
           && abs_float (Accuracy.reference_angle forward 60 -. 180.) < 1e-10
           && Accuracy.reference_angle forward 120 = 0.)
    "the reference angle should be measured from periapsis and wrap on each orbit";
  let csv = Accuracy_csv.render_retrace setup forward returned in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  let initial = String.split_on_char ',' (String.trim lines.(1)) in
  let frame = returned.coarse_return.growth_peak_frame in
  let peak_row = String.split_on_char ',' (String.trim lines.(2 * frame + 1)) in
  require (String.ends_with ~suffix:"position_error_growth_km_per_day,forward_reference_angle_deg,setup_query\r" lines.(0)
           && List.nth initial 14 = ""
           && float_of_string (List.nth peak_row 14) = Option.get (Accuracy.return_growth returned.coarse_return frame)
           && float_of_string (List.nth peak_row 15) = Accuracy.reference_angle forward (turnaround - frame)
           && Scanf.sscanf (List.nth peak_row 16) "%S" Fun.id = query)
    "growth CSV rows should include exact rates and matched reference angles with reproducible settings"

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; round_trip = true
    ; return_view = Error_growth; turnaround = Some 293; phase_view = Half_step; frame = Some 172 } in
  let query = Accuracy.query setup in
  require (String.ends_with ~suffix:"&diagnostic=round-trip-growth&turnaround=293&phaseStep=half&frame=172" query
           && Accuracy.from_query query = Some setup
           && Accuracy.from_query "?accuracy=orbit-v1&diagnostic=round-trip&phaseStep=half"
              = Some { Accuracy.default with round_trip = true })
    "the phase chart should save its integration step in the growth view";
  let study = Accuracy.sweep ~horizon:setup.horizon ~solver:setup.solver setup.shape in
  let forward = Accuracy.comparison study setup.resolution in
  let turnaround = Accuracy.turnaround_frame setup in
  let retrace = Accuracy.retrace ~turnaround study setup.resolution in
  let check (run : Accuracy.return_run) =
    let cycles = Accuracy.phase_cycles forward run in
    require (Array.map (fun (cycle : Accuracy.phase_cycle) -> Array.length cycle.points) cycles = [| 120; 120; 53 |])
      "phase cycles should include the two complete forward orbits and the observed part of the third";
    Array.iteri (fun orbit (cycle : Accuracy.phase_cycle) ->
      let peak = cycle.points.(cycle.peak_index) in
      Array.iteri (fun index (point : Accuracy.phase_sample) ->
        let frame = orbit * 120 + index in
        require (point.frame = turnaround - frame
                 && point.angle = Accuracy.reference_angle forward frame
                 && (index = 0 || point.angle > cycle.points.(index - 1).angle)
                 && point.angle >= 0. && point.angle < 360.
                 && Some point.value = Accuracy.return_growth run point.frame
                 && (point.value < peak.value || point.value = peak.value && point.frame >= peak.frame))
          "every point should use the correct forward angle, signed rate, and return frame") cycle.points) cycles in
  check retrace.coarse_return;
  check retrace.fine_return;
  let constant = { retrace.coarse_return with samples = Array.make 121 retrace.coarse_return.samples.(0) } in
  let tied = (Accuracy.phase_cycles forward constant).(0) in
  require (tied.points.(tied.peak_index).frame = 1)
    "tied phase peaks should jump to the first occurrence in return time"

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; round_trip = true
    ; return_view = Error_growth; turnaround = Some 293; phase_view = Matched_work; frame = Some 172 } in
  let turnaround = Accuracy.turnaround_frame setup in
  let studies = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  let leapfrog, rk4 = Accuracy.matched_phase_work ~turnaround studies in
  require (Accuracy.from_query (Accuracy.query setup) = Some setup
           && Accuracy.from_query "?accuracy=orbit-v1&diagnostic=round-trip&phaseStep=matched"
              = Some { Accuracy.default with round_trip = true })
    "matched-phase links should restore the selected view without affecting older routes";
  require (leapfrog.solver = Leapfrog && leapfrog.resolution = Steps_480 && leapfrog.evaluations = 1173
           && rk4.solver = Rk4 && rk4.resolution = Steps_120 && rk4.evaluations = 1172)
    "the work-matched pair should differ by just leapfrog's initialization";
  let check sweep (run : Accuracy.phase_work_run) =
    let forward = Accuracy.comparison sweep run.resolution in
    let returned = (Accuracy.retrace ~turnaround sweep run.resolution).coarse_return in
    require (run.cycles = Accuracy.phase_cycles forward returned && run.magnitude = returned.growth_peak_magnitude)
      "each matched chart should retain the exact rates from its standalone replay" in
  check (fst studies) leapfrog;
  check (snd studies) rk4;
  let csv = Accuracy_csv.render_matched_phase setup (leapfrog, rk4) in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  require (Array.length lines = 8 && String.starts_with ~prefix:"forward_orbit,solver,steps_per_orbit,force_evaluations_per_pass," lines.(0))
    "the CSV should export two peak rows per matched orbit";
  for orbit = 0 to 2 do
    let check row (run : Accuracy.phase_work_run) =
      let cycle = run.cycles.(orbit) in
      let point = cycle.points.(cycle.peak_index) in
      match String.split_on_char ',' (String.trim lines.(row)) with
      | [ number; solver; steps; evaluations; frame; angle; rate; query ] ->
        let restored = Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) in
        require (int_of_string number = orbit + 1 && solver = Accuracy.solver_key run.solver
                 && int_of_string steps = Accuracy.steps run.resolution && int_of_string evaluations = run.evaluations
                 && int_of_string frame = point.frame && float_of_string angle = point.angle && float_of_string rate = point.value
                 && restored = Some { setup with solver = run.solver; resolution = run.resolution; frame = Some point.frame })
          "the exported match should retain the exact peak and open its solver and frame"
      | _ -> failwith "invalid matched phase CSV row" in
    check (2 * orbit + 1) leapfrog;
    check (2 * orbit + 2) rk4
  done

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; metric = Kepler_phase; frame = Some 480 } in
  let query = "?accuracy=orbit-v1&eccentricity=0.6&steps=120&orbits=4&solver=rk4&diagnostic=kepler-phase&frame=480" in
  require (Accuracy.query setup = query && Accuracy.from_query query = Some setup)
    "the matched Kepler link should load the forward replay and chosen frame";
  let studies = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  let leapfrog, rk4 = Accuracy.matched_kepler_phase studies in
  require (leapfrog.evaluations = 1921 && rk4.evaluations = 1920 && leapfrog.magnitude > rk4.magnitude)
    "the eccentric forward comparison should report exact matched work and distinct one-way errors";
  let check sweep (matched : Accuracy.phase_work_run) =
    let forward = Accuracy.comparison sweep matched.resolution in
    require (Array.length matched.cycles = 4 && matched.magnitude = Materials.kilometers (Accuracy.peak_error forward.coarse))
      "the four curves should cover the whole forward replay";
    Array.iteri (fun orbit (cycle : Accuracy.phase_cycle) ->
      let peak = cycle.points.(cycle.peak_index) in
      require (Array.length cycle.points = 121 && cycle.points.(0).angle = 0. && cycle.points.(120).angle = 360.)
        "one-way curves should include both periapses";
      Array.iteri (fun index (point : Accuracy.phase_sample) ->
        let frame = orbit * 120 + index in
        require (point.frame = frame && point.value = Materials.kilometers forward.coarse.readings.(frame).error
                 && (index = 0 || point.angle > cycle.points.(index - 1).angle)
                 && (point.value < peak.value || point.value = peak.value && point.frame >= peak.frame))
          "each plotted and peak sample should come from the corresponding saved forward state") cycle.points) matched.cycles in
  check (fst studies) leapfrog;
  check (snd studies) rk4;
  let csv = Accuracy_csv.render_matched_phase ~forward:true setup (leapfrog, rk4) in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  require (Array.length lines = 10 && String.ends_with ~suffix:"forward_frame,reference_angle_deg,position_error_km,setup_query\r" lines.(0))
    "the one-way CSV should export position in kilometers for both solvers";
  Array.iteri (fun orbit (cycle : Accuracy.phase_cycle) ->
    let point = cycle.points.(cycle.peak_index) in
    match String.split_on_char ',' (String.trim lines.(2 * orbit + 2)) with
    | [ _; "rk4"; "120"; "1920"; frame; angle; error; query ] ->
      require (int_of_string frame = point.frame && float_of_string angle = point.angle && float_of_string error = point.value
               && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some point.frame })
        "each exported angle, error, and query should restore the exact one-way peak"
    | _ -> failwith "invalid matched Kepler CSV row") rk4.cycles

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; metric = Kepler_phase; frame = Some 192 } in
  let studies = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  List.iter (fun (component, name, metric) ->
    let setup = { setup with kepler_component = component } in
    let query = Accuracy.query setup in
    require (String.ends_with ~suffix:("&diagnostic=kepler-phase&component=" ^ name ^ "&frame=192") query
             && Accuracy.from_query query = Some setup
             && Accuracy.from_query ("?accuracy=orbit-v1&component=" ^ name)
                = Some { Accuracy.default with metric })
      "component links should restore the signed Kepler view and preserve standalone component links";
    let leapfrog, rk4 = Accuracy.matched_kepler_phase ~component studies in
    let check sweep (matched : Accuracy.phase_work_run) =
      let run = (Accuracy.comparison sweep matched.resolution).coarse in
      let expected frame = Materials.kilometers (Option.get (Accuracy.error_value metric run.readings.(frame))) in
      require (matched.magnitude = abs_float (expected (Accuracy.error_peak_frame metric run)))
        "the shared scale should use each component's largest absolute value";
      Array.iter (fun (cycle : Accuracy.phase_cycle) ->
        let peak = cycle.points.(cycle.peak_index) in
        Array.iter (fun (point : Accuracy.phase_sample) ->
          let value = abs_float point.value and highest = abs_float peak.value in
          require (point.value = expected point.frame
                   && (value < highest || value = highest && point.frame >= peak.frame))
            "the cycle should preserve each signed projection and retain its earliest largest magnitude") cycle.points)
        matched.cycles in
    check (fst studies) leapfrog;
    check (snd studies) rk4;
    let csv = Accuracy_csv.render_matched_phase ~forward:true setup (leapfrog, rk4) in
    let lines = String.split_on_char '\n' csv |> Array.of_list in
    require (String.ends_with ~suffix:(name ^ "_error_km,setup_query\r") lines.(0) && Array.length lines = 10)
      "the matched CSV should name its signed component";
    Array.iteri (fun orbit (cycle : Accuracy.phase_cycle) ->
      let peak = cycle.points.(cycle.peak_index) in
      match String.split_on_char ',' (String.trim lines.(2 * orbit + 2)) with
      | [ _; "rk4"; "120"; "1920"; frame; angle; value; query ] ->
        require (int_of_string frame = peak.frame && float_of_string angle = peak.angle && float_of_string value = peak.value
                 && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some peak.frame })
          "the CSV should keep the original sign and open the same component and frame"
      | _ -> failwith "invalid matched component CSV row") rk4.cycles)
    [ Radial_component, "radial", Radial; Transverse_component, "transverse", Transverse ]

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; metric = Kepler_phase; kepler_component = Radial_component } in
  let sweep = Accuracy.kepler_eccentricity_sweep ~horizon:setup.horizon in
  require (Array.map (fun (sample : Accuracy.kepler_eccentricity_sample) -> sample.shape) sweep
           = [| Circle; Mild_ellipse; Eccentric; High_eccentricity |])
    "the matched comparison should cover all four eccentricities in order";
  let components = [ Accuracy.Total; Radial_component; Transverse_component ] in
  Array.iter (fun (sample : Accuracy.kepler_eccentricity_sample) ->
    let check solver peaks =
      let resolution = Accuracy.matched_resolution solver in
      let forward = Accuracy.compare { setup with shape = sample.shape; solver; resolution } in
      List.iter (fun component ->
        let metric = Accuracy.component_metric component in
        let peak = Accuracy.component_peak component peaks in
        let frame = Accuracy.error_peak_frame metric forward.coarse in
        let angle = if frame > 0 && frame mod 120 = 0 then 360. else Accuracy.reference_angle forward frame in
        let value = Materials.kilometers (Option.get (Accuracy.error_value metric forward.coarse.readings.(frame))) in
        require (peak.frame = frame && peak.angle = angle && peak.value = value)
          "each signed eccentricity peak should match the standalone replay exactly") components in
    check Leapfrog sample.leapfrog_peaks;
    check Rk4 sample.rk4_peaks) sweep;
  let csv = Accuracy_csv.render_eccentricity_sweep setup sweep in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  require (Array.length lines = 10
           && String.starts_with ~prefix:"eccentricity,solver,steps_per_orbit,force_evaluations," lines.(0)
           && String.ends_with ~suffix:"radial_error_km,setup_query\r" lines.(0))
    "the cross-eccentricity export should record both solvers and the selected component";
  Array.iteri (fun index (sample : Accuracy.kepler_eccentricity_sample) ->
    let check offset solver peaks =
      let resolution = Accuracy.matched_resolution solver in
      let point = Accuracy.component_peak setup.kepler_component peaks in
      match String.split_on_char ',' (String.trim lines.(2 * index + offset)) with
      | [ shape; method_; steps; work; frame; angle; value; query ] ->
        require (shape = Accuracy.shape_key sample.shape && method_ = Accuracy.solver_key solver
                 && int_of_string steps = Accuracy.steps resolution
                 && int_of_string work = Accuracy.force_evaluations solver setup.horizon (Accuracy.steps resolution)
                 && int_of_string frame = point.frame && float_of_string angle = point.angle && float_of_string value = point.value
                 && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id)
                    = Some { setup with shape = sample.shape; solver; resolution; frame = Some point.frame })
          "each exported peak should preserve its shape, solver, component, and work"
      | _ -> failwith "invalid eccentricity sweep row" in
    check 1 Leapfrog sample.leapfrog_peaks;
    check 2 Rk4 sample.rk4_peaks) sweep

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; metric = Kepler_phase
    ; kepler_component = Radial_component; component_tolerance_km = Some 2e6; frame = Some 471 } in
  require (Accuracy.from_query (Accuracy.query setup) = Some setup
           && Accuracy.from_query "?accuracy=orbit-v1&diagnostic=kepler-phase&componentTolKm=0"
              = Some { Accuracy.default with metric = Kepler_phase }
           && Accuracy.from_query "?accuracy=orbit-v1&component=radial&componentTolKm=2000000"
              = Some { Accuracy.default with metric = Radial })
    "the tolerance should persist only for matching forward comparisons";
  let study = Accuracy.kepler_work_study (Accuracy.create_kepler_work_cache ()) ~horizon:setup.horizon in
  let candidates shape solver =
    let study = Accuracy.sweep ~solver ~horizon:setup.horizon shape in
    List.map (fun steps ->
      let resolution = Accuracy.resolution_to_show steps in
      let forward = Accuracy.comparison study resolution in
      let run = if steps = Accuracy.steps resolution then forward.coarse else forward.fine in
      let frame = Accuracy.error_peak_frame Radial run in
      let value = Materials.kilometers (Option.get (Accuracy.error_value Radial run.readings.(frame))) in
      steps, frame, value) [ 120; 240; 480; 960 ] in
  let exact_limit = match candidates Eccentric Rk4 with
    | (_, _, value) :: _ -> abs_float value
    | [] -> assert false in
  let check limit =
    let results = Accuracy.component_tolerance_plan study ~component:setup.kepler_component ~limit in
    require (Array.length results = 4) "the planner should include all supported shapes";
    Array.iter (fun (sample : Accuracy.eccentricity_tolerance_sample) ->
      let verify solver (fit : Accuracy.tolerance_result) =
        let choices = candidates sample.shape solver in
        let magnitude (_, _, value) = abs_float value in
        let valid = List.filter (fun run -> magnitude run <= limit) choices in
        let steps, frame, value = match valid with
          | best :: _ -> best
          | [] -> List.hd (List.stable_sort (fun a b -> Float.compare (magnitude a) (magnitude b)) choices) in
        let peak = Accuracy.component_peak setup.kepler_component fit.run.peaks in
        require (fit.meets = (valid <> []) && steps = fit.run.steps && frame = peak.frame && value = peak.value
                 && fit.run.evaluations = Accuracy.force_evaluations solver setup.horizon steps)
          "the least-work fit or closest tested run should agree with exhaustive standalone comparisons" in
      verify Leapfrog sample.leapfrog_fit;
      verify Rk4 sample.rk4_fit) results;
    results in
  let exact = check exact_limit in
  require (exact.(2).rk4_fit.meets && exact.(2).rk4_fit.run.steps = 120)
    "a negative peak should fit at exactly its absolute tolerance";
  let tight = check 1e-6 in
  require (Array.exists (fun (row : Accuracy.eccentricity_tolerance_sample) ->
    not row.leapfrog_fit.meets && row.leapfrog_fit.run.steps = 960) tight)
    "a strict tolerance should still expose the closest tested half-step run";
  let csv = Accuracy_csv.render_component_tolerance setup ~limit:1e-6 tight in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  require (Array.length lines = 10
           && String.ends_with ~suffix:"radial_error_km,replay_column,setup_query\r" lines.(0))
    "the tolerance CSV should include the component and replay column";
  Array.iteri (fun index (sample : Accuracy.eccentricity_tolerance_sample) ->
    let verify offset solver (fit : Accuracy.tolerance_result) =
      let peak = Accuracy.component_peak setup.kepler_component fit.run.peaks in
      let resolution = Accuracy.resolution_to_show fit.run.steps in
      match String.split_on_char ',' (String.trim lines.(2 * index + offset)) with
      | [ shape; method_; steps; work; meets; limit; frame; angle; value; column; query ] ->
        require (shape = Accuracy.shape_key sample.shape && method_ = Accuracy.solver_key solver
                 && int_of_string steps = fit.run.steps && int_of_string work = fit.run.evaluations
                 && bool_of_string meets = fit.meets && float_of_string limit = 1e-6 && int_of_string frame = peak.frame
                 && float_of_string angle = peak.angle && float_of_string value = peak.value
                 && column = (if fit.run.steps = 960 then "half_step" else "selected_step")
                 && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some {
                   setup with shape = sample.shape; solver; resolution; frame = Some peak.frame; component_tolerance_km = Some 1e-6 })
          "each tolerance CSV row should preserve its exact decision and link the correct replay column"
      | _ -> failwith "invalid component tolerance CSV row" in
    verify 1 Leapfrog sample.leapfrog_fit;
    verify 2 Rk4 sample.rk4_fit) tight

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; metric = Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6 } in
  let study = Accuracy.kepler_work_study (Accuracy.create_kepler_work_cache ()) ~horizon:setup.horizon in
  let check index shape component =
    let leapfrog, rk4 = Accuracy.component_tolerance_curve study ~shape ~component in
    let check_curve (points : Accuracy.tolerance_breakpoint array) select =
      let plan limit : Accuracy.tolerance_result = select (Accuracy.component_tolerance_plan study ~component ~limit).(index) in
      require (Array.length points > 0 && Array.length points <= 4)
        "each solver should offer up to four measured work changes";
      require (not (plan (points.(0).tolerance_km *. 0.5)).meets)
        "the smallest threshold should begin the feasible part of the curve";
      Array.iteri (fun index (point : Accuracy.tolerance_breakpoint) ->
        let fit : Accuracy.tolerance_result = plan point.tolerance_km in
        require (fit.meets && fit.run = point.run
                 && point.tolerance_km = abs_float (Accuracy.component_peak component point.run.peaks).value)
          "an exact measured threshold should select its least-work run";
        if index > 0 then (
          let preceding = points.(index - 1) in
          require (point.tolerance_km > preceding.tolerance_km && point.run.evaluations < preceding.run.evaluations
                   && (plan ((point.tolerance_km +. preceding.tolerance_km) *. 0.5)).run = preceding.run)
            "between thresholds the earlier work choice should hold")) points in
    check_curve leapfrog (fun (sample : Accuracy.eccentricity_tolerance_sample) -> sample.leapfrog_fit);
    check_curve rk4 (fun (sample : Accuracy.eccentricity_tolerance_sample) -> sample.rk4_fit) in
  List.iteri (fun index shape ->
    List.iter (check index shape) [ Accuracy.Total; Radial_component; Transverse_component ])
    [ Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity ];
  let leapfrog, rk4 = Accuracy.component_tolerance_curve study ~shape:setup.shape ~component:setup.kepler_component in
  let csv = Accuracy_csv.render_tolerance_curve setup (leapfrog, rk4) in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  require (Array.length lines = Array.length leapfrog + Array.length rk4 + 2
           && String.starts_with ~prefix:"eccentricity,solver,steps_per_orbit,force_evaluations,minimum_tolerance_km," lines.(0))
    "the curve CSV should export only the work changes";
  let point = leapfrog.(0) in
  let peak = Accuracy.component_peak setup.kepler_component point.run.peaks in
  match String.split_on_char ',' (String.trim lines.(1)) with
  | [ "0.6"; "leapfrog"; steps; work; threshold; frame; angle; error; column; query ] ->
    require (int_of_string steps = point.run.steps && int_of_string work = point.run.evaluations
             && float_of_string threshold = point.tolerance_km && int_of_string frame = peak.frame
             && float_of_string angle = peak.angle && float_of_string error = peak.value
             && column = (if point.run.steps = 960 then "half_step" else "selected_step")
             && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some {
               setup with resolution = Accuracy.resolution_to_show point.run.steps
               ; frame = Some peak.frame; component_tolerance_km = Some point.tolerance_km })
      "the exported threshold should load the exact tolerance and replay column"
  | _ -> failwith "invalid tolerance curve row"

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; metric = Kepler_phase
    ; kepler_component = Radial_component; component_tolerance_km = Some 2e6; force_budget = Some 1920L } in
  let study = Accuracy.kepler_horizon_study (Accuracy.create_kepler_work_cache ()) ~shape:setup.shape in
  let plan force_limit = Accuracy.horizon_tolerance_plan study ~component:setup.kepler_component ~limit:2e6 ~force_limit in
  let results = plan 1920L in
  require (Array.map (fun (row : Accuracy.horizon_tolerance_sample) -> row.horizon) results
           = [| One_orbit; Four_orbits; Eight_orbits |])
    "the joint planner should cover all supported horizons";
  let four = results.(1) and eight = results.(2) in
  require (four.rk4_horizon.outcome = Within_limits && four.rk4_horizon.run.evaluations = 1920
           && four.leapfrog_horizon.outcome = Outside_tolerance && four.leapfrog_horizon.run.evaluations <= 1920
           && eight.rk4_horizon.outcome = Above_work_cap && eight.rk4_horizon.run.evaluations = 3840)
    "the inclusive cap should admit four RK4 orbits and identify both types of failure";
  require ((plan 1919L).(1).rk4_horizon.outcome = Above_work_cap
           && Array.for_all (fun (row : Accuracy.horizon_tolerance_sample) ->
             row.leapfrog_horizon.outcome = Above_work_cap && row.rk4_horizon.outcome = Above_work_cap) (plan 119L))
    "lowering the cap should identify exactly when the cheapest run falls outside it";
  let verify cap (sample : Accuracy.horizon_tolerance_sample) =
    let check solver (fit : Accuracy.horizon_fit) =
      let sweep = Accuracy.sweep ~solver ~horizon:sample.horizon setup.shape in
      let candidates = List.map (fun steps ->
        let resolution = Accuracy.resolution_to_show steps in
        let forward = Accuracy.comparison sweep resolution in
        let run = if steps = Accuracy.steps resolution then forward.coarse else forward.fine in
        let frame = Accuracy.error_peak_frame Radial run in
        let value = Materials.kilometers (Option.get (Accuracy.error_value Radial run.readings.(frame))) in
        steps, Accuracy.force_evaluations solver sample.horizon steps, frame, value) [ 120; 240; 480; 960 ] in
      let affordable = List.filter (fun (_, work, _, _) -> Int64.of_int work <= cap) candidates in
      let accepted = List.filter (fun (_, _, _, value) -> abs_float value <= 2e6) affordable in
      let (steps, work, frame, value), status =
        match accepted, affordable with
        | first :: _, _ -> first, Accuracy.Within_limits
        | [], [] -> List.hd candidates, Above_work_cap
        | [], _ ->
          let compare (_, _, _, a) (_, _, _, b) = Float.compare (abs_float a) (abs_float b) in
          List.hd (List.stable_sort compare affordable), Outside_tolerance in
      let peak = Accuracy.component_peak setup.kepler_component fit.run.peaks in
      require (fit.outcome = status && fit.run.steps = steps && fit.run.evaluations = work && peak.frame = frame && peak.value = value)
        "the joint limits should agree with exhaustive peak selection from standalone forward runs" in
    check Leapfrog sample.leapfrog_horizon;
    check Rk4 sample.rk4_horizon in
  List.iter (fun cap -> Array.iter (verify cap) (plan cap)) [ 1920L; 30720L ];
  let csv = Accuracy_csv.render_horizon_tolerance setup ~limit:2e6 ~force_limit:1920L results in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  require (Array.length lines = 8 && String.starts_with ~prefix:"eccentricity,reference_orbits,solver,steps_per_orbit," lines.(0))
    "the run-length CSV should include every horizon and solver";
  let peak = Accuracy.component_peak Radial_component four.rk4_horizon.run.peaks in
  match String.split_on_char ',' (String.trim lines.(4)) with
  | [ "0.6"; "4"; "rk4"; "120"; "1920"; "within_limits"; "2000000"; "1920"; frame; angle; error; "selected_step"; query ] ->
    require (int_of_string frame = peak.frame && float_of_string angle = peak.angle && float_of_string error = peak.value
             && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some peak.frame })
      "the selected replay should restore the exact signed peak, horizon, and both limits"
  | _ -> failwith "invalid joint planner CSV row"

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Rk4; metric = Kepler_phase
    ; kepler_component = Radial_component; component_tolerance_km = Some 2e6; force_budget = Some 1920L } in
  let cache = Accuracy.create_kepler_work_cache () in
  let sweep force_limit = Accuracy.horizon_plan_by_eccentricity cache ~component:setup.kepler_component ~limit:2e6 ~force_limit in
  let results = sweep 1920L in
  require (Array.map (fun (row : Accuracy.eccentricity_horizon_sample) -> row.shape) results
           = [| Circle; Mild_ellipse; Eccentric; High_eccentricity |])
    "the longest fit overview should keep all four eccentricities in order";
  Array.iter (fun (row : Accuracy.eccentricity_horizon_sample) ->
    let study = Accuracy.kepler_horizon_study cache ~shape:row.shape in
    let details = Accuracy.horizon_tolerance_plan study ~component:setup.kepler_component ~limit:2e6 ~force_limit:1920L in
    let expected select = Array.fold_left (fun result (sample : Accuracy.horizon_tolerance_sample) ->
      let fit : Accuracy.horizon_fit = select sample in
      if fit.outcome = Within_limits then Some (sample.horizon, fit.run) else result) None details in
    let chosen = Option.map (fun (fit : Accuracy.longest_horizon_fit) -> fit.fit_horizon, fit.fit_run) in
    require (chosen row.leapfrog_longest = expected (fun sample -> sample.leapfrog_horizon)
             && chosen row.rk4_longest = expected (fun sample -> sample.rk4_horizon))
      "the overview should replay the longest eligible detailed fit for each solver") results;
  let leapfrog = Option.get results.(2).leapfrog_longest and rk4 = Option.get results.(2).rk4_longest in
  require (leapfrog.fit_horizon = One_orbit && leapfrog.fit_run.evaluations = 481
           && rk4.fit_horizon = Four_orbits && rk4.fit_run.evaluations = 1920
           && (Option.get (sweep 1919L).(2).rk4_longest).fit_horizon = One_orbit)
    "the work cap is inclusive and lowering it can shorten a tested fit";
  let csv force_limit rows = Accuracy_csv.render_longest_horizons setup ~limit:2e6 ~force_limit rows
    |> String.split_on_char '\n' |> Array.of_list in
  let columns lines index = String.split_on_char ',' (String.trim lines.(index)) in
  let lines = csv 1920L results in
  require (Array.length lines = 10 && String.starts_with ~prefix:"eccentricity,solver,status,reference_orbits,steps_per_orbit," lines.(0))
    "the overview export should contain one row per eccentricity and solver";
  (match columns lines 6 with
   | [ "0.6"; "rk4"; "within_limits"; "4"; "120"; "1920"; "2000000"; "1920"; frame; angle; error; "selected_step"; query ] ->
     let peak = Accuracy.component_peak Radial_component rk4.fit_run.peaks in
     require (int_of_string frame = peak.frame && float_of_string angle = peak.angle && float_of_string error = peak.value
              && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some peak.frame })
       "a fit CSV row should preserve the exact signed peak and its replay setup"
   | _ -> failwith "invalid longest fit CSV row");
  let none = sweep 119L in
  let no_fit = csv 119L none in
  Array.iteri (fun index (row : Accuracy.eccentricity_horizon_sample) ->
    let check offset solver =
      require (columns no_fit (2 * index + offset) =
               [ Accuracy.shape_key row.shape; Accuracy.solver_key solver; "no_tested_fit"; ""; ""; ""; "2000000"; "119"; ""; ""; ""; ""; "" ])
        "a missing fit CSV row should preserve the limits and omit the run and replay" in
    require (Option.is_none row.leapfrog_longest && Option.is_none row.rk4_longest)
      "an unaffordable fallback should never count as a fit";
    check 1 Leapfrog;
    check 2 Rk4) none

let () =
  let cache = Accuracy.create_kepler_work_cache () in
  let setup = { Accuracy.default with horizon = Four_orbits; metric = Kepler_phase
    ; kepler_component = Radial_component; component_tolerance_km = Some 2e6; force_budget = Some 1920L } in
  let study = Accuracy.kepler_horizon_study cache ~shape:setup.shape in
  let verify component limit force_limit =
    let results = Accuracy.horizon_tolerance_plan study ~component ~limit ~force_limit in
    Array.iter (fun (row : Accuracy.horizon_tolerance_sample) ->
      let check solver (fit : Accuracy.horizon_fit) =
        let crossing = Accuracy.horizon_crossing ~component ~limit fit in
        if fit.outcome = Above_work_cap then
          require (crossing = Unavailable && Option.is_none (Accuracy.horizon_exposure ~component ~limit fit))
            "unaffordable runs should have no crossing or measured exposure"
        else (
          let resolution = Accuracy.resolution_to_show fit.run.steps in
          let forward = Accuracy.comparison (Accuracy.sweep ~solver ~horizon:row.horizon setup.shape) resolution in
          let run = if Accuracy.steps resolution = fit.run.steps then forward.coarse else forward.fine in
          let metric = Accuracy.component_metric component in
          let values = Array.map (fun r -> Materials.kilometers (Option.get (Accuracy.error_value metric r))) run.readings in
          let last = Array.length values - 1 in
          let check_exposure limit =
            let actual = Option.get (Accuracy.horizon_exposure ~component ~limit fit) in
            let above frame = abs_float values.(frame) > limit in
            let starts = ref [] and recovered = ref [] and intervals = ref 0 in
            for frame = 0 to last do
              if above frame then (
                if frame < last then incr intervals;
                if frame = 0 || not (above (frame - 1)) then starts := frame :: !starts)
              else if frame > 0 && above (frame - 1) then recovered := Some frame :: !recovered
            done;
            let stops = List.rev (if above last then None :: !recovered else !recovered) in
            require (actual.above_intervals = !intervals && List.length actual.excursions = List.length !starts)
              "exposure should count exactly the saved intervals above the inclusive threshold";
            List.iter2 (fun (start, stop) (excursion : Accuracy.tolerance_excursion) ->
              let endpoint = Option.value ~default:last stop in
              require (excursion.crossing.frame = start && excursion.crossing.value = values.(start)
                       && excursion.interval_count = endpoint - start
                       && Option.map (fun (sample : Accuracy.phase_sample) -> sample.frame, sample.value) excursion.recovery
                          = Option.map (fun frame -> frame, values.(frame)) stop)
                "each excursion should match the exact signed pair or stop at the final frame")
              (List.combine (List.rev !starts) stops) actual.excursions in
          let first limit = Array.find_index (fun value -> abs_float value > limit) values in
          let check_first limit (crossing : Accuracy.tolerance_crossing) =
            match first limit, crossing with
            | None, Within_tolerance -> ()
            | Some index, First_crossing sample ->
              let angle = if index > 0 && index mod Accuracy.intervals_per_orbit = 0 then 360.
                else Accuracy.reference_angle forward index in
              require (sample.frame = index && sample.value = values.(index) && sample.angle = angle)
                "the crossing should match the first saved signed measurement beyond the limit"
            | _ -> failwith "the cached crossing must equal a direct replay scan" in
          check_first limit crossing;
          check_exposure limit;
          match crossing with
          | First_crossing sample ->
            let equality = abs_float sample.value in
            check_exposure equality;
            check_first equality (Accuracy.horizon_crossing ~component ~limit:equality fit)
          | _ -> ()) in
      check Leapfrog row.leapfrog_horizon;
      check Rk4 row.rk4_horizon) results;
    results in
  let radial = verify Radial_component 2e6 1920L in
  ignore (verify Transverse_component 1000. 30720L);
  ignore (verify Total 3e6 1920L);
  ignore (verify Total 1. 119L);
  let crossing = match Accuracy.horizon_crossing ~component:Radial_component ~limit:2e6 radial.(1).leapfrog_horizon with
    | First_crossing sample -> sample | _ -> failwith "the four-orbit leapfrog fallback should cross" in
  let csv = Accuracy_csv.render_horizon_crossings setup ~limit:2e6 ~force_limit:1920L radial in
  let lines = String.split_on_char '\n' csv |> Array.of_list in
  let columns index = String.split_on_char ',' (String.trim lines.(index)) in
  require (Array.length lines = 8 && List.length (columns 0) = 15
           && columns 1 = [ "0.6"; "1"; "leapfrog"; "480"; "481"; "2000000"; "1920"; "within_tolerance"; ""; ""; ""; ""; ""; ""; "" ]
           && columns 6 = [ "0.6"; "8"; "rk4"; "120"; "3840"; "2000000"; "1920"; "above_work_cap"; ""; ""; ""; ""; ""; ""; "" ])
    "the CSV should distinguish runs within tolerance from over-cap candidates without inventing crossing data";
  match columns 3 with
  | [ "0.6"; "4"; "leapfrog"; "240"; "961"; "2000000"; "1920"; "crossed"; frame; days; angle; value; work; "selected_step"; query ] ->
    require (int_of_string frame = crossing.frame && float_of_string days = Accuracy.elapsed_days crossing.frame
             && float_of_string angle = crossing.angle && float_of_string value = crossing.value
             && int_of_string work = 1 + 2 * crossing.frame
             && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some {
               setup with resolution = Steps_240; frame = Some crossing.frame })
      "a crossing CSV row should preserve work through that frame and reopen the exact forward replay"
  | _ -> failwith "invalid crossing CSV row"

let () =
  let setup = { Accuracy.default with horizon = Four_orbits; resolution = Steps_240; metric = Kepler_phase
    ; kepler_component = Radial_component; component_tolerance_km = Some 2e6; force_budget = Some 1920L } in
  let study = Accuracy.kepler_horizon_study (Accuracy.create_kepler_work_cache ()) ~shape:setup.shape in
  let samples = Accuracy.horizon_tolerance_plan study ~component:setup.kepler_component ~limit:2e6 ~force_limit:1920L in
  let four = Option.get (Accuracy.horizon_exposure ~component:setup.kepler_component ~limit:2e6 samples.(1).leapfrog_horizon) in
  let first = List.hd four.excursions in
  let recovery = Option.get first.recovery in
  let csv = Accuracy_csv.render_horizon_excursions setup ~limit:2e6 ~force_limit:1920L samples in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  require (List.for_all (fun row -> List.length row = 20) lines && List.length four.excursions > 1
           && List.exists (fun row -> List.nth row 7 = "open_at_end" && List.nth row 19 = "") lines
           && List.exists (fun row -> List.nth row 7 = "within_tolerance" && List.nth row 11 = "0") lines
           && List.exists (fun row -> List.nth row 7 = "above_work_cap" && List.nth row 11 = "") lines)
    "the export should preserve every excursion and distinguish open, within-tolerance and over-cap runs";
  match List.nth lines 3 with
  | [ "0.6"; "4"; "leapfrog"; "240"; "961"; "2000000"; "1920"; "recovered"; "1"; count; days; total; total_days
    ; start; finish; start_value; recovery_value; "selected_step"; start_query; recovery_query ] ->
    let query link frame = Accuracy.from_query (Scanf.sscanf link "%S" Fun.id) = Some { setup with frame = Some frame } in
    require (int_of_string count = first.interval_count && float_of_string days = Accuracy.elapsed_days first.interval_count
             && int_of_string total = four.above_intervals && float_of_string total_days = Accuracy.elapsed_days four.above_intervals
             && int_of_string start = first.crossing.frame && int_of_string finish = recovery.frame
             && float_of_string start_value = first.crossing.value && float_of_string recovery_value = recovery.value
             && query start_query first.crossing.frame && query recovery_query recovery.frame)
      "the exported excursion should retain both frames, the measured duration and matching replay links"
  | _ -> failwith "invalid excursion CSV row"

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; horizon = Four_orbits
    ; solver = Rk4; resolution = Steps_120 } in
  let result = Accuracy.compare setup in
  let check ?(half_step = false) component primary comparison =
    let first, second = Accuracy.replay_tolerance_exposures ~half_step result ~component ~primary ~comparison in
    let metric = Accuracy.component_metric component in
    let run = if half_step then result.fine else result.coarse in
    let values = Array.map (fun reading ->
      Materials.kilometers (Option.get (Accuracy.error_value metric reading))) run.readings in
    let last = Array.length values - 1 in
    let verify limit (exposure : Accuracy.tolerance_exposure) =
      let above index = abs_float values.(index) > limit in
      let starts = ref [] and returns = ref [] and intervals = ref 0 in
      Array.iteri (fun index _ ->
        if above index then (
          if index < last then incr intervals;
          if index = 0 || not (above (index - 1)) then starts := index :: !starts)
        else if index > 0 && above (index - 1) then returns := index :: !returns) values;
      let crossing_frames = List.map (fun (event : Accuracy.tolerance_excursion) -> event.crossing.frame) exposure.excursions in
      let return_frames = List.filter_map (fun (event : Accuracy.tolerance_excursion) ->
        Option.map (fun (sample : Accuracy.phase_sample) -> sample.frame) event.recovery) exposure.excursions in
      require (crossing_frames = List.rev !starts && return_frames = List.rev !returns
               && exposure.above_intervals = !intervals)
        "both replay tolerance tracks should match saved frames and interval counts on the displayed run" in
    verify primary first;
    verify comparison second;
    first, second in
  let primary, comparison = check Accuracy.Radial_component 2e6 1e6 in
  let fine_primary, fine_comparison = check ~half_step:true Accuracy.Radial_component 2e6 1e6 in
  let total_intervals = Accuracy.intervals setup.horizon in
  let compare = Accuracy.tolerance_disagreements ~total_intervals in
  let verify_disagreements limit selected half_step =
    let metric = Accuracy.component_metric Accuracy.Radial_component in
    let above (run : Accuracy.run) frame =
      abs_float (Materials.kilometers (Option.get (Accuracy.error_value metric run.readings.(frame)))) > limit in
    let expected frame = match above result.coarse frame, above result.fine frame with
      | true, false -> Some Accuracy.Selected_step_above
      | false, true -> Some Accuracy.Half_step_above
      | _ -> None in
    let windows = compare selected half_step in
    let actual = Array.make total_intervals None in
    let _ = List.fold_left (fun (last_frame, last_above) (window : Accuracy.tolerance_disagreement) ->
      require (window.start_frame >= last_frame && window.end_frame > window.start_frame
               && window.end_frame <= total_intervals
               && (window.start_frame > last_frame || Some window.above <> last_above))
        "disagreements should be ordered, nonempty and grouped by the run that is above";
      Array.fill actual window.start_frame (window.end_frame - window.start_frame) (Some window.above);
      window.end_frame, Some window.above) (0, None) windows in
    require (actual = Array.init total_intervals expected)
      "each highlighted interval should match the difference between the two raw replay readings";
    windows in
  let primary_windows = verify_disagreements 2e6 primary fine_primary in
  let comparison_windows = verify_disagreements 1e6 comparison fine_comparison in
  require (compare primary primary = [])
    "identical exposures should have no disagreement";
  let excursion frame interval_count : Accuracy.tolerance_excursion =
    { crossing = { frame; angle = 0.; value = 1. }; recovery = None; interval_count } in
  let selected : Accuracy.tolerance_exposure = { excursions = [excursion 0 2; excursion 6 0]; above_intervals = 2 } in
  let half_step : Accuracy.tolerance_exposure = { excursions = [excursion 2 4]; above_intervals = 4 } in
  require (Accuracy.tolerance_disagreements ~total_intervals:6 selected half_step =
    [ { start_frame = 0; end_frame = 2; above = Selected_step_above }
    ; { start_frame = 2; end_frame = 6; above = Half_step_above } ])
    "adjoining disagreements should split when the above run changes and skip a terminal crossing";
  require (primary.above_intervals < comparison.above_intervals)
    "a tighter limit should expose more intervals on the same replay";
  let swapped, base = check Accuracy.Radial_component 1e6 2e6 in
  require (swapped = comparison && base = primary) "swapping tolerances should swap the two tracks";
  let empty, same = check Accuracy.Radial_component 1e12 1e12 in
  require (empty.excursions = [] && same = empty) "a tolerance above the peak should have no events";
  ignore (check Accuracy.Transverse_component 2e6 1e6);
  let setup = { setup with metric = Accuracy.Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6; force_budget = Some 3840L; frame = Some 42 } in
  let csv_rows contents =
    String.trim contents |> String.split_on_char '\n'
    |> List.map (fun line -> String.split_on_char ',' (String.trim line) |> Array.of_list) in
  let report ?half_step primary_limit comparison_limit exposures =
    csv_rows (Accuracy_csv.render_replay_crossings ?half_step setup ~primary:primary_limit ~comparison:comparison_limit exposures) in
  let events steps track (exposure : Accuracy.tolerance_exposure) =
    List.mapi (fun index event -> steps, track, index + 1, exposure.above_intervals, event) exposure.excursions in
  let expected = events "120" "primary" primary @ events "120" "comparison" comparison in
  let check_rows ?half_step expected =
    let rows = report ?half_step 2e6 1e6 (primary, comparison) in
    let suffix = "&capCompareTolKm=1000000" ^ Accuracy_csv.replay_half_step_suffix (Option.is_some half_step)
      ^ Accuracy_csv.replay_crossings_fragment in
    require (List.length rows = List.length expected + 1 && Array.length (List.hd rows) = 22
             && (List.hd rows).(17) = "crossing_setup_query" && (List.hd rows).(21) = "return_setup_query")
      "the CSV should export one row per replay excursion";
    List.iter2 (fun (steps, track, index, intervals, (event : Accuracy.tolerance_excursion)) row ->
      let status = if Option.is_some event.recovery then "recovered" else "open_at_end" in
      require (Array.length row = 22 && Array.sub row 0 11 =
        [| "0.8"; "4"; "rk4"; steps; "radial"; "2000000"; "1000000"; track; string_of_int index; status;
           string_of_int event.interval_count |]
        && float_of_string row.(11) = Accuracy.elapsed_days event.interval_count
        && int_of_string row.(12) = intervals && row.(13) = "480")
        "the CSV should preserve both tolerances, excursion durations, and track counts";
      let check_event offset (sample : Accuracy.phase_sample) =
        let query = Scanf.sscanf row.(offset + 3) "%S" Fun.id in
        let search = List.hd (String.split_on_char '#' query) in
        require (int_of_string row.(offset) = sample.frame
          && float_of_string row.(offset + 1) = Accuracy.elapsed_days sample.frame
          && float_of_string row.(offset + 2) = sample.value
          && String.ends_with ~suffix query
          && Accuracy.from_query search = Some { setup with frame = Some sample.frame })
          "event data and links should preserve the signed error and exact replay frame" in
      check_event 14 event.crossing;
      match event.recovery with
      | Some sample -> check_event 18 sample
      | None -> require (Array.sub row 18 4 = [| ""; ""; ""; "" |])
          "an open excursion has no return values or link") expected (List.tl rows) in
  check_rows expected;
  check_rows ~half_step:(fine_primary, fine_comparison)
    (expected @ events "240" "primary" fine_primary @ events "240" "comparison" fine_comparison);
  require (List.length (report 1e12 1e12 (empty, same)) = 1) "an empty crossing report should only have the header";
  let disagreement_rows primary comparison windows =
    csv_rows (Accuracy_csv.render_replay_disagreements setup ~primary ~comparison windows) in
  let check_windows ~primary ~comparison primary_windows comparison_windows =
    let rows = disagreement_rows primary comparison (primary_windows, comparison_windows) in
    let header = List.hd rows in
    require (Array.length header = 20 && header.(16) = "start_setup_query"
             && header.(17) = "end_frame_exclusive" && header.(19) = "end_setup_query")
      "the report should identify the exclusive end and include both boundary links";
    let expected_rows track = List.mapi (fun index window -> track, index + 1, window) in
    let expected = expected_rows "primary" primary_windows @ expected_rows "comparison" comparison_windows in
    let suffix = Accuracy_csv.share_cost_compare_tolerance_suffix (Some comparison)
      ^ Accuracy_csv.replay_half_step_suffix true ^ Accuracy_csv.replay_crossings_fragment in
    List.iter2 (fun (track, index, (window : Accuracy.tolerance_disagreement)) row ->
      let above = match window.above with
        | Selected_step_above -> "selected_step"
        | Half_step_above -> "half_step" in
      let count = window.end_frame - window.start_frame in
      require (Array.length row = 20 && Array.sub row 0 6 = [| "0.8"; "4"; "rk4"; "radial"; "120"; "240" |]
               && float_of_string row.(6) = primary && float_of_string row.(7) = comparison
               && row.(8) = track && int_of_string row.(9) = index && row.(10) = above
               && int_of_string row.(11) = count && float_of_string row.(12) = Accuracy.elapsed_days count
               && int_of_string row.(13) = total_intervals)
        "each disagreement row should preserve the replay setup, track, direction and duration";
      let check_boundary offset frame =
        let query = Scanf.sscanf row.(offset + 2) "%S" Fun.id in
        let search = List.hd (String.split_on_char '#' query) in
        require (int_of_string row.(offset) = frame && float_of_string row.(offset + 1) = Accuracy.elapsed_days frame
                 && String.ends_with ~suffix query
                 && Accuracy.from_query search = Some { setup with component_tolerance_km = Some primary; frame = Some frame })
          "the exported boundary link should restore both tolerances and the exact saved frame" in
      check_boundary 14 window.start_frame;
      check_boundary 17 window.end_frame) expected (List.tl rows) in
  check_windows ~primary:2e6 ~comparison:1e6 primary_windows comparison_windows;
  check_windows ~primary:2e6 ~comparison:1e12 primary_windows [];
  check_windows ~primary:1e12 ~comparison:1e12 [] [];
  let last_interval_error (run : Accuracy.run) =
    abs_float (Materials.kilometers run.readings.(total_intervals - 1).radial_error) in
  let limit = (last_interval_error result.coarse +. last_interval_error result.fine) /. 2. in
  let selected, _ = check Accuracy.Radial_component limit 1e12 in
  let half_step, _ = check ~half_step:true Accuracy.Radial_component limit 1e12 in
  let windows = verify_disagreements limit selected half_step in
  require ((List.hd (List.rev windows)).end_frame = total_intervals)
    "the report fixture should include a window that ends at the final saved frame";
  check_windows ~primary:limit ~comparison:1e12 windows []

let () =
  let verify (setup : Accuracy.setup) ~primary ~comparison =
    let sweep = Accuracy.sweep ~solver:setup.solver ~horizon:setup.horizon setup.shape in
    let measure = Accuracy.replay_disagreement_sweep sweep ~component:setup.kepler_component in
    let samples = measure ~primary ~comparison in
    let intervals = Accuracy.intervals setup.horizon in
    let metric = Accuracy.component_metric setup.kepler_component in
    let above (run : Accuracy.run) frame limit =
      abs_float (Materials.kilometers (Option.get (Accuracy.error_value metric run.readings.(frame)))) > limit in
    List.iter2 (fun resolution (row : Accuracy.replay_disagreement_sample) ->
      let result = Accuracy.compare { setup with resolution } in
      let count limit =
        let differing = ref 0 and both_above = ref 0 and both_within = ref 0 in
        for frame = 0 to intervals - 1 do
          let selected = above result.coarse frame limit and half_step = above result.fine frame limit in
          if selected <> half_step then incr differing
          else if selected then incr both_above
          else incr both_within
        done;
        !differing, !both_above, !both_within in
      require (row.resolution = resolution
               && (row.primary_intervals, row.primary_both_above_intervals, row.primary_both_within_intervals) = count primary
               && (row.comparison_intervals, row.comparison_both_above_intervals, row.comparison_both_within_intervals) = count comparison)
        "each sweep row should match all three tolerance counts in the raw replays")
      [ Accuracy.Steps_120; Steps_240; Steps_480 ] samples;
    let zero = measure ~primary:1e12 ~comparison:1e12 in
    require (List.for_all (fun (row : Accuracy.replay_disagreement_sample) ->
      row.primary_intervals = 0 && row.comparison_intervals = 0 &&
      row.primary_both_above_intervals = 0 && row.comparison_both_above_intervals = 0 &&
      row.primary_both_within_intervals = intervals && row.comparison_both_within_intervals = intervals) zero)
      "all measured intervals should count as both within when both limits are above the peaks";
    let orbits = Accuracy.orbits setup.horizon in
    let cost steps = match setup.solver with Rk4 -> 4 * orbits * steps | Leapfrog -> orbits * steps + 1 in
    let export ~cap ~primary ~comparison samples statuses =
      let setup = { setup with force_budget = cap; frame = Some 25 } in
      let csv = Accuracy_csv.render_replay_resolution_comparison setup ~primary ~comparison samples in
      let rows = String.split_on_char '\n' (String.trim csv) in
      let suffix = Accuracy_csv.share_cost_compare_tolerance_suffix (Some comparison)
        ^ Accuracy_csv.replay_half_step_suffix true ^ Accuracy_csv.replay_crossings_fragment in
      require (List.length rows = 4 && String.ends_with ~suffix:",force_cap_evaluations,cap_status,setup_query" (String.trim (List.hd rows)))
        "the resolution report should retain all three pairs and identify its cap and replay link columns";
      let check_row (sample : Accuracy.replay_disagreement_sample) status line =
        let steps = Accuracy.steps sample.resolution in
        match String.split_on_char ',' (String.trim line) with
        | [ shape; orbits; solver; component; first_limit; second_limit; selected; finer; first_count; second_count
          ; total; selected_work; finer_work; cap_value; reported_status; quoted_query ] ->
          require (shape = Accuracy.shape_key setup.shape && int_of_string orbits = Accuracy.orbits setup.horizon
                   && solver = Accuracy.solver_key setup.solver && component = Accuracy.position_component_key setup.kepler_component
                   && float_of_string first_limit = primary && float_of_string second_limit = comparison
                   && int_of_string selected = steps && int_of_string finer = 2 * steps
                   && int_of_string first_count = sample.primary_intervals && int_of_string second_count = sample.comparison_intervals
                   && int_of_string total = intervals && int_of_string selected_work = cost steps && int_of_string finer_work = cost (2 * steps)
                   && cap_value = Option.fold ~none:"" ~some:Int64.to_string cap && reported_status = status)
            "the CSV should preserve measured counts, full-run costs and exact cap status";
          let query = Scanf.sscanf quoted_query "%S" Fun.id in
          let search = List.hd (String.split_on_char '#' query) in
          require (String.ends_with ~suffix query &&
            Accuracy.from_query search = Some { setup with resolution = sample.resolution
              ; metric = Kepler_phase; component_tolerance_km = Some primary })
            "each resolution row should reopen its pair with both tolerances, the cap and the shared frame"
        | _ -> failwith "invalid resolution comparison CSV row" in
      List.iter2 (fun (sample, status) -> check_row sample status) (List.combine samples statuses) (List.tl rows) in
    export ~cap:(Some (Int64.of_int (cost 240))) ~primary ~comparison samples
      [ "both_within_cap"; "selected_step_only"; "both_over_cap" ];
    export ~cap:(Some Int64.max_int) ~primary ~comparison samples
      [ "both_within_cap"; "both_within_cap"; "both_within_cap" ];
    export ~cap:None ~primary:1e12 ~comparison:1e12 zero [ "no_cap"; "no_cap"; "no_cap" ] in
  verify { Accuracy.default with shape = High_eccentricity; horizon = Four_orbits; solver = Rk4
    ; kepler_component = Radial_component } ~primary:2e6 ~comparison:1e6;
  let setup = { Accuracy.default with shape = Mild_ellipse; horizon = Eight_orbits; solver = Leapfrog
    ; kepler_component = Transverse_component } in
  let pair = Accuracy.compare setup in
  let comparison = abs_float (Materials.kilometers pair.coarse.readings.(173).transverse_error) in
  verify setup ~primary:1e5 ~comparison

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; horizon = Four_orbits
    ; solver = Rk4; resolution = Steps_480; kepler_component = Radial_component; frame = Some 480 } in
  let leapfrog, rk4 = Accuracy.solver_sweeps ~horizon:setup.horizon setup.shape in
  let verify cap ~primary ~comparison =
    let setup = { setup with force_budget = cap } in
    let measure = Accuracy.replay_disagreement_sweep ~component:setup.kepler_component ~primary ~comparison in
    let by_solver = [ Accuracy.Leapfrog, measure leapfrog; Accuracy.Rk4, measure rk4 ] in
    let single solver samples =
      Accuracy_csv.render_replay_resolution_comparison { setup with solver } ~primary ~comparison samples
      |> String.split_on_char '\n' |> List.filter (fun line -> line <> "") in
    let reports = List.map (fun (solver, samples) -> single solver samples) by_solver in
    let old_suffix = Accuracy_csv.replay_crossings_fragment ^ "\"\r" in
    let comparison_row (sample : Accuracy.replay_disagreement_sample) line =
      require (String.ends_with ~suffix:old_suffix line) "each resolution row should have a replay link";
      let prefix = String.sub line 0 (String.length line - String.length old_suffix) in
      Printf.sprintf "%s%s\",%d,%d,%d,%d\r" prefix Accuracy_csv.replay_solver_comparison_fragment
        sample.primary_both_above_intervals sample.comparison_both_above_intervals
        sample.primary_both_within_intervals sample.comparison_both_within_intervals in
    let header = String.trim (List.hd (List.hd reports))
      ^ ",primary_both_above_intervals,comparison_both_above_intervals,primary_both_within_intervals,comparison_both_within_intervals\r" in
    let expected = header :: List.concat (List.map2 (fun (_, samples) report ->
      List.map2 comparison_row samples (List.tl report)) by_solver reports) in
    let export setup = Accuracy_csv.render_replay_solver_comparison setup ~primary ~comparison by_solver in
    let csv = export setup in
    require (List.length expected = 7 && csv = String.concat "\n" (expected @ [ "" ]))
      "the solver report should keep the resolution columns and append the agreement counts for each pair";
    require (csv = export { setup with solver = Leapfrog; resolution = Steps_120 })
      "the combined report should be independent of the selected solver and pair" in
  verify (Some 3840L) ~primary:2e6 ~comparison:1e6;
  verify None ~primary:1e12 ~comparison:1e12

let () =
  let cache = Accuracy.create_kepler_work_cache () in
  let setup = { Accuracy.default with horizon = Four_orbits; solver = Leapfrog; resolution = Steps_240
    ; metric = Kepler_phase; kepler_component = Radial_component; component_tolerance_km = Some 2e6; force_budget = Some 1920L } in
  let verify horizon component limit force_limit =
    let samples = Accuracy.exposure_by_eccentricity cache ~horizon ~component ~limit ~force_limit in
    require (Array.map (fun (sample : Accuracy.eccentricity_exposure_sample) -> sample.shape) samples
             = [| Circle; Mild_ellipse; Eccentric; High_eccentricity |])
      "the comparison should measure each supported eccentricity in order";
    Array.iter (fun (sample : Accuracy.eccentricity_exposure_sample) ->
      let study = Accuracy.kepler_horizon_study cache ~shape:sample.shape in
      let details = Accuracy.horizon_tolerance_plan study ~component ~limit ~force_limit in
      let row = Option.get (Array.find_opt (fun (row : Accuracy.horizon_tolerance_sample) -> row.horizon = horizon) details) in
      let check solver (result : Accuracy.exposure_fit) (fit : Accuracy.horizon_fit) =
        let run = result.exposure_run in
        require (run = fit.run) "the fixed-horizon study should choose the same planner run at every eccentricity";
        match result.exposure with
        | None -> require (fit.outcome = Above_work_cap) "the comparison should withhold only unaffordable measurements"
        | Some exposure ->
          let resolution = Accuracy.resolution_to_show run.steps in
          let replay = Accuracy.comparison (Accuracy.sweep ~solver ~horizon sample.shape) resolution in
          let forward = if Accuracy.steps resolution = run.steps then replay.coarse else replay.fine in
          let metric = Accuracy.component_metric component in
          let error sample = Materials.kilometers (Option.get (Accuracy.error_value metric sample)) in
          let count = ref 0 and total = Accuracy.intervals horizon in
          for frame = 0 to total - 1 do
            if abs_float (error forward.readings.(frame)) > limit then incr count
          done;
          let target = match Array.find_index (fun sample -> abs_float (error sample) > limit) forward.readings with
            | Some frame -> frame
            | None -> Accuracy.error_peak_frame metric forward in
          require (fit.outcome <> Above_work_cap && exposure.above_intervals = !count
                   && Accuracy.exposure_percent ~horizon exposure = 100. *. float_of_int !count /. float_of_int total
                   && (Accuracy.exposure_replay ~component run exposure).frame = target)
            "the share and replay target should match a direct count on the standalone trajectory" in
      check Leapfrog sample.leapfrog_exposure row.leapfrog_horizon;
      check Rk4 sample.rk4_exposure row.rk4_horizon) samples;
    samples in
  let samples = verify Four_orbits Radial_component 2e6 1920L in
  ignore (verify One_orbit Transverse_component 1000. 30720L);
  let capped = verify Eight_orbits Total 2e6 119L in
  let csv setup force_limit samples = Accuracy_csv.render_eccentricity_exposure setup ~limit:2e6 ~force_limit samples
    |> String.trim |> String.split_on_char '\n' |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  let columns = csv setup 1920L samples in
  let blanks = csv { setup with horizon = Eight_orbits; kepler_component = Total } 119L capped in
  require (List.length columns = 9 && List.for_all (fun row -> List.length row = 19) columns
           && List.for_all (fun row -> List.length row = 19 && List.nth row 8 = "above_work_cap"
                                      && List.for_all (String.equal "") (List.filteri (fun index _ -> index > 8) row)) (List.tl blanks))
    "the export should contain eight fixed-width records and leave unavailable measurements blank";
  match List.nth columns 5 with
  | [ "0.6"; "4"; "leapfrog"; "240"; "961"; "2000000"; "1920"; "radial"; "measured"; "340"; "480"; days; share
    ; "7"; "true"; "first_crossing"; "70"; "selected_step"; query ] ->
    require (float_of_string days = Accuracy.elapsed_days 340
             && float_of_string share = 100. *. 340. /. 480.
             && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some 70 })
      "the featured share should export its exact duration and first crossing replay"
  | _ -> failwith "invalid eccentricity exposure row"

let () =
  let cache = Accuracy.create_kepler_work_cache () in
  let setup = { Accuracy.default with shape = High_eccentricity; horizon = Four_orbits; solver = Rk4
    ; metric = Kepler_phase; kepler_component = Radial_component; component_tolerance_km = Some 2e6; force_budget = Some 1L } in
  let verify shape horizon component limit =
    let curves = Accuracy.exposure_by_force_cap cache ~shape ~horizon ~component ~limit in
    let study = Accuracy.kepler_horizon_study cache ~shape in
    let check solver points =
      let detail cap =
        let rows = Accuracy.horizon_tolerance_plan study ~component ~limit ~force_limit:(Int64.of_int cap) in
        let sample = Array.find_opt (fun (row : Accuracy.horizon_tolerance_sample) -> row.horizon = horizon) rows |> Option.get in
        if solver = Accuracy.Leapfrog then sample.leapfrog_horizon else sample.rk4_horizon in
      let check_cap cap =
        let fit = detail cap in
        let actual = Array.fold_left (fun current (point : Accuracy.exposure_breakpoint) ->
          if point.work_run.evaluations <= cap then Some point else current) None points in
        match actual, Accuracy.horizon_exposure ~component ~limit fit with
        | None, None -> ()
        | Some point, Some exposure ->
          require (point.work_run = fit.run && point.work_exposure = exposure)
            "each plateau should hold the detailed planner's selected run and exposure"
        | _ -> failwith "the curve should start at the first affordable candidate" in
      require (Array.length points >= 1 && Array.length points <= 4) "each solver has one to four thresholds";
      let first = Accuracy.force_evaluations solver horizon 120 in
      require (points.(0).work_run.evaluations = first) "the first threshold should use the cheapest tested resolution";
      Array.iteri (fun index (point : Accuracy.exposure_breakpoint) ->
        let work = point.work_run.evaluations in
        require ((detail (work - 1)).run.steps <> point.work_run.steps || index = 0)
          "a breakpoint after the first should change the resolution at its exact work count";
        if index > 0 then require (points.(index - 1).work_run.evaluations < work) "thresholds should rise strictly") points;
      List.iter (fun steps ->
        let work = Accuracy.force_evaluations solver horizon steps in
        List.iter check_cap [ work - 1; work; work + 1 ]) [ 120; 240; 480; 960 ];
      check_cap 50000 in
    check Leapfrog (fst curves);
    check Rk4 (snd curves);
    curves in
  let leapfrog, rk4 = verify setup.shape setup.horizon setup.kepler_component 2e6 in
  let circle = verify Circle Four_orbits Radial_component 2e6 in
  require (Array.length (fst circle) = 1 && Array.length (snd circle) = 1 && rk4.(0).work_exposure.above_intervals = 447)
    "the circular choices should stay fixed while the initial eccentric RK4 run crosses tolerance";
  ignore (verify Eccentric Eight_orbits Transverse_component 1000.);
  let csv = Accuracy_csv.render_force_exposure setup ~limit:2e6 (leapfrog, rk4) in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  require (List.length lines = 1 + Array.length leapfrog + Array.length rk4 && List.for_all (fun row -> List.length row = 19) lines)
    "the export should have one record per plateau start";
  match List.nth lines (1 + Array.length leapfrog) with
  | [ "0.8"; "4"; "rk4"; "120"; "1920"; "2000000"; "1920"; "radial"; "measured"; "447"; "480"; days; percent
    ; "5"; "true"; "first_crossing"; "25"; "selected_step"; query ] ->
    require (float_of_string days = Accuracy.elapsed_days 447 && float_of_string percent = 93.125
             && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with force_budget = Some 1920L; frame = Some 25 })
      "the export should preserve the threshold and first crossing rather than the current cap"
  | _ -> failwith "invalid work-cap exposure row"

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; horizon = Four_orbits; solver = Rk4; resolution = Steps_240
    ; metric = Kepler_phase; kepler_component = Radial_component; component_tolerance_km = Some 2e6
    ; max_above_percent = Some 43.125; force_budget = Some 1920L } in
  let parse = Accuracy.share_percent_of_key in
  require (parse " 0 " = Some 0. && parse "100" = Some 100. && parse "43.125" = Some 43.125
           && List.for_all (fun value -> parse value = None) [ ""; "-0.1"; "100.1"; "nan"; "inf" ])
    "the maximum should accept finite percentages including both endpoints";
  require (Accuracy.from_query (Accuracy.query setup) = Some setup
           && (Option.get (Accuracy.from_query "?accuracy=orbit-v1&maxAbovePct=10")).max_above_percent = None)
    "the selected maximum should round-trip only in the Kepler diagnostic";
  let horizon = setup.horizon and component = setup.kepler_component in
  let cache = Accuracy.create_kepler_work_cache () in
  let study = Accuracy.share_work_study cache ~horizon ~component ~limit:2e6 in
  let choices = List.map (fun maximum -> maximum, Accuracy.share_target_plan study ~maximum)
    [ 0.; 25.; 43.124; 43.125; 50.; 75.416; 75.417; 100. ] in
  let shapes = [| Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity |] in
  let total = Accuracy.intervals horizon in
  let percent count = 100. *. float_of_int count /. float_of_int total in
  Array.iteri (fun index shape ->
    let verify solver select =
      let sweep = Accuracy.sweep ~solver ~horizon shape in
      let measure steps =
        let resolution = Accuracy.resolution_to_show steps in
        let forward = Accuracy.comparison sweep resolution in
        let run = if Accuracy.steps resolution = steps then forward.coarse else forward.fine in
        let count = ref 0 in
        for frame = 0 to total - 1 do
          if abs_float (Materials.kilometers run.readings.(frame).radial_error) > 2e6 then incr count
        done;
        steps, !count in
      let runs = List.map measure [ 120; 240; 480; 960 ] in
      List.iter (fun (maximum, samples) ->
        let (steps, count), meets = match List.find_opt (fun (_, count) -> percent count <= maximum) runs with
          | Some first -> first, true
          | None -> List.hd (List.stable_sort (fun (_, a) (_, b) -> Int.compare a b) runs), false in
        let sample : Accuracy.eccentricity_share_sample = samples.(index) in
        let selected : Accuracy.share_fit = select sample in
        require (sample.shape = shape && selected.meets_share = meets && selected.chosen.work_run.steps = steps
                 && selected.chosen.work_exposure.above_intervals = count)
          "the target planner should minimize tested work using each full replay's measured share") choices in
    verify Leapfrog (fun (sample : Accuracy.eccentricity_share_sample) -> sample.leapfrog_share);
    verify Rk4 (fun (sample : Accuracy.eccentricity_share_sample) -> sample.rk4_share)) shapes;
  let exact = List.assoc 43.125 choices and below = List.assoc 43.124 choices in
  require (exact.(3).rk4_share.chosen.work_run.evaluations = 3840 && below.(3).rk4_share.chosen.work_run.evaluations = 7680
           && not exact.(3).leapfrog_share.meets_share && exact.(3).leapfrog_share.chosen.work_exposure.above_intervals = 362)
    "an exact share should admit the cheaper run and the fallback should report the smallest observed share";
  let export setup = Accuracy_csv.render_share_target setup ~limit:2e6 ~maximum:43.125 exact
    |> String.trim |> String.split_on_char '\n' |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  let lines = export setup in
  require (List.length lines = 9 && List.for_all (fun row -> List.length row = 18) lines
           && List.for_all (fun row -> List.nth row 12 = "" && List.nth row 13 = "") (List.tl (export { setup with force_budget = None })))
    "the CSV should keep the optional cap comparison and export all eight decisions";
  match List.nth lines 8 with
  | [ "0.8"; "4"; "rk4"; "240"; "3840"; "radial"; "2000000"; "43.125"; "meets_share"; "207"; "480"; "43.125"
    ; "1920"; "false"; "first_crossing"; "115"; "selected_step"; query ] ->
    require (Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some 115 })
      "the replay should preserve the target and current cap even when the chosen work exceeds it"
  | _ -> failwith "invalid share target row"

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; resolution = Steps_240; horizon = Four_orbits
    ; solver = Rk4; metric = Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6; max_above_percent = Some 50.; force_budget = Some 3840L } in
  let study = Accuracy.share_horizon_study (Accuracy.create_kepler_work_cache ()) ~shape:setup.shape
    ~component:setup.kepler_component ~limit:2e6 in
  let plan maximum force_limit = Accuracy.share_horizon_plan study ~maximum ~force_limit in
  let cases = List.map (fun (maximum, cap) -> maximum, cap, plan maximum (Int64.of_int cap))
    [ 50., 3840; 50., 3839; 43.125, 3840; 43.124, 3840; 100., 119; 0., 30720 ] in
  List.iteri (fun index horizon ->
    let verify solver choose =
      let total = Accuracy.intervals horizon in
      let sweep = Accuracy.sweep ~solver ~horizon setup.shape in
      let runs = List.map (fun steps ->
        let resolution = Accuracy.resolution_to_show steps in
        let forward = Accuracy.comparison sweep resolution in
        let run = if Accuracy.steps resolution = steps then forward.coarse else forward.fine in
        let count = ref 0 and first = ref None in
        Array.iteri (fun frame (reading : Accuracy.reading) ->
          if abs_float (Materials.kilometers reading.radial_error) > 2e6 then (
            if frame < total then incr count;
            if Option.is_none !first then first := Some frame)) run.readings;
        let replay = Option.value !first ~default:(Accuracy.error_peak_frame Radial run) in
        steps, Accuracy.force_evaluations solver horizon steps, !count, replay) [ 120; 240; 480; 960 ] in
      List.iter (fun (maximum, cap, results) ->
        let affordable = List.filter (fun (_, work, _, _) -> work <= cap) runs in
        let meets (_, _, count, _) = 100. *. float_of_int count /. float_of_int total <= maximum in
        let (steps, work, count, frame), status = match List.find_opt meets affordable, affordable with
          | Some first, _ -> first, Accuracy.Within_share_limits
          | None, [] -> List.hd runs, Above_share_work_cap
          | None, _ ->
            let compare (_, _, a, _) (_, _, b, _) = Int.compare a b in
            List.hd (List.stable_sort compare affordable), Outside_share_target in
        let sample : Accuracy.share_horizon_sample = results.(index) in
        let fit : Accuracy.share_horizon_fit = choose sample in
        let choice = fit.share_choice in
        require (sample.share_length = horizon && fit.share_outcome = status
                 && choice.work_run.steps = steps && choice.work_run.evaluations = work
                 && choice.work_exposure.above_intervals = count
                 && (Accuracy.exposure_replay ~component:setup.kepler_component choice.work_run choice.work_exposure).frame = frame)
          "each horizon decision should match an exhaustive scan of the tested resolutions") cases in
    verify Leapfrog (fun (row : Accuracy.share_horizon_sample) -> row.leapfrog_share_horizon);
    verify Rk4 (fun (row : Accuracy.share_horizon_sample) -> row.rk4_share_horizon))
    [ Accuracy.One_orbit; Four_orbits; Eight_orbits ];
  let sample = plan 50. 3840L and lower = plan 50. 3839L in
  require (Accuracy.longest_share_horizon sample Rk4 = Some Four_orbits
           && Accuracy.longest_share_horizon lower Rk4 = Some One_orbit
           && sample.(1).rk4_share_horizon.share_choice.work_exposure.above_intervals = 207
           && (plan 43.125 3840L).(1).rk4_share_horizon.share_outcome = Within_share_limits
           && (plan 43.124 3840L).(1).rk4_share_horizon.share_outcome = Outside_share_target)
    "the longest fit should follow the exact cap and percentage edges";
  let csv = Accuracy_csv.render_share_horizons setup ~limit:2e6 ~maximum:50. sample in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  require (List.length lines = 7 && List.for_all (fun row -> List.length row = 18) lines)
    "the export should preserve both solvers and all three orbit counts";
  match List.nth lines 4 with
  | [ "0.8"; "4"; "rk4"; "240"; "3840"; "radial"; "2000000"; "50"; "within_limits"; "207"; "480"; "43.125"
    ; "3840"; "true"; "first_crossing"; "115"; "selected_step"; query ] ->
    require (Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some 115 })
      "the run-length CSV should preserve every limit and the chosen horizon replay"
  | _ -> failwith "invalid share horizon row"

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; resolution = Steps_240; horizon = Four_orbits
    ; solver = Rk4; metric = Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6; max_above_percent = Some 50.; force_budget = Some 3840L } in
  let studies = Accuracy.share_horizon_studies (Accuracy.create_kepler_work_cache ()) ~component:setup.kepler_component ~limit:2e6 in
  let plans maximum force_limit = Array.map (fun (shape, study) ->
    shape, Accuracy.share_horizon_plan study ~maximum ~force_limit) studies in
  let compare maximum force_limit =
    let details = plans maximum force_limit in
    let summary = Accuracy.longest_share_by_eccentricity details in
    require (Array.map (fun (sample : Accuracy.eccentricity_share_horizon_sample) -> sample.shape) summary
             = [| Circle; Mild_ellipse; Eccentric; High_eccentricity |])
      "the share overview should retain the four tested eccentricities in order";
    Array.iteri (fun index (row : Accuracy.eccentricity_share_horizon_sample) ->
      let shape, plan = details.(index) in
      let longest select = Array.fold_left (fun best (sample : Accuracy.share_horizon_sample) ->
        let fit : Accuracy.share_horizon_fit = select sample in
        if fit.share_outcome = Within_share_limits then Some (sample.share_length, fit.share_choice) else best) None plan in
      let chosen = Option.map (fun (fit : Accuracy.longest_share_fit) -> fit.fit_length, fit.fit_choice) in
      require (row.shape = shape
               && chosen row.leapfrog_longest_share = longest (fun sample -> sample.leapfrog_share_horizon)
               && chosen row.rk4_longest_share = longest (fun sample -> sample.rk4_share_horizon))
        "each overview fit should preserve the longest qualifying decision and its least work") summary;
    summary in
  let demo = compare 50. 3840L and lower = compare 50. 3839L in
  require ((Option.get demo.(3).leapfrog_longest_share).fit_length = One_orbit
           && (Option.get demo.(3).rk4_longest_share).fit_length = Four_orbits
           && (Option.get lower.(3).rk4_longest_share).fit_length = One_orbit
           && (Option.get (compare 43.125 3840L).(3).rk4_longest_share).fit_length = Four_orbits
           && (Option.get (compare 43.124 3840L).(3).rk4_longest_share).fit_length = One_orbit)
    "the overview should use the exact share and work limits inclusively";
  let none = compare 100. 119L in
  require (Array.for_all (fun (row : Accuracy.eccentricity_share_horizon_sample) ->
    Option.is_none row.leapfrog_longest_share && Option.is_none row.rk4_longest_share) none)
    "no candidate above cap should be promoted into a longest fit";
  let export setup maximum rows = Accuracy_csv.render_longest_share_horizons setup ~limit:2e6 ~maximum rows
    |> String.trim |> String.split_on_char '\n' |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  let lines = export setup 50. demo and blank = export { setup with force_budget = Some 119L } 100. none in
  require (List.length lines = 9 && List.for_all (fun row -> List.length row = 18) lines
           && List.for_all (fun row -> List.length row = 18 && List.nth row 8 = "no_tested_fit"
             && List.nth row 12 = "119" && List.nth row 17 = "") (List.tl blank))
    "the export should keep the limits in all eight rows and leave missing replay data blank";
  match List.nth lines 8 with
  | [ "0.8"; "4"; "rk4"; "240"; "3840"; "radial"; "2000000"; "50"; "within_limits"; "207"; "480"; "43.125"
    ; "3840"; "true"; "first_crossing"; "115"; "selected_step"; query ] ->
    require (Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) = Some { setup with frame = Some 115 })
      "the exported longest fit should preserve the original detailed replay"
  | _ -> failwith "invalid longest share fit row"

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; resolution = Steps_240; horizon = Four_orbits
    ; solver = Rk4; metric = Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6; max_above_percent = Some 50.; force_budget = Some 3840L } in
  let studies = Accuracy.share_horizon_studies (Accuracy.create_kepler_work_cache ()) ~component:setup.kepler_component ~limit:2e6 in
  let verify study force_limit =
    let curves = Accuracy.share_horizon_curve study ~force_limit in
    let verify_solver solver points =
      let details maximum = Accuracy.share_horizon_plan study ~maximum ~force_limit in
      let check maximum =
        let predicted = Array.fold_left (fun horizon (point : Accuracy.share_horizon_breakpoint) ->
          if point.minimum_percent <= maximum then Some point.qualified.fit_length else horizon) None points in
        require (predicted = Accuracy.longest_share_horizon (details maximum) solver)
          "each plateau should match the detailed planner at the same exact share target" in
      List.iter check [ 0.; 0.001; 25.; 50.; 75.; 99.999; 100. ];
      Array.iteri (fun index (point : Accuracy.share_horizon_breakpoint) ->
        let fit = point.qualified in
        let sample = Array.find_opt (fun (row : Accuracy.share_horizon_sample) -> row.share_length = fit.fit_length)
          (details point.minimum_percent) |> Option.get in
        let chosen = if solver = Accuracy.Leapfrog then sample.leapfrog_share_horizon else sample.rk4_share_horizon in
        require (chosen.share_outcome = Within_share_limits && chosen.share_choice = fit.fit_choice
                 && point.minimum_percent = Accuracy.exposure_percent ~horizon:fit.fit_length fit.fit_choice.work_exposure
                 && Int64.of_int fit.fit_choice.work_run.evaluations <= force_limit)
          "each transition should preserve the least-work choice at its inclusive threshold";
        check point.minimum_percent;
        if point.minimum_percent > 0. then (
          let below = Float.next_after point.minimum_percent neg_infinity in
          check below;
          require (Accuracy.longest_share_horizon (details below) solver <> Some fit.fit_length)
            "the next smaller threshold should leave that horizon unavailable");
        if index > 0 then (
          let previous = points.(index - 1) in
          require (previous.minimum_percent < point.minimum_percent
                   && Accuracy.orbits previous.qualified.fit_length < Accuracy.orbits fit.fit_length)
            "thresholds and orbit counts should increase strictly";
          check (0.5 *. (point.minimum_percent +. previous.minimum_percent)))) points in
    verify_solver Leapfrog (fst curves);
    verify_solver Rk4 (snd curves);
    curves in
  Array.iter (fun (_, study) -> List.iter (fun cap -> ignore (verify study cap)) [ 119L; 3839L; 3840L; 30720L ]) studies;
  let _, circle = studies.(0) and _, eccentric = studies.(3) in
  let circle_leapfrog, circle_rk4 = verify circle 3840L in
  require (Array.length circle_leapfrog = 1 && Array.length circle_rk4 = 1
           && circle_leapfrog.(0).qualified.fit_length = Eight_orbits && circle_rk4.(0).minimum_percent = 0.)
    "equally affordable zero-share horizons should retain only the longest";
  let leapfrog, rk4 = verify eccentric 3840L in
  let _, lower = verify eccentric 3839L in
  require (Array.length leapfrog = 3 && Array.length rk4 = 3 && Array.length lower = 2
           && rk4.(1).minimum_percent = 43.125 && rk4.(2).minimum_percent = 95.625)
    "the high-eccentricity curve should expose exact transitions and omit over-cap horizons";
  let csv = Accuracy_csv.render_share_horizon_curve setup ~limit:2e6 (leapfrog, rk4) in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  require (List.length lines = 7 && List.for_all (fun row -> List.length row = 18) lines
           && List.nth (List.hd lines) 7 = "minimum_share_target_percent")
    "the export should identify the exact breakpoint targets";
  match List.nth lines 5 with
  | [ "0.8"; "4"; "rk4"; "240"; "3840"; "radial"; "2000000"; "43.125"; "within_limits"; "207"; "480"; "43.125"
    ; "3840"; "true"; "first_crossing"; "115"; "selected_step"; query ] ->
    require (Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) =
             Some { setup with frame = Some 115; max_above_percent = Some 43.125 })
      "the CSV link should apply the exact threshold and preserve the cap and replay"
  | _ -> failwith "invalid longest-fit threshold row"

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; resolution = Steps_120; horizon = Eight_orbits
    ; solver = Rk4; metric = Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6; max_above_percent = Some 50.; force_budget = Some 1L } in
  let cache = Accuracy.create_kepler_work_cache () in
  let study = Accuracy.share_horizon_study cache ~shape:setup.shape ~component:setup.kepler_component ~limit:2e6 in
  List.iter (fun horizon ->
    let verify solver points =
      let total = Accuracy.intervals horizon in
      let sweep = Accuracy.sweep ~solver ~horizon setup.shape in
      let runs = List.map (fun steps ->
        let resolution = Accuracy.resolution_to_show steps in
        let forward = Accuracy.comparison sweep resolution in
        let run = if Accuracy.steps resolution = steps then forward.coarse else forward.fine in
        let count = ref 0 in
        for frame = 0 to total - 1 do
          if abs_float (Materials.kilometers run.readings.(frame).radial_error) > 2e6 then incr count
        done;
        Accuracy.force_evaluations solver horizon steps, !count) [ 120; 240; 480; 960 ] in
      let check cap =
        let affordable = List.filter (fun (work, _) -> work <= cap) runs in
        let expected = List.nth_opt (List.stable_sort (fun (_, a) (_, b) -> Int.compare a b) affordable) 0 in
        let actual = Array.fold_left (fun best (point : Accuracy.exposure_breakpoint) ->
          let work = point.work_run.evaluations in
          if work <= cap then Some (work, point.work_exposure.above_intervals) else best) None points in
        require (actual = expected) "each cap should use the smallest affordable measured share with ties favoring less work" in
      List.iter (fun (work, _) -> List.iter check [ work - 1; work; work + 1 ]) runs;
      check 50000;
      Array.iteri (fun index (point : Accuracy.exposure_breakpoint) ->
        if index > 0 then (
          let previous = points.(index - 1) in
          require (previous.work_run.evaluations < point.work_run.evaluations
                   && previous.work_exposure.above_intervals > point.work_exposure.above_intervals)
            "higher work should be exported only when it strictly lowers the share")) points in
    let leapfrog, rk4 = Accuracy.share_cap_curve study ~horizon in
    verify Leapfrog leapfrog;
    verify Rk4 rk4) [ Accuracy.One_orbit; Four_orbits; Eight_orbits ];
  let circle = Accuracy.share_horizon_study cache ~shape:Circle ~component:setup.kepler_component ~limit:2e6 in
  let circle_leapfrog, circle_rk4 = Accuracy.share_cap_curve circle ~horizon:Eight_orbits in
  require (Array.length circle_leapfrog = 1 && Array.length circle_rk4 = 1
           && circle_leapfrog.(0).work_exposure.above_intervals = 0 && circle_rk4.(0).work_exposure.above_intervals = 0)
    "work increases that preserve a zero share should keep the first point";
  let leapfrog, rk4 = Accuracy.share_cap_curve study ~horizon:setup.horizon in
  let csv = Accuracy_csv.render_share_cap_curve setup ~limit:2e6 (leapfrog, rk4) in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  require (List.length lines = 1 + Array.length leapfrog + Array.length rk4
           && List.for_all (fun row -> List.length row = 18) lines)
    "the CSV should contain the exact cap and minimum share for each improvement";
  match List.nth lines (1 + Array.length leapfrog) with
  | [ "0.8"; "8"; "rk4"; "120"; "3840"; "radial"; "2000000"; "95.625"; "within_limits"; "918"; "960"; "95.625"
    ; "3840"; "true"; "first_crossing"; "25"; "selected_step"; query ] ->
    require (Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) =
             Some { setup with frame = Some 25; max_above_percent = Some 95.625; force_budget = Some 3840L })
      "the replay query should apply both exact limits at the selected point"
  | _ -> failwith "invalid work and share curve row"

let () =
  let component = Accuracy.Radial_component and limit = 2e6 in
  let cache = Accuracy.create_kepler_work_cache () in
  let studies = Accuracy.share_horizon_studies cache ~component ~limit in
  let setup = { Accuracy.default with shape = High_eccentricity; horizon = Eight_orbits
    ; metric = Kepler_phase; kepler_component = component; component_tolerance_km = Some limit } in
  List.iter (fun horizon ->
    let reference = Accuracy.share_work_study cache ~horizon ~component ~limit in
    Array.iteri (fun shape_index (_, study) ->
      let leapfrog, rk4 = Accuracy.share_cap_curve study ~horizon |> Accuracy.share_work_thresholds in
      let verify points pick =
        let check maximum =
          let expected : Accuracy.share_fit = pick (Accuracy.share_target_plan reference ~maximum).(shape_index) in
          let actual = Accuracy.required_work_at_target points ~horizon ~maximum in
          require (actual = (if expected.meets_share then Some expected.chosen else None))
            "each inverse threshold should match the planner at the selected target" in
        List.iter check [ 0.; 50.; 100. ];
        Array.iteri (fun index (point : Accuracy.exposure_breakpoint) ->
          let minimum = Accuracy.exposure_percent ~horizon point.work_exposure in
          require (Accuracy.required_work_at_target points ~horizon ~maximum:minimum = Some point)
            "each threshold should include its exact sampled share";
          if index > 0 then (
            let previous = points.(index - 1) in
            require (previous.work_exposure.above_intervals < point.work_exposure.above_intervals
                     && previous.work_run.evaluations > point.work_run.evaluations)
              "each threshold should allow less work as the share becomes more permissive");
          if minimum > 0. then check (Float.next_after minimum neg_infinity);
          if minimum < 100. then check (Float.next_after minimum infinity)) points in
      verify leapfrog (fun (sample : Accuracy.eccentricity_share_sample) -> sample.leapfrog_share);
      verify rk4 (fun (sample : Accuracy.eccentricity_share_sample) -> sample.rk4_share)) studies)
    [ Accuracy.One_orbit; Four_orbits; Eight_orbits ];
  let curves = Accuracy.share_cap_curve (snd studies.(3)) ~horizon:setup.horizon in
  let leapfrog, rk4 = Accuracy.share_work_thresholds curves in
  let csv = Accuracy_csv.render_share_cap_curve ~by_target:true setup ~limit curves in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map String.trim |> List.tl in
  require (List.length lines = Array.length leapfrog + Array.length rk4)
    "the inverse CSV should include every strict improvement";
  List.iter2 (fun line (point : Accuracy.exposure_breakpoint) ->
    match String.split_on_char ',' line with
    | [ "0.8"; "8"; _; _; work; "radial"; "2000000"; target; "within_limits"; count; "960"; _; cap; "true"; _; frame; _; quoted ] ->
      let query = Scanf.sscanf quoted "%S" Fun.id |> String.split_on_char '#' in
      require (int_of_string work = point.work_run.evaluations && work = cap
               && int_of_string count = point.work_exposure.above_intervals
               && float_of_string target = Accuracy.exposure_percent ~horizon:setup.horizon point.work_exposure)
        "inverse rows should preserve exact cap and share in ascending target order";
      (match query with
       | [ query; "accuracy-work-by-share" ] ->
         let replay = Option.get (Accuracy.from_query query) in
         require (replay.max_above_percent = Some (float_of_string target)
                  && replay.force_budget = Some (Int64.of_string cap) && replay.frame = Some (int_of_string frame))
           "inverse export should restore both limits, frame, and view"
       | _ -> failwith "inverse export should link directly to the inverse view")
    | _ -> failwith "invalid required work threshold row") lines (Array.to_list leapfrog @ Array.to_list rk4)

let () =
  let setup = { Accuracy.default with shape = High_eccentricity; resolution = Steps_120; horizon = Eight_orbits
    ; solver = Rk4; metric = Kepler_phase; kepler_component = Radial_component
    ; component_tolerance_km = Some 2e6; max_above_percent = Some 50.; force_budget = Some 3840L } in
  let cache = Accuracy.create_kepler_work_cache () in
  let study = Accuracy.share_horizon_study cache ~shape:setup.shape ~component:setup.kepler_component ~limit:2e6 in
  let plan maximum = Accuracy.share_horizon_requirements study ~maximum in
  let exact = 100. *. 11. /. 960. in
  let cases = List.map (fun maximum -> maximum, plan maximum) [ 0.; exact; 43.125; 50.; 100. ] in
  List.iteri (fun index horizon ->
    let verify solver choose =
      let total = Accuracy.intervals horizon in
      let sweep = Accuracy.sweep ~solver ~horizon setup.shape in
      let runs = List.map (fun steps ->
        let resolution = Accuracy.resolution_to_show steps in
        let forward = Accuracy.comparison sweep resolution in
        let run = if Accuracy.steps resolution = steps then forward.coarse else forward.fine in
        let count = ref 0 in
        for frame = 0 to total - 1 do
          if abs_float (Materials.kilometers run.readings.(frame).radial_error) > 2e6 then incr count
        done;
        Accuracy.force_evaluations solver horizon steps, !count) [ 120; 240; 480; 960 ] in
      List.iter (fun (maximum, results) ->
        let fits (_, count) = 100. *. float_of_int count /. float_of_int total <= maximum in
        let (work, count), meets = match List.find_opt fits runs with
          | Some cheapest -> cheapest, true
          | None -> List.hd (List.stable_sort (fun (_, a) (_, b) -> Int.compare a b) runs), false in
        let row : Accuracy.share_horizon_requirement = results.(index) in
        let fit : Accuracy.share_fit = choose row in
        require (row.required_length = horizon && fit.meets_share = meets
                 && fit.chosen.work_run.evaluations = work && fit.chosen.work_exposure.above_intervals = count)
          "required work should agree with every tested resolution and preserve the cheapest tie") cases in
    verify Leapfrog (fun (row : Accuracy.share_horizon_requirement) -> row.leapfrog_required);
    verify Rk4 (fun (row : Accuracy.share_horizon_requirement) -> row.rk4_required)) [ Accuracy.One_orbit; Four_orbits; Eight_orbits ];
  let sample = plan 50. in
  require (sample.(0).rk4_required.chosen.work_run.evaluations = 960
           && sample.(1).rk4_required.chosen.work_run.evaluations = 3840
           && sample.(2).rk4_required.chosen.work_run.evaluations = 15360
           && not sample.(1).leapfrog_required.meets_share && not sample.(2).leapfrog_required.meets_share
           && (plan (Float.next_after exact neg_infinity)).(2).rk4_required.chosen.work_run.evaluations = 30720)
    "a stricter share should cross the exact eighth-orbit work boundary";
  let csv = Accuracy_csv.render_share_horizon_requirements setup ~limit:2e6 ~maximum:50. sample in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  require (List.length lines = 7 && List.for_all (fun row -> List.length row = 18) lines
           && List.nth (List.nth lines 3) 8 = "closest_tested" && List.nth (List.nth lines 3) 12 = "3840")
    "the CSV should keep the current cap on a diagnostic row";
  match List.nth lines 6 with
  | [ "0.8"; "8"; "rk4"; "480"; "15360"; "radial"; "2000000"; "50"; "meets_share"; "11"; "960"; _
    ; "15360"; "true"; "first_crossing"; "836"; "selected_step"; query ] ->
    require (Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) =
             Some { setup with resolution = Steps_480; frame = Some 836; force_budget = Some 15360L })
      "a fit should apply the required cap to the exact replay"
  | _ -> failwith "invalid required cap row"

let () =
  let limit = 2e6 and maximum = 50. and component = Accuracy.Radial_component in
  let cache = Accuracy.create_kepler_work_cache () in
  let studies = Accuracy.share_horizon_studies cache ~component ~limit in
  let lengths = [| Accuracy.One_orbit; Four_orbits; Eight_orbits |] in
  let plan maximum = Accuracy.share_requirements_by_eccentricity studies ~maximum in
  List.iter (fun maximum ->
    let results = plan maximum in
    require (Array.to_list (Array.map fst results) = [ Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity ])
      "the required-cap comparison should include each eccentricity in order";
    Array.iteri (fun index horizon ->
      let reference = Accuracy.share_work_study cache ~horizon ~component ~limit |> Accuracy.share_target_plan ~maximum in
      Array.iteri (fun shape_index (shape, samples) ->
        let row : Accuracy.share_horizon_requirement = samples.(index) in
        let expected : Accuracy.eccentricity_share_sample = reference.(shape_index) in
        require (shape = expected.shape && row.required_length = horizon
                 && row.leapfrog_required = expected.leapfrog_share && row.rk4_required = expected.rk4_share)
          "each required cap and diagnostic should match the single-length planner") results) lengths)
    [ 0.; 100. *. 11. /. 960.; maximum; 100. ];
  let results = plan maximum in
  let setup = { Accuracy.default with metric = Kepler_phase; kepler_component = component
    ; component_tolerance_km = Some limit; max_above_percent = Some maximum } in
  let split csv = String.trim csv |> String.split_on_char '\n' |> List.map String.trim in
  List.iter (fun force_budget ->
    let setup = { setup with force_budget } in
    let rows = Accuracy_csv.render_share_requirements_by_eccentricity setup ~limit ~maximum results |> split |> List.tl in
    let single_shape_rows = Array.to_list results |> List.concat_map (fun (shape, samples) ->
      Accuracy_csv.render_share_horizon_requirements { setup with shape } ~limit ~maximum samples |> split |> List.tl) in
    require (List.length rows = 24 && rows = single_shape_rows)
      "the complete export should include every shape and length and match the single-shape export";
    List.iter (fun line ->
      match String.split_on_char ',' line with
      | [ shape; length; solver; steps; work; "radial"; "2000000"; "50"; status; _; _; _; cap; _; _; frame; column; query ] ->
        let shown = Accuracy.resolution_to_show (int_of_string steps) in
        let expected_cap = if status = "meets_share" then Some (Int64.of_string work) else force_budget in
        require (cap = Option.fold ~none:"" ~some:Int64.to_string expected_cap
                 && column = (if Accuracy.steps shown = int_of_string steps then "selected_step" else "half_step")
                 && Accuracy.from_query (Scanf.sscanf query "%S" Fun.id) =
                    Some { setup with shape = Option.get (Accuracy.shape_of_key shape)
                      ; horizon = Option.get (Accuracy.horizon_of_key length); solver = Accuracy.solver_of_key solver
                      ; resolution = shown; force_budget = expected_cap; frame = Some (int_of_string frame) })
          "every exported row should restore its shape, length, work cap, and frame"
      | _ -> failwith "invalid required cap comparison row") rows) [ None; Some 3840L ]

let () =
  let component = Accuracy.Radial_component and limit = 2e6 and horizon = Accuracy.Eight_orbits in
  let cache = Accuracy.create_kepler_work_cache () in
  let study shape = Accuracy.share_horizon_study cache ~shape ~component ~limit in
  let frontier = Accuracy.share_cap_curve (study High_eccentricity) ~horizon in
  let targets baseline stricter = Option.get (Accuracy.share_target_pair ~baseline ~stricter) in
  let compare baseline stricter = Accuracy.compare_share_work frontier ~horizon (targets baseline stricter) in
  let work = Option.map (fun (point : Accuracy.exposure_breakpoint) -> point.work_run.evaluations) in
  let leapfrog, rk4 = compare 50. 1. in
  require (leapfrog.baseline_run = None && leapfrog.stricter_run = None && leapfrog.additional_evaluations = None
           && work rk4.baseline_run = Some 15360 && work rk4.stricter_run = Some 30720
           && rk4.additional_evaluations = Some 15360)
    "the comparison should report the difference only when both targets have tested fits";
  let leapfrog_relaxed, rk4_relaxed = compare 100. 50. in
  require (work leapfrog_relaxed.baseline_run = Some 961 && leapfrog_relaxed.stricter_run = None
           && leapfrog_relaxed.additional_evaluations = None && rk4_relaxed.additional_evaluations = Some 11520)
    "a baseline-only fit should retain its work and have no delta";
  let exact = 100. *. 11. /. 960. in
  require ((snd (compare 50. exact)).additional_evaluations = Some 0
           && (snd (compare 50. (Float.next_after exact neg_infinity))).additional_evaluations = Some 15360
           && (snd (compare 50. 50.)).additional_evaluations = Some 0)
    "the comparison should include exact boundaries and equal targets";
  let circular = Accuracy.share_cap_curve (study Circle) ~horizon in
  let circular_lf, circular_rk4 = Accuracy.compare_share_work circular ~horizon (targets 100. 0.) in
  require (circular_lf.additional_evaluations = Some 0 && circular_rk4.additional_evaluations = Some 0)
    "a plateau should cost zero additional work";
  require (Accuracy.share_target_pair ~baseline:50. ~stricter:51. = None
           && Accuracy.share_target_pair ~baseline:infinity ~stricter:0. = None
           && Accuracy.share_target_pair ~baseline:50. ~stricter:(-1.) = None)
    "a pair should require finite, ordered percentages";
  let targets = targets 50. 1. in
  let setup = { Accuracy.default with shape = High_eccentricity; horizon; metric = Kepler_phase
    ; kepler_component = component; component_tolerance_km = Some limit; share_targets = Some targets
    ; force_budget = Some 3840L } in
  require (Accuracy.from_query (Accuracy.query setup) = Some setup
           && Accuracy.from_query (Accuracy.query { setup with share_targets = None } ^ "&baselineAbovePct=50") =
                Some { setup with share_targets = None }
           && Accuracy.from_query (Accuracy.query { setup with share_targets = None } ^ "&baselineAbovePct=50&stricterAbovePct=60") =
                Some { setup with share_targets = None })
    "setup links should restore a valid pair and ignore incomplete or reversed targets";
  let csv = Accuracy_csv.render_share_work_comparison setup ~limit targets (leapfrog, rk4) in
  let lines = String.split_on_char '\n' (String.trim csv) |> List.map (fun line -> String.split_on_char ',' (String.trim line)) in
  match lines with
  | [ header; missing;
      [ "0.8"; "8"; "rk4"; "radial"; "2000000"; "50"; "1"; "960"; "both_fit"; "15360"
      ; "480"; "15360"; "11"; "836"; "selected_step"; baseline
      ; "960"; "30720"; "0"; "957"; "half_step"; stricter; "100" ] ] ->
    require (List.length header = 23 && List.length missing = 23 && List.nth missing 8 = "neither_tested_fit"
             && List.for_all ((=) "") (List.filteri (fun i _ -> i > 8) missing))
      "unavailable fits should keep their CSV work and replay fields empty";
    let check quoted maximum cap frame =
      match Scanf.sscanf quoted "%S" Fun.id |> String.split_on_char '#' with
      | [ query; "accuracy-share-cost" ] ->
        require (Accuracy.from_query query = Some { setup with solver = Rk4; resolution = Steps_480
          ; max_above_percent = Some maximum; force_budget = Some cap; frame = Some frame })
          "each replay should apply its limit and cap and preserve the target pair"
      | _ -> failwith "missing share comparison replay fragment" in
    check baseline 50. 15360L 836;
    check stricter 1. 30720L 957
  | _ -> failwith "invalid stricter share comparison CSV"

let () =
  let cache = Accuracy.create_kepler_work_cache () in
  let component = Accuracy.Radial_component and limit = 2e6 in
  let studies = Accuracy.share_horizon_studies cache ~component ~limit in
  let targets baseline stricter = Option.get (Accuracy.share_target_pair ~baseline ~stricter) in
  List.iter (fun horizon ->
    let reference = Accuracy.share_work_study cache ~horizon ~component ~limit in
    List.iter (fun (baseline, stricter) ->
      let expected_baseline = Accuracy.share_target_plan reference ~maximum:baseline in
      let expected_stricter = Accuracy.share_target_plan reference ~maximum:stricter in
      let samples = Accuracy.compare_share_work_by_eccentricity studies ~horizon (targets baseline stricter) in
      require (Array.to_list (Array.map (fun (row : Accuracy.eccentricity_share_cost) -> row.shape) samples)
               = [ Accuracy.Circle; Mild_ellipse; Eccentric; High_eccentricity ])
        "the cost sweep should keep all four eccentricities in order";
      Array.iteri (fun index (sample : Accuracy.eccentricity_share_cost) ->
        let affordable (fit : Accuracy.share_fit) = if fit.meets_share then Some fit.chosen else None in
        let first = expected_baseline.(index) and second = expected_stricter.(index) in
        let check baseline stricter (cost : Accuracy.share_work_comparison) =
          let difference = match affordable baseline, affordable stricter with
            | Some a, Some b -> Some (b.work_run.evaluations - a.work_run.evaluations)
            | _ -> None in
          require (cost.baseline_run = affordable baseline && cost.stricter_run = affordable stricter
                   && cost.additional_evaluations = difference)
            "each cost must match the exact fits from the single-target planner" in
        check first.leapfrog_share second.leapfrog_share sample.leapfrog_cost;
        check first.rk4_share second.rk4_share sample.rk4_cost) samples)
      [ 100., 50.; 50., 50.; 50., 1.; 50., 100. *. 11. /. 960.; 0., 0. ])
    [ Accuracy.One_orbit; Four_orbits; Eight_orbits ];
  let horizon = Accuracy.Eight_orbits and targets = targets 100. 50. in
  let samples = Accuracy.compare_share_work_by_eccentricity studies ~horizon targets in
  require (samples.(0).rk4_cost.additional_evaluations = Some 0
           && samples.(2).leapfrog_cost.additional_evaluations = Some 2880
           && samples.(3).leapfrog_cost.additional_evaluations = None
           && samples.(3).rk4_cost.additional_evaluations = Some 11520)
    "eight orbits should distinguish zero, missing fits, and added work";
  let setup = { Accuracy.default with shape = High_eccentricity; horizon; metric = Kepler_phase
    ; kepler_component = component; component_tolerance_km = Some limit } in
  let lines csv = csv |> String.trim |> String.split_on_char '\n' |> List.map String.trim |> List.tl in
  let csv = Accuracy_csv.render_share_work_cost_sweep setup ~limit targets samples |> lines in
  let per_shape = Array.to_list samples |> List.concat_map (fun (sample : Accuracy.eccentricity_share_cost) ->
    Accuracy_csv.render_share_work_comparison { setup with shape = sample.shape } ~limit targets
      (sample.leapfrog_cost, sample.rk4_cost) |> lines) in
  require (List.length csv = 8 && csv = per_shape) "the sweep must reproduce each selected-shape CSV row";
  match String.split_on_char ',' (List.nth csv 4) with
  | [ "0.6"; "8"; "leapfrog"; "radial"; "2000000"; "100"; "50"; "960"; "both_fit"; "2880"
    ; "120"; "961"; _; _; _; _; "480"; "3841"; "467"; "220"; "selected_step"; replay; percent ] ->
    require (float_of_string percent = 100. *. 2880. /. 961.) "the fractional percentage should round-trip";
    let query = Scanf.sscanf replay "%S" Fun.id |> String.split_on_char '#' |> List.hd in
    require (Accuracy.from_query query = Some { setup with shape = Eccentric; solver = Leapfrog; resolution = Steps_480
      ; max_above_percent = Some 50.; share_targets = Some targets; force_budget = Some 3841L; frame = Some 220 })
      "a cross-shape link should restore the row eccentricity, target pair and replay"
  | _ -> failwith "invalid eccentricity cost sweep CSV row"

let () =
  let cache = Accuracy.create_kepler_work_cache () in
  let component = Accuracy.Radial_component and limit = 2e6 in
  let studies = Accuracy.share_horizon_studies cache ~component ~limit in
  let targets = Option.get (Accuracy.share_target_pair ~baseline:100. ~stricter:50.) in
  let data = Accuracy.compare_share_work_by_length studies targets in
  let lengths = [ Accuracy.One_orbit; Four_orbits; Eight_orbits ] in
  require (Array.to_list (Array.map fst data) = lengths) "the comparison should keep the three supported orbit counts in order";
  Array.iter (fun (horizon, samples) ->
    require (samples = Accuracy.compare_share_work_by_eccentricity studies ~horizon targets)
      "switching comparison axes should preserve the same solver decisions") data;
  let rows = Array.map (fun (horizon, samples) ->
    let selected : Accuracy.eccentricity_share_cost = samples.(3) in
    horizon, selected) data in
  require (Array.to_list (Array.map (fun (_, (row : Accuracy.eccentricity_share_cost)) ->
    row.leapfrog_cost.additional_evaluations, row.rk4_cost.additional_evaluations) rows)
    = [ Some 840, Some 480; None, Some 1920; None, Some 11520 ])
    "the eccentric reference orbit should distinguish the extra work and missing fits across all lengths";
  let setup = { Accuracy.default with shape = High_eccentricity; horizon = Eight_orbits; metric = Kepler_phase
    ; kepler_component = component; component_tolerance_km = Some limit; share_targets = Some targets } in
  let csv = Accuracy_csv.render_share_work_cost_lengths setup ~limit targets rows in
  let split csv = csv |> String.trim |> String.split_on_char '\n' |> List.map String.trim |> List.tl in
  let without_fragments line =
    String.split_on_char ',' line |> List.map (fun field ->
      match String.index_opt field '#' with
      | Some anchor -> String.sub field 0 anchor ^ "\""
      | None -> field) in
  let records = split csv in
  let expected = Array.to_list rows |> List.concat_map (fun (horizon, (row : Accuracy.eccentricity_share_cost)) ->
    Accuracy_csv.render_share_work_comparison { setup with horizon } ~limit targets (row.leapfrog_cost, row.rk4_cost)
    |> split |> List.map without_fragments) in
  require (List.length records = 6 && List.map without_fragments records = expected)
    "the run-length export should include the exact six selected-shape rows";
  match String.split_on_char ',' (List.nth records 3) with
  | [ "0.8"; "4"; "rk4"; "radial"; "2000000"; "100"; "50"; "480"; "both_fit"; "1920"
    ; "120"; "1920"; _; _; _; _; "240"; "3840"; "207"; "115"; "selected_step"; replay; "100" ] ->
    (match Scanf.sscanf replay "%S" Fun.id |> String.split_on_char '#' with
     | [ query; "accuracy-share-cost-by-length" ] ->
       require (Accuracy.from_query query = Some { setup with horizon = Four_orbits; solver = Rk4; resolution = Steps_240
         ; max_above_percent = Some 50.; force_budget = Some 3840L; frame = Some 115 })
         "the export should restore the four-orbit replay and preserve both targets"
     | _ -> failwith "missing run-length comparison fragment")
  | _ -> failwith "invalid run-length cost comparison CSV row"

let () =
  let component = Accuracy.Radial_component and limit = 2e6 in
  let studies = Accuracy.share_horizon_studies (Accuracy.create_kepler_work_cache ()) ~component ~limit in
  let setup = { Accuracy.default with metric = Kepler_phase; kepler_component = component } in
  let lines csv = csv |> String.trim |> String.split_on_char '\n' |> List.map String.trim in
  List.iter (fun (baseline, stricter) ->
    let targets = Option.get (Accuracy.share_target_pair ~baseline ~stricter) in
    let comparisons = Accuracy.compare_share_work_by_length studies targets in
    let export setup = Accuracy_csv.render_share_work_cost_grid setup ~limit targets comparisons in
    let csv = export setup in
    let records = lines csv in
    let header = String.split_on_char ',' (List.hd records) in
    require (List.length header = 23 && List.nth header 21 = "stricter_setup_query"
             && List.nth header 22 = "force_evaluation_increase_percent")
      "the new percentage column should follow all existing fields";
    let expected = Array.to_list comparisons |> List.concat_map (fun (horizon, samples) ->
      Accuracy_csv.render_share_work_cost_sweep { setup with horizon } ~limit targets samples |> lines |> List.tl) in
    require (List.length records = 25 && List.tl records = expected)
      "the full export should preserve exactly eight decisions at each of the three lengths";
    require (export { setup with shape = High_eccentricity; horizon = Eight_orbits; solver = Rk4; resolution = Steps_480
                    ; force_budget = Some 3840L; max_above_percent = Some 50.; frame = Some 836 } = csv)
      "selecting a comparison row or replay should leave the complete export unchanged";
    let keys = List.tl records |> List.map (fun line ->
      let row = String.split_on_char ',' line |> Array.of_list in
      require (Array.length row = List.length header) "every row should have the full schema";
      if row.(8) = "both_fit" then (
        let baseline = float_of_string row.(11) and stricter = float_of_string row.(17) in
        let expected = 100. *. (stricter -. baseline) /. baseline in
        require (float_of_string row.(22) = expected && (expected <> 0. || row.(22) = "0"))
          "the exported numeric percentage should match both evaluation counts, including zero")
      else require (row.(22) = "") "missing fits should leave the percentage empty";
      row.(0), row.(1), row.(2)) in
    require (List.length (List.sort_uniq compare keys) = 24) "each shape, length, and solver should occur once")
    [ 100., 50.; 50., 1.; 50., 100. *. 11. /. 960. ]

let () =
  let limit = 2e6 and component = Accuracy.Radial_component in
  let studies = Accuracy.share_horizon_studies (Accuracy.create_kepler_work_cache ()) ~component ~limit in
  let compare ~baseline ~stricter =
    let targets = Option.get (Accuracy.share_target_pair ~baseline ~stricter) in
    Accuracy.compare_share_work_by_length studies targets in
  let data = compare ~baseline:100. ~stricter:50. in
  let leapfrog, rk4 = Accuracy.summarize_share_costs data in
  let work extra_evaluations baseline_evaluations = { Accuracy.extra_evaluations; baseline_evaluations } in
  let locations (summary : Accuracy.share_cost_summary) = List.map fst summary.largest_cases in
  require (leapfrog.largest_increase = Some (work 2880 961)
           && locations leapfrog = [ Accuracy.Eight_orbits, Eccentric ]
           && leapfrog.baseline_only = [ Accuracy.Four_orbits, High_eccentricity; Eight_orbits, High_eccentricity ]
           && leapfrog.neither_fits = []
           && rk4.largest_increase = Some (work 11520 3840)
           && locations rk4 = [ Accuracy.Eight_orbits, High_eccentricity ]
           && rk4.baseline_only = [] && rk4.neither_fits = [])
    "highlights should find each solver's maximum and list all missing fits";
  let equal_lf, equal_rk4 = compare ~baseline:100. ~stricter:100. |> Accuracy.summarize_share_costs in
  List.iter (fun (summary : Accuracy.share_cost_summary) ->
    require (Option.map (fun (point : Accuracy.share_cost_increase) -> point.extra_evaluations) summary.largest_increase = Some 0
             && summary.largest_cases = []
             && summary.baseline_only = [] && summary.neither_fits = [])
      "zero-cost paired fits should not be listed as positive increases") [ equal_lf; equal_rk4 ];
  let stricter_lf, _ = compare ~baseline:50. ~stricter:1. |> Accuracy.summarize_share_costs in
  require (stricter_lf.neither_fits = [ Accuracy.Four_orbits, High_eccentricity; Eight_orbits, High_eccentricity ])
    "the summary should distinguish a missing baseline from a missing stricter fit";
  let _, samples = data.(2) in
  let example = samples.(3) in
  let missing : Accuracy.share_work_comparison =
    { baseline_run = None; stricter_run = None; additional_evaluations = None } in
  let tied = [| Accuracy.Eight_orbits,
    [| { example with shape = Eccentric; leapfrog_cost = missing }; { example with leapfrog_cost = missing } |] |] in
  let no_pairs, ties = Accuracy.summarize_share_costs tied in
  require (no_pairs.largest_increase = None && no_pairs.largest_cases = [] && List.length no_pairs.neither_fits = 2
           && locations ties = [ Accuracy.Eight_orbits, Eccentric; Eight_orbits, High_eccentricity ])
    "all positive ties should be retained while a solver with no paired fits has no maximum case";
  let relative_lf, relative_rk4 = Accuracy.summarize_share_costs ~rank_by:Percentage_increase data in
  require (relative_lf.largest_cases = [ (Accuracy.One_orbit, High_eccentricity), work 840 121 ]
           && relative_rk4.largest_cases = [ (Accuracy.Eight_orbits, High_eccentricity), work 11520 3840 ]
           && relative_lf.baseline_only = leapfrog.baseline_only && relative_lf.neither_fits = leapfrog.neither_fits)
    "relative ranking should use the baseline evaluation count and preserve missing fits";
  let short_runs = Array.sub data 0 2 in
  let _, relative_ties = Accuracy.summarize_share_costs ~rank_by:Percentage_increase short_runs in
  require (relative_ties.largest_cases =
    [ (Accuracy.One_orbit, High_eccentricity), work 480 480; (Accuracy.Four_orbits, High_eccentricity), work 1920 1920 ])
    "different work counts at the same exact ratio should tie";
  let _, short = data.(0) and _, long = data.(2) in
  let percent cost = Option.map Accuracy.share_cost_percent (Accuracy.share_cost_increase cost) in
  require (percent short.(3).leapfrog_cost = Some (100. *. 840. /. 121.)
           && percent long.(3).rk4_cost = Some 300.
           && percent long.(0).rk4_cost = Some 0.
           && percent long.(3).leapfrog_cost = None)
    "chart values should use the baseline denominator and distinguish zero from an unavailable comparison";
  let margin cap cost = Accuracy.stricter_work_cap_margin ~force_cap:cap cost in
  require (margin (Some 3840L) short.(3).leapfrog_cost = Some 2879L
           && margin (Some 3840L) long.(1).rk4_cost = Some 0L
           && margin (Some 3840L) long.(2).leapfrog_cost = Some (-1L)
           && margin (Some 3840L) long.(3).rk4_cost = Some (-11520L)
           && margin (Some 3840L) long.(3).leapfrog_cost = None
           && margin None long.(3).rk4_cost = None
           && margin (Some Int64.max_int) long.(3).rk4_cost = Some (Int64.sub Int64.max_int 15360L))
    "work cap margins should use the stricter fit and preserve exact surplus, equality, shortfall, and absence";
  let matches filter force_cap comparison = Accuracy.share_cost_matches ~filter ~force_cap comparison in
  let boundary = long.(2).leapfrog_cost and missing = long.(3).leapfrog_cost in
  require (matches Stricter_over_cap (Some 3840L) boundary
           && matches Stricter_within_cap (Some 3841L) boundary
           && not (matches Stricter_over_cap (Some 3841L) boundary)
           && not (matches Stricter_within_cap None boundary)
           && not (matches Stricter_over_cap None boundary)
           && not (matches Stricter_missing (Some 3840L) boundary)
           && matches Stricter_missing None missing
           && not (matches Stricter_over_cap (Some 3840L) missing)
           && matches All_results None missing)
    "cap filters should classify individual stricter results, including equality and missing fits"

let () =
  let component = Accuracy.Radial_component and limit = 2e6 in
  let targets = Option.get (Accuracy.share_target_pair ~baseline:100. ~stricter:50.) in
  let cache = Accuracy.create_kepler_work_cache () in
  let data = Accuracy.share_horizon_studies cache ~component ~limit
    |> fun studies -> Accuracy.compare_share_work_by_length studies targets in
  let setup = { Accuracy.default with metric = Kepler_phase; kepler_component = component } in
  let rows csv = String.trim csv |> String.split_on_char '\n'
    |> List.map (fun line -> String.split_on_char ',' (String.trim line) |> Array.of_list) in
  let read_replay cell =
    let query = Scanf.sscanf cell "%S" Fun.id |> String.split_on_char '#' |> List.hd in
    Option.get (Accuracy.from_query query) in
  let regular = Accuracy_csv.render_share_work_cost_grid setup ~limit targets data |> rows in
  let counts (row : Accuracy.share_cost_cap_counts) = row.within_cap, row.over_cap, row.missing_fits in
  List.iter (fun (cap, expected) ->
    let leapfrog, rk4 = Accuracy.summarize_share_cost_caps ~force_cap:cap data in
    require ((counts leapfrog, counts rk4) = expected)
      "the cap summary should count each solver across all lengths and eccentricities")
    [ Some 3840L, ((9, 1, 2), (11, 1, 0))
    ; Some 3841L, ((10, 0, 2), (11, 1, 0))
    ; Some 15360L, ((10, 0, 2), (12, 0, 0))
    ; Some 1L, ((0, 10, 2), (0, 12, 0))
    ; None, ((0, 0, 2), (0, 0, 0)) ];
  let steps = Accuracy.share_cost_cap_steps data in
  let costs = List.tl regular |> List.filter_map (fun row -> int_of_string_opt row.(17))
    |> List.sort_uniq Int.compare |> Array.of_list in
  require (Array.map (fun (step : Accuracy.share_cost_cap_step) -> step.cap_evaluations) steps = costs)
    "the cap curve should have one ordered step at every distinct fitted cost";
  Array.iteri (fun i (step : Accuracy.share_cost_cap_step) ->
    let cap = Int64.of_int step.cap_evaluations in
    let leapfrog, rk4 = Accuracy.summarize_share_cost_caps ~force_cap:(Some cap) data in
    let previous_lf, previous_rk = if i = 0 then 0, 0 else steps.(i - 1).leapfrog_within, steps.(i - 1).rk4_within in
    let below_lf, below_rk = Accuracy.summarize_share_cost_caps ~force_cap:(Some (Int64.pred cap)) data in
    require (step.leapfrog_within = leapfrog.within_cap && step.rk4_within = rk4.within_cap
             && previous_lf = below_lf.within_cap && previous_rk = below_rk.within_cap
             && Accuracy.share_cost_cap_total_at ~force_cap:cap steps = leapfrog.within_cap + rk4.within_cap
             && Accuracy.share_cost_cap_total_at ~force_cap:(Int64.pred cap) steps = previous_lf + previous_rk)
      "the step should count all tied fits at the exact cap and exclude them one evaluation below") steps;
  let comparison_grid = Accuracy.share_horizon_studies cache ~component ~limit:1e6
    |> fun studies -> Accuracy.compare_share_work_by_length studies targets in
  let comparison = Accuracy.share_cost_cap_steps comparison_grid in
  let count steps force_cap = Accuracy.share_cost_cap_total_at ~force_cap steps in
  Array.iter (fun (step : Accuracy.share_cost_cap_step) ->
    let cap = Int64.of_int step.cap_evaluations in
    require (count comparison cap <= count steps cap)
      "a smaller tolerance should never admit more fits at the same cap")
    (Array.append steps comparison);
  require (count comparison 3840L < count steps 3840L)
    "the tighter radial tolerance should change the affordable counts in the example";
  let reverse values = Array.init (Array.length values) (fun index -> values.(Array.length values - 1 - index)) in
  let reordered = Array.map (fun (horizon, samples) -> horizon, reverse samples) (reverse comparison_grid) in
  let exported_cases force_cap limit grid =
    Accuracy_csv.render_share_work_cost_grid ~force_cap setup ~limit targets grid |> rows |> List.tl in
  let exported_status row =
    match row.(25) with
    | "at_cap" | "spare" -> "within_cap", row.(17)
    | "short" -> "over_cap", row.(17)
    | _ -> "no_tested_fit", "" in
  let model_status = function
    | Accuracy.Within_cap work -> "within_cap", string_of_int work
    | Accuracy.Over_cap work -> "over_cap", string_of_int work
    | Accuracy.No_tested_fit -> "no_tested_fit", "" in
  List.iter (fun force_cap ->
    let primary = exported_cases force_cap limit data and comparison = exported_cases force_cap 1e6 comparison_grid in
    let expected = List.combine primary comparison |> List.filter_map (fun (left, right) ->
      let primary = exported_status left and comparison = exported_status right in
      if fst primary = fst comparison then None
      else Some (left.(0), left.(1), left.(2), primary, comparison)) in
    let changes = Accuracy.compare_share_cost_cap_changes ~force_cap ~primary:data ~comparison:reordered in
    let actual = List.map (fun (row : Accuracy.share_cost_cap_change) ->
        Accuracy.shape_key row.change_shape, string_of_int (Accuracy.orbits row.change_horizon),
        Accuracy.solver_key row.change_solver, model_status row.primary_status, model_status row.comparison_status) changes in
    require (actual = expected)
      "individual changes should match the exact statuses and costs in both standalone reports";
    let snapshot = { setup with horizon = Accuracy.Eight_orbits; frame = Some 500 } in
    let export = Accuracy_csv.render_share_cost_cap_changes snapshot ~limit ~compare_tolerance:1e6 ~force_cap targets changes |> rows in
    require (Array.length (List.hd export) = 14 && (List.hd export).(13) = "setup_query"
             && List.length export = List.length expected + 1)
      "the changed cases export should write one row for each displayed difference";
    List.iter2 (fun (shape, orbits, solver, (primary, primary_work), (comparison, comparison_work)) row ->
      require (Array.length row = 14 && Array.sub row 0 13 =
        [| shape; orbits; solver; "radial"; "100"; "50"; Int64.to_string force_cap; "2000000";
           primary; primary_work; "1000000"; comparison; comparison_work |])
        "changed case rows should record exact work and settings, with blank missing work";
      let query = Scanf.sscanf row.(13) "%S" Fun.id in
      let replay = read_replay row.(13) in
      require (String.ends_with ~suffix:("&capCompareTolKm=1000000" ^ Accuracy_csv.share_cost_cap_changes_fragment) query
               && Accuracy.shape_key replay.shape = shape && string_of_int (Accuracy.orbits replay.horizon) = orbits
               && Accuracy.solver_key replay.solver = solver && replay.force_budget = Some force_cap
               && replay.component_tolerance_km = Some limit && replay.share_targets = Some targets
               && replay.frame = Some (min 500 (Accuracy.intervals replay.horizon)))
        "changed case links should reopen the exact comparison at a frame the case supports")
      expected (List.tl export))
    [ 1L; 3840L; 3841L; 15360L; Int64.max_int ];
  require (Accuracy.compare_share_cost_cap_changes ~force_cap:3840L ~primary:data ~comparison:data = [])
    "equal tolerances should produce no cap status changes";
  require (List.length (Accuracy_csv.render_share_cost_cap_changes setup ~limit ~compare_tolerance:limit ~force_cap:3840L targets [] |> rows) = 1)
    "an empty change report should contain only the header";
  let missing_only = Array.map (fun (horizon, samples) ->
    let without_fit (comparison : Accuracy.share_work_comparison) = { comparison with stricter_run = None } in
    horizon, Array.map (fun (sample : Accuracy.eccentricity_share_cost) ->
      { sample with leapfrog_cost = without_fit sample.leapfrog_cost; rk4_cost = without_fit sample.rk4_cost }) samples) data in
  require (Accuracy.share_cost_cap_steps missing_only = [||] && Accuracy.share_cost_cap_steps [||] = [||])
    "the cap curve should be empty when there are no stricter fits";
  let case_count = List.length regular - 1 in
  let threshold_setup = Option.get (Accuracy.from_query
    "?accuracy=orbit-v1&eccentricity=0.8&steps=120&orbits=8&solver=rk4&axis=force&objective=energy&diagnostic=kepler-phase&component=radial&maxAbovePct=43.125&frame=25") in
  List.iter (fun comparison_cap ->
    let selected = { threshold_setup with force_budget = comparison_cap } in
    let report = Accuracy_csv.render_share_cost_cap_thresholds selected ~limit ~case_count targets steps |> rows in
    let header = List.hd report in
    require (Array.length header = 13 && header.(0) = "cap_force_evaluations"
             && header.(11) = "comparison_force_cap" && header.(12) = "setup_query"
             && List.length report = Array.length steps + 1)
      "the threshold export should record one row per exact cap";
    List.iter2 (fun (step : Accuracy.share_cost_cap_step) row ->
      let cap = Int64.of_int step.cap_evaluations in
      let leapfrog, rk4 = Accuracy.summarize_share_cost_caps ~force_cap:(Some cap) data in
      let counts = [| step.cap_evaluations; leapfrog.within_cap; rk4.within_cap; leapfrog.within_cap + rk4.within_cap
                    ; leapfrog.over_cap + rk4.over_cap; leapfrog.missing_fits + rk4.missing_fits; case_count |] in
      require (Array.length row = 13 && Array.sub row 0 7 = Array.map string_of_int counts
               && Array.sub row 7 5 = [| "radial"; "2000000"; "100"; "50"; Option.fold ~none:"" ~some:Int64.to_string comparison_cap |])
        "the threshold CSV should hold exact counts, comparison settings, and the original cap";
      let query = Scanf.sscanf row.(12) "%S" Fun.id in
      require (String.ends_with ~suffix:Accuracy_csv.share_cost_cap_curve_fragment query
               && read_replay row.(12) = { selected with component_tolerance_km = Some limit; share_targets = Some targets
                                                       ; force_budget = Some cap })
        "links should restore the comparison and current replay frame at the exact threshold")
      (Array.to_list steps) (List.tl report)) [ None; Some 3840L; Some Int64.max_int ];
  require (List.length (Accuracy_csv.render_share_cost_cap_thresholds threshold_setup ~limit ~case_count targets [||] |> rows) = 1)
    "the empty threshold export should contain only the header";
  let compared = Accuracy_csv.render_share_cost_cap_thresholds ~compare_tolerance:1000000.25 threshold_setup
    ~limit ~case_count targets steps |> rows in
  List.iter (fun row ->
    let query = Scanf.sscanf row.(12) "%S" Fun.id in
    require (String.ends_with ~suffix:("&capCompareTolKm=1000000.25" ^ Accuracy_csv.share_cost_cap_curve_fragment) query)
      "primary threshold replay links should preserve the comparison tolerance") (List.tl compared);
  List.iter (fun force_cap ->
    let exported = Accuracy_csv.render_share_work_cost_grid ~force_cap setup ~limit targets data |> rows in
    let header = List.hd exported in
    require (List.length exported = 25 && Array.length header = 26 && Array.sub header 0 23 = List.hd regular
             && Array.sub header 23 3 = [| "comparison_force_cap"; "stricter_cap_margin_evaluations"; "stricter_cap_status" |])
      "the cap export should append three columns to the complete grid";
    List.iter2 (fun plain row ->
      require (Array.length row = 26 && row.(23) = Int64.to_string force_cap) "each row should record the exact cap";
      Array.iteri (fun index cell ->
        if (index = 15 || index = 21) && cell <> "" then
          require (read_replay row.(index) = { (read_replay cell) with force_budget = Some force_cap })
            "each cap replay should keep its recorded trajectory and the comparison cap"
        else require (row.(index) = cell) "the cap report should preserve measured values and missing replays") plain;
      if row.(17) = "" then
        require (row.(24) = "" && row.(25) = "no_tested_fit") "a missing fit should have no numerical margin"
      else (
        let margin = Int64.sub force_cap (Int64.of_string row.(17)) in
        let status = if margin = 0L then "at_cap" else if margin > 0L then "spare" else "short" in
        require (row.(24) = Int64.to_string margin && row.(25) = status) "each export should carry the signed margin and its status"))
      (List.tl regular) (List.tl exported)) [ 3840L; 3841L; Int64.max_int ];
  let _, samples = data.(2) in
  let one : Accuracy.eccentricity_share_cost = samples.(2) and two : Accuracy.eccentricity_share_cost = samples.(3) in
  let visible = [| Accuracy.Eight_orbits, one.shape, Some one.leapfrog_cost, None
                ; Accuracy.Eight_orbits, two.shape, None, Some two.rk4_cost |] in
  let view_suffix = "&shareCostMetric=percent&shareCostFilter=over#accuracy-share-cost-sweep" in
  let report = Accuracy_csv.render_visible_share_work_costs { setup with force_budget = Some 3840L }
    ~limit ~view_suffix targets visible |> rows in
  (match report with
   | [ header; first; second ] ->
     require (Array.length header = 26 && first.(0) = "0.6" && first.(2) = "leapfrog"
              && second.(0) = "0.8" && second.(2) = "rk4"
              && Array.sub first 23 3 = [| "3840"; "-1"; "short" |]
              && Array.sub second 23 3 = [| "3840"; "-11520"; "short" |])
       "the visible report should include just the selected solver cells with their margins";
     List.iter (fun row ->
       List.iter (fun index ->
         let link = Scanf.sscanf row.(index) "%S" Fun.id in
         require (String.ends_with ~suffix:view_suffix link && (read_replay row.(index)).force_budget = Some 3840L)
           "visible replays should preserve the filter, chart measure and cap") [ 15; 21 ]) [ first; second ]
   | _ -> failwith "invalid visible work-cost report");
  let missing = [| Accuracy.Eight_orbits, two.shape, Some two.leapfrog_cost, None |] in
  let view_suffix = "&shareCostFilter=missing#accuracy-share-cost-by-length" in
  match Accuracy_csv.render_visible_share_work_costs setup ~limit ~view_suffix targets missing |> rows with
  | [ _; row ] ->
    require (Array.sub row 23 3 = [| ""; ""; "no_tested_fit" |] && row.(21) = ""
             && (read_replay row.(15)).force_budget = None)
      "a filtered missing fit should retain a blank cap and an available baseline replay"
  | _ -> failwith "invalid missing-fit report"
