open Orbit

let require condition message = if not condition then failwith message
let near tolerance a b = abs_float (a -. b) <= tolerance

let test_geometry () =
  let covered = Transit.covered_fraction ~planet_ratio:0.1 in
  require (covered ~separation:1.1 = 0. && covered ~separation:2. = 0.
           && near 1e-14 (covered ~separation:0.9) 0.01
           && near 1e-14 (covered ~separation:0.) 0.01)
    "nonoverlapping discs should block no light and a fully interior disc should block its area";
  let partial = covered ~separation:1. in
  require (partial > 0. && partial < 0.01
           && covered ~separation:1.05 < partial
           && covered ~separation:(1.1 -. 1e-7) < 1e-8)
    "the overlap must decrease continuously to zero across partial contact";
  require (near 1e-14 (Transit.covered_fraction ~planet_ratio:1. ~separation:1.)
             ((2. /. 3.) -. (sqrt 3. /. (2. *. Float.pi)))
           && Transit.covered_fraction ~planet_ratio:1.2 ~separation:0.1 = 1.)
    "equal radii and complete stellar coverage should match the analytic areas"

let test_orbit () =
  let orbit = Transit.trajectory () in
  let observe radius tilt = Transit.observe orbit { Transit.default with radius; tilt } in
  let full = observe Jupiter Edge_on in
  let radius = Transit.planet_radius Jupiter in
  let depth = (radius /. Transit.star_radius) ** 2. in
  let times = Option.get full.moments in
  let omega = sqrt (Physics.gravity *. 1.001 /. (0.05 ** 3.)) in
  let duration = 2. *. asin ((radius +. Transit.star_radius) /. 0.05) *. 8766. /. omega in
  require (Array.length full.samples = Transit.intervals + 1 && times.deepest = Transit.midpoint
           && full.kind = Full && near 1e-12 full.depth depth
           && near 0.003 times.duration_hours duration
           && times.ingress < times.deepest && times.egress > times.deepest)
    "the solved edge-on transit must match the analytic depth and duration";
  require (full.samples.(times.ingress - 1).flux = 1.
           && full.samples.(times.egress + 1).flux = 1.
           && full.samples.(times.ingress).flux < 1. && full.samples.(times.egress).flux < 1.)
    "jump targets must be the first and last dimmed samples";
  Array.iteri (fun frame (sample : Transit.reading) ->
    require (near 1e-7 sample.flux full.samples.(Transit.intervals - frame).flux)
      "the circular edge-on light curve must be symmetric") full.samples;
  let small = observe Small Edge_on and large = observe Large Edge_on and tilted = observe Jupiter Two in
  require (near 1e-12 small.depth (0.6 *. 0.6 *. depth) && near 1e-12 large.depth (1.4 *. 1.4 *. depth)
           && tilted.kind = Full && near 1e-12 tilted.depth depth
           && (Option.get tilted.moments).duration_hours < times.duration_hours)
    "depth scales with area and a shorter full chord keeps the same maximum dimming";
  List.iter (fun radius ->
    let grazing = observe radius Five_half and miss = observe radius Eight in
    require (grazing.kind = Grazing && grazing.depth > 0.
             && grazing.depth < (observe radius Edge_on).depth
             && (Option.get grazing.moments).duration_hours < times.duration_hours
             && miss.kind = Miss && miss.depth = 0. && miss.moments = None
             && Array.for_all (fun (sample : Transit.reading) -> sample.flux = 1.) miss.samples)
      "viewing angle must distinguish a grazing dip from a miss")
    [ Transit.Small; Jupiter; Large ]

(* Independent vertical strips through the overlap. Integrate intensity along each
   strip analytically, then sum the strips across the projected planet. *)
let strip_depth ratio separation =
  let width = min 1. (separation +. ratio) -. max (-1.) (separation -. ratio) in
  let start = max (-1.) (separation -. ratio) in
  let steps = 8192 in
  let step = width /. float_of_int steps in
  let sum = ref 0. in
  for i = 0 to steps - 1 do
    let x = start +. (float_of_int i +. 0.5) *. step in
    let star_chord = 1. -. x *. x in
    let radial = x -. separation in
    let planet_chord = ratio *. ratio -. radial *. radial in
    let height = sqrt (min star_chord planet_chord) in
    let arc = asin (min 1. (height /. sqrt star_chord)) in
    let meridian = height *. sqrt (max 0. (star_chord -. height *. height)) +. star_chord *. arc in
    sum := !sum +. (0.8 *. height) +. (0.6 *. meridian)
  done;
  !sum *. step /. (0.8 *. Float.pi)

let test_limb_darkening () =
  let orbit = Transit.trajectory () in
  let observe radius tilt brightness = Transit.observe orbit { Transit.default with radius; tilt; brightness } in
  let ratio = Transit.planet_radius Jupiter /. Transit.star_radius in
  let uniform = observe Jupiter Edge_on Uniform in
  let full = observe Jupiter Edge_on Limb_darkening in
  let central_mu = (2. /. 3.) *. (1. -. ((1. -. ratio *. ratio) ** 1.5)) in
  let central_depth = (0.4 *. ratio *. ratio +. 0.6 *. central_mu) /. 0.8 in
  require (Transit.intensity Uniform 1. = 1. && Transit.intensity Limb_darkening 0. = 1.
           && near 1e-14 (Transit.intensity Limb_darkening 1.) 0.4
           && near 1e-7 full.depth central_depth && full.depth > uniform.depth
           && full.samples.(210).flux > full.samples.(Transit.midpoint).flux)
    "the darker limb should produce a rounded, deeper central transit with the analytic normalization";
  let grazing = observe Jupiter Five_half Limb_darkening in
  let deepest = (Option.get grazing.moments).deepest in
  let separation = Physics.norm grazing.samples.(deepest).sky /. Transit.star_radius in
  require (grazing.kind = Grazing && grazing.depth < grazing.uniform_depth
           && near 1e-8 grazing.depth (strip_depth ratio separation))
    "the grazing dip should block less light and agree with an independent integration";
  List.iter (fun radius ->
    List.iter (fun tilt ->
      let uniform = observe radius tilt Uniform and dark = observe radius tilt Limb_darkening in
      require (dark.kind = uniform.kind && dark.moments = uniform.moments && dark.uniform_depth = uniform.depth)
        "limb darkening must preserve the geometry and contact times";
      Array.iteri (fun frame (sample : Transit.reading) ->
        require (sample.uniform_flux = uniform.samples.(frame).flux
                 && sample.sky = uniform.samples.(frame).sky
                 && sample.flux >= 0.97 && sample.flux <= 1.
                 && (uniform.samples.(frame).flux < 1. || sample.flux = 1.)
                 && near 1e-7 sample.flux dark.samples.(Transit.intervals - frame).flux)
          "both curves share a symmetric geometric transit and remain on the chart scale")
        dark.samples)
      [ Transit.Edge_on; Two; Five_half; Eight ])
    [ Transit.Small; Jupiter; Large ]

let test_radius_fit () =
  let orbit = Transit.trajectory () in
  let fit radius tilt brightness =
    let setup = { Transit.default with radius; tilt; brightness } in
    let observation = Transit.observe orbit setup in
    let fitted = Option.get (Transit.fit_radius ~fit_method:Deepest orbit observation) in
    let expected = Transit.planet_radius radius /. Transit.planet_radius Jupiter in
    let match_model, other =
      match brightness with
      | Transit.Uniform -> fitted.uniform, fitted.limb_darkened
      | Transit.Limb_darkening -> fitted.limb_darkened, fitted.uniform
    in
    require (near 1e-10 match_model.jupiter_radii expected)
      "the assumed observing model should recover the simulated radius";
    let flux = other.flux in
    let deepest = (Option.get observation.moments).deepest in
    require (near 1e-10 flux.(deepest) observation.samples.(deepest).flux
             && Array.exists Fun.id (Array.mapi (fun frame value ->
               abs_float (value -. observation.samples.(frame).flux) > 0.00001) flux))
      "the alternate fitted curve should match the deepest sample and differ along the chord";
    fitted
  in
  let full = fit Jupiter Edge_on Limb_darkening and grazing = fit Jupiter Five_half Limb_darkening in
  require (full.uniform.jupiter_radii > 1.11 && full.uniform.jupiter_radii < 1.13
           && grazing.uniform.jupiter_radii < 1.)
    "assuming a uniform star should overestimate a central radius and underestimate a grazing one";
  List.iter (fun radius ->
    List.iter (fun tilt ->
      List.iter (fun brightness -> ignore (fit radius tilt brightness)) [ Transit.Uniform; Limb_darkening ])
      [ Transit.Edge_on; Two; Five_half ])
    [ Transit.Small; Jupiter; Large ];
  List.iter (fun brightness ->
    let miss = Transit.observe orbit { Transit.default with tilt = Eight; brightness } in
    require (Transit.fit_radius ~fit_method:Deepest orbit miss = None
             && Transit.fit_radius ~fit_method:Whole_curve orbit miss = None
             && Transit.fit_radius ~fit_method:Radius_and_angle orbit miss = None)
      "a flat curve should not produce a radius")
    [ Transit.Uniform; Limb_darkening ]

let test_whole_curve_fit () =
  let orbit = Transit.trajectory () in
  let for_profiles radius tilt brightness =
    let observation = Transit.observe orbit { Transit.default with radius; tilt; brightness } in
    let depth = Option.get (Transit.fit_radius ~fit_method:Deepest orbit observation)
    and whole = Option.get (Transit.fit_radius ~fit_method:Whole_curve orbit observation) in
    let matching = match brightness with Transit.Uniform -> whole.uniform | Limb_darkening -> whole.limb_darkened in
    let expected = Transit.planet_radius radius /. Transit.planet_radius Jupiter in
    require (near 1e-7 matching.jupiter_radii expected && matching.rms_ppm < 0.001
             && whole.uniform.rms_ppm <= depth.uniform.rms_ppm +. 1e-9
             && whole.limb_darkened.rms_ppm <= depth.limb_darkened.rms_ppm +. 1e-9)
      "the full fit should recover the simulated radius and improve the overall residuals";
    let check_rms (fit : Transit.fit) =
      let sum = ref 0. in
      Array.iteri (fun i flux ->
        let diff = flux -. observation.samples.(i).flux in
        sum := !sum +. diff *. diff) fit.flux;
      require (near 1e-9 fit.rms_ppm (1e6 *. sqrt (!sum /. float_of_int (Transit.intervals + 1))))
        "the displayed RMS must use every saved sample and the actual plotted curve"
    in
    check_rms whole.uniform;
    check_rms whole.limb_darkened;
    observation, depth, whole
  in
  List.iter (fun radius ->
    List.iter (fun tilt ->
      List.iter (fun brightness -> ignore (for_profiles radius tilt brightness)) [ Transit.Uniform; Limb_darkening ])
      [ Transit.Edge_on; Two; Five_half ])
    [ Transit.Small; Jupiter; Large ];
  let observation, depth, whole = for_profiles Jupiter Edge_on Limb_darkening in
  let deepest = (Option.get observation.moments).deepest in
  require (whole.uniform.rms_ppm < depth.uniform.rms_ppm -. 10.
           && abs_float (whole.uniform.flux.(deepest) -. observation.samples.(deepest).flux) > 0.0001)
    "the fit should be able to trade a peak match for a better whole-curve residual";
  (* Independently sweep uniform-disc models across the size range containing the minimum. *)
  for i = 1 to 200 do
    let ratio = float_of_int i *. 0.01 *. Transit.planet_radius Jupiter /. Transit.star_radius in
    let sum = Array.fold_left (fun total (sample : Transit.reading) ->
      let separation = Physics.norm sample.sky /. Transit.star_radius in
      let flux = 1. -. Transit.covered_fraction ~planet_ratio:ratio ~separation in
      let diff = flux -. sample.flux in
      total +. diff *. diff) 0. observation.samples in
    let error = 1e6 *. sqrt (sum /. float_of_int (Transit.intervals + 1)) in
    require (whole.uniform.rms_ppm <= error +. 1e-6)
      "the refined estimate should improve on the independent radius sweep"
  done

let test_geometry_fit () =
  let orbit = Transit.trajectory () in
  List.iter (fun radius ->
    List.iter (fun (tilt, expected_angle) ->
      List.iter (fun brightness ->
        let observation = Transit.observe orbit { Transit.default with radius; tilt; brightness } in
        let fits = Option.get (Transit.fit_radius ~fit_method:Radius_and_angle orbit observation) in
        let matching, alternate =
          match brightness with
          | Transit.Uniform -> fits.uniform, fits.limb_darkened
          | Transit.Limb_darkening -> fits.limb_darkened, fits.uniform
        in
        let expected_radius = Transit.planet_radius radius /. Transit.planet_radius Jupiter in
        require (near 1e-5 matching.jupiter_radii expected_radius
                 && near 1e-5 (Option.get matching.angle_degrees) expected_angle
                 && matching.rms_ppm < 0.01)
          (Printf.sprintf "joint fit missed the simulated geometry at %.1f° with a %s disc"
             expected_angle (Transit.brightness_key brightness));
        let deepest = (Option.get observation.moments).deepest in
        require (near 1e-10 alternate.flux.(deepest) observation.samples.(deepest).flux
                 && Option.get alternate.angle_degrees >= 0. && Option.get alternate.angle_degrees <= 8.)
          "alternate profiles must match peak depth and respect the viewing angle range")
        [ Transit.Uniform; Limb_darkening ]) [ Transit.Edge_on, 0.; Two, 2.; Five_half, 5.5 ])
    [ Transit.Small; Jupiter; Large ];
  let observation = Transit.observe orbit
      { Transit.default with brightness = Limb_darkening; tilt = Five_half } in
  let fixed = Option.get (Transit.fit_radius ~fit_method:Deepest orbit observation)
  and joint = Option.get (Transit.fit_radius ~fit_method:Radius_and_angle orbit observation) in
  require (joint.uniform.rms_ppm < fixed.uniform.rms_ppm
           && not (near 0.01 (Option.get joint.uniform.angle_degrees) 5.5))
    "the mismatched brightness model should find a different angle for a closer grazing shape"

let test_fit_sensitivity () =
  let orbit = Transit.trajectory () in
  let observation = Transit.observe orbit
      { Transit.default with brightness = Limb_darkening; tilt = Five_half } in
  let errors = Option.get (Transit.fit_sensitivity orbit observation) in
  require (Array.length errors = 81 && Transit.trial_degrees 0 = 0. && Transit.trial_degrees 80 = 8.)
    "sensitivity should include both ends of the 0.1 degree sweep";
  let deepest = (Option.get observation.moments).deepest in
  List.iter (fun index ->
    let fits = Option.get (Transit.fit_trial ~index orbit observation) in
    require (near 1e-9 fits.uniform.rms_ppm errors.(index).uniform_ppm
             && near 1e-9 fits.limb_darkened.rms_ppm errors.(index).limb_ppm
             && near 1e-10 fits.uniform.flux.(deepest) observation.samples.(deepest).flux
             && near 1e-10 fits.limb_darkened.flux.(deepest) observation.samples.(deepest).flux)
      "trial curves and sensitivity readings should agree and match the measured depth")
    [ 0; 20; 53; 55; 80 ];
  require (errors.(55).limb_ppm < 0.001
           && errors.(53).limb_ppm > errors.(55).limb_ppm
           && errors.(53).uniform_ppm < errors.(55).uniform_ppm)
    "the brightness models should favour different angles for the grazing observation";
  let miss = Transit.observe orbit { Transit.default with tilt = Eight } in
  require (Transit.fit_sensitivity orbit miss = None
           && Transit.fit_trial ~index:55 orbit miss = None
           && Transit.fit_trial ~index:(-1) orbit observation = None
           && Transit.fit_trial ~index:81 orbit observation = None)
    "flat curves and out-of-range trial indices should leave the trial unavailable"

let test_photometry () =
  let orbit = Transit.trajectory () in
  let observation = Transit.observe orbit { Transit.default with tilt = Five_half; brightness = Limb_darkening } in
  let flux = Array.map (fun (sample : Transit.reading) -> sample.flux) observation.samples in
  let measure ~noise_ppm ~visits ~seed =
    let config = Option.get (Photometry.make ~noise_ppm ~visits ~seed ~timing_offset:None) in
    Photometry.observe config ~flux
  in
  let single = measure ~noise_ppm:3000 ~visits:1 ~seed:1 in
  let four = measure ~noise_ppm:3000 ~visits:4 ~seed:1 in
  let average = Photometry.observe Photometry.default ~flux in
  require (single.first = single.average && single.first = four.first && single.first = average.first)
    "averaging more visits should preserve the first set of measurements";
  require (Photometry.observe Photometry.default ~flux = average
           && (Photometry.observe (Photometry.next_sample Photometry.default) ~flux).first <> average.first)
    "a saved seed should reproduce all visits and the next seed should change the noise";
  let standard_normal = sqrt (-2. *. log (48271. /. 2147483647.))
      *. cos (2. *. Float.pi *. (182605794. /. 2147483647.)) in
  require (near 1e-12 single.first.(0) (flux.(0) +. 0.003 *. standard_normal)
           && Array.exists (fun value -> value > 1.) single.first)
    "the fixed random sequence should support measurements above the baseline";
  require (single.expected_rms_ppm = 3000. && four.expected_rms_ppm = 1500.
           && average.expected_rms_ppm = 750.
           && average.average_rms_ppm < four.average_rms_ppm
           && abs_float (average.average_rms_ppm -. 750.) < 100.)
    "independent repeat observations should reduce RMS near the square-root prediction";
  let exact = measure ~noise_ppm:0 ~visits:16 ~seed:5 in
  require (exact.first = flux && exact.average = flux && exact.average_rms_ppm = 0.
           && exact.first_rms_ppm = 0. && exact.expected_rms_ppm = 0.)
    "zero noise should recover the exact simulated flux";
  let miss = Transit.observe orbit { Transit.default with tilt = Eight } in
  let baseline = Array.map (fun (sample : Transit.reading) -> sample.flux) miss.samples in
  let noisy_baseline = Photometry.observe Photometry.default ~flux:baseline in
  require (Array.for_all ((=) 1.) baseline && noisy_baseline.first_rms_ppm > 0.)
    "the photometry experiment should also work with a flat light curve"

let test_photometry_depth () =
  let box = [| 1.; 1.; 0.9999; 0.9999; 1.; 1. |] in
  let measure noise_ppm visits =
    let config = Option.get (Photometry.make ~noise_ppm ~visits ~seed:3 ~timing_offset:None) in
    Photometry.observe config ~flux:box
  in
  let single = measure 3000 1 and stack = measure 3000 16 in
  let single_depths = Option.get single.depths and stacked_depths = Option.get stack.depths in
  let first = single_depths.first_depth in
  let sampled = single.first in
  let outside = (sampled.(0) +. sampled.(1) +. sampled.(4) +. sampled.(5)) /. 4. in
  let inside = (sampled.(2) +. sampled.(3)) /. 2. in
  let expected_error = 3000. *. sqrt (0.25 +. 0.5) in
  require (near 1e-7 first.depth_ppm (1e6 *. (outside -. inside))
           && first.depth_ppm < 0.
           && near 1e-12 first.fitted_flux.(0) outside
           && near 1e-12 first.fitted_flux.(2) inside
           && near 1e-9 first.standard_error_ppm expected_error)
    "a fitted box should recover the two means and retain a signed depth";
  require (first = single_depths.average_depth && first = stacked_depths.first_depth
           && near 1e-9 stacked_depths.average_depth.standard_error_ppm (expected_error /. 4.))
    "aligned stacking should preserve the first fit and shrink depth uncertainty by the square root of visits";
  let exact = Option.get (measure 0 16).depths in
  require (near 1e-7 exact.average_depth.depth_ppm 100.
           && exact.average_depth.standard_error_ppm = 0.
           && Array.for_all2 (near 1e-12) exact.average_depth.fitted_flux box)
    "zero noise should recover the input depth and curve";
  List.iter (fun flux ->
    require ((Photometry.observe Photometry.default ~flux).depths = None)
      "a constant or empty template has no identifiable depth")
    [ [||]; Array.make 6 1.; Array.make 6 0.99 ]

let test_photometry_timing () =
  let orbit = Transit.trajectory () in
  let observe tilt =
    Transit.observe orbit { Transit.default with tilt; brightness = Limb_darkening }
  in
  let flux (observation : Transit.result) =
    Array.map (fun (sample : Transit.reading) -> sample.flux) observation.samples
  in
  let ideal = observe Five_half in
  let signal = flux ideal in
  let config ~noise_ppm ~visits offset =
    Option.get (Photometry.make ~noise_ppm ~visits ~seed:1 ~timing_offset:(Some offset))
  in
  List.iter (fun offset ->
    let result = Photometry.observe (config ~noise_ppm:0 ~visits:16 offset) ~flux:signal in
    let fits = Option.get result.depths in
    let center = Transit.midpoint + offset in
    require (near 1e-12 result.reference_flux.(center) signal.(Transit.midpoint)
             && result.reference_flux.(0) = 1. && result.reference_flux.(Transit.intervals) = 1.
             && result.first = result.reference_flux && result.average = result.reference_flux)
      "shifting the injected signal should preserve the nominal dip and pad to the stellar baseline";
    let expected : Photometry.timing_fit =
      { midpoint_offset = offset
      ; ranges = [ { first_offset = offset; last_offset = offset } ]
      ; reaches_limit = false }
    in
    require (fits.first_depth.timing = Some expected
             && fits.average_depth.timing = Some expected
             && near 1e-7 fits.average_depth.depth_ppm (1e6 *. ideal.depth)
             && fits.average_depth.standard_error_ppm = 0.
             && Array.for_all2 (near 1e-12) fits.average_depth.fitted_flux result.average)
      "the timing search should recover the injected midpoint and depth with zero noise")
    [ -20; 0; 20 ];
  let single = Photometry.observe (config ~noise_ppm:3000 ~visits:1 20) ~flux:signal
  and stack = Photometry.observe (config ~noise_ppm:3000 ~visits:16 20) ~flux:signal in
  let single_fit = Option.get single.depths and stack_fit = Option.get stack.depths in
  require (single_fit.first_depth = single_fit.average_depth
           && single_fit.first_depth = stack_fit.first_depth
           && abs ((Option.get stack_fit.average_depth.timing).midpoint_offset - 20) <= 6)
    "the timing fit should keep the first visit and recover the seeded stacked transit near its injected time";
  let flat = Photometry.observe (config ~noise_ppm:3000 ~visits:16 20) ~flux:(flux (observe Eight)) in
  require (flat.depths = None && Array.for_all ((=) 1.) flat.reference_flux)
    "a missed transit should leave the fit unavailable in timing mode"

let test_timing_ranges () =
  let count = Transit.intervals + 1 in
  let flux = Array.init count (fun i -> if i = Transit.midpoint then 0.9999 else 1.) in
  let check seed expected_midpoint expected_ranges reaches_limit =
    let config = Option.get (Photometry.make ~noise_ppm:3000 ~visits:1 ~seed ~timing_offset:(Some 0)) in
    let result = Photometry.observe config ~flux in
    let fit = Option.get (Option.get result.depths).first_depth.timing in
    let total = Array.fold_left ( +. ) 0. result.first in
    let mean = total /. float_of_int count in
    let squared_error offset =
      let frame = Transit.midpoint + offset in
      let within = result.first.(frame) in
      let outside = (total -. within) /. float_of_int (count - 1) in
      let sum = ref 0. in
      Array.iteri (fun index measured ->
        let predicted = if within >= outside then mean else if index = frame then within else outside in
        let residual = measured -. predicted in
        sum := !sum +. residual *. residual) result.first;
      !sum
    in
    let minimum = squared_error expected_midpoint in
    let included = List.init 81 (fun index -> index - 40)
      |> List.filter (fun offset -> squared_error offset -. minimum <= 0.003 ** 2.) in
    let displayed = List.concat_map (fun (range : Photometry.timing_range) ->
      List.init (range.last_offset - range.first_offset + 1) (fun index -> range.first_offset + index)) fit.ranges in
    require (fit.midpoint_offset = expected_midpoint && fit.ranges = expected_ranges
             && fit.reaches_limit = reaches_limit && displayed = included)
      "reported timing ranges should match a brute-force least-squares profile without joining gaps"
  in
  check 2 8 [ { Photometry.first_offset = 2; last_offset = 2 }; { first_offset = 8; last_offset = 8 } ] false;
  check 41 (-40) [ { Photometry.first_offset = -40; last_offset = -40 }; { first_offset = -35; last_offset = -35 } ] true

let test_correlated_photometry () =
  let orbit = Transit.trajectory () in
  let observation = Transit.observe orbit { Transit.default with tilt = Five_half; brightness = Limb_darkening } in
  let flux = Array.map (fun (value : Transit.reading) -> value.flux) observation.samples in
  let config ~noise_ppm ~visits =
    Option.get (Photometry.make ~noise_ppm ~visits ~seed:1 ~timing_offset:(Some 20))
  in
  let correlate = Photometry.with_noise_model Correlated in
  let independent = Photometry.observe (config ~noise_ppm:3000 ~visits:16) ~flux in
  let correlated = Photometry.observe (correlate (config ~noise_ppm:3000 ~visits:16)) ~flux in
  let single = Photometry.observe (correlate (config ~noise_ppm:3000 ~visits:1)) ~flux in
  let rho = 0.9 and last = Transit.intervals in
  let innovation_variance = 1. -. rho *. rho in
  let error samples i = samples.(i) -. correlated.reference_flux.(i) in
  require (single.first = correlated.first && single.average = single.first
           && correlated.expected_rms_ppm = 750. && independent.reference_flux = correlated.reference_flux
           && near 1e-12 (error correlated.first 0) (error independent.first 0))
    "the model should start from the stationary distribution and preserve repeat-visit averaging";
  for i = 1 to last do
    require (near 1e-12 (error correlated.first i)
      (rho *. error correlated.first (i - 1) +. sqrt innovation_variance *. error independent.first i))
      "successive AR(1) residuals should follow the stationary innovation rule"
  done;
  (* Verify the fit against the explicit tridiagonal inverse covariance. *)
  let inner first second =
    let sum = ref 0. in
    for i = 0 to last do
      let diagonal = if i = 0 || i = last then 1. else 1. +. rho *. rho in
      sum := !sum +. diagonal *. first.(i) *. second.(i);
      if i > 0 then
        sum := !sum -. rho *. (first.(i) *. second.(i - 1) +. first.(i - 1) *. second.(i))
    done;
    !sum /. innovation_variance
  in
  let constant = Array.make (last + 1) 1. in
  let constant_power = inner constant constant in
  let check_fit samples (fitted : Photometry.depth_fit) sigma =
    let baseline = inner constant samples /. constant_power in
    let trial offset =
      let shape = Array.init (last + 1) (fun i ->
        let index = i - offset in
        if index < 0 || index > last then 0. else (1. -. flux.(index)) /. observation.depth) in
      let weighted_mean = inner constant shape /. constant_power in
      let centered = Array.map (fun weight -> weight -. weighted_mean) shape in
      let power = inner centered centered in
      let depth = max 0. (-. inner centered samples /. power) in
      let expected = Array.map (fun weight -> baseline +. depth *. (weighted_mean -. weight)) shape in
      let residual = Array.map2 ( -. ) samples expected in
      offset, inner residual residual, depth, power, expected
    in
    let trials = List.init 81 (fun i -> trial (i - 40)) in
    let best, loss, depth, power, expected = List.fold_left
      (fun ((_, minimum, _, _, _) as best) ((_, loss, _, _, _) as candidate) ->
        if loss < minimum then candidate else best)
      (List.hd trials) (List.tl trials) in
    let timing = Option.get fitted.timing in
    let included = List.filter_map (fun (shift, candidate, _, _, _) ->
      if candidate -. loss <= (sigma *. 1e-6) ** 2. then Some shift else None) trials in
    let displayed = List.concat_map (fun (range : Photometry.timing_range) ->
      List.init (range.last_offset - range.first_offset + 1) (fun i -> range.first_offset + i)) timing.ranges in
    require (timing.midpoint_offset = best && included = displayed
             && near 1e-7 fitted.depth_ppm (1e6 *. depth)
             && near 1e-7 fitted.standard_error_ppm (sigma /. sqrt power)
             && Array.for_all2 (near 1e-12) fitted.fitted_flux expected)
      "whitened depth, timing, and ranges must agree with the inverse-covariance fit"
  in
  let fits = Option.get correlated.depths in
  check_fit correlated.first fits.first_depth 3000.;
  check_fit correlated.average fits.average_depth 750.;
  let exact = Photometry.observe (correlate (config ~noise_ppm:0 ~visits:16)) ~flux in
  let fit = (Option.get exact.depths).average_depth in
  require ((Option.get fit.timing).midpoint_offset = 20 && fit.standard_error_ppm = 0.
           && near 1e-7 fit.depth_ppm (1e6 *. observation.depth))
    "correlation weighting should recover the exact signal without measurement noise"

let test_fit_noise_assumption () =
  let orbit = Transit.trajectory () in
  let observation = Transit.observe orbit { Transit.default with tilt = Five_half; brightness = Limb_darkening } in
  let flux = Array.map (fun (sample : Transit.reading) -> sample.flux) observation.samples in
  let config noise_ppm =
    Option.get (Photometry.make ~noise_ppm ~visits:16 ~seed:1 ~timing_offset:(Some 20))
  in
  let simulate setup = Photometry.observe setup ~flux in
  let assume model = Photometry.with_fit_noise_model (Some model) in
  let correlated = config 3000 |> Photometry.with_noise_model Correlated in
  let matched = simulate correlated and mismatched = simulate (assume Independent correlated) in
  require (matched = simulate (assume Correlated correlated)
           && matched.reference_flux = mismatched.reference_flux
           && matched.first = mismatched.first && matched.average = mismatched.average
           && matched.first_rms_ppm = mismatched.first_rms_ppm
           && matched.average_rms_ppm = mismatched.average_rms_ppm
           && matched.expected_rms_ppm = mismatched.expected_rms_ppm)
    "changing only the fitted covariance must preserve all of the simulated measurements";
  let stack (result : Photometry.result) = (Option.get result.depths).average_depth in
  let correct_fit = stack matched and fit_as_white = stack mismatched in
  require (abs_float (Option.get correct_fit.residual_lag) < 0.2
           && Option.get fit_as_white.residual_lag > 0.7
           && fit_as_white.standard_error_ppm < correct_fit.standard_error_ppm
           && fit_as_white.timing <> correct_fit.timing)
    "assuming independent noise should leave correlated residuals and change the nominal uncertainty";
  let fit_as_correlated = stack (simulate (assume Correlated (config 3000))) in
  require (Option.get fit_as_correlated.residual_lag < -0.3)
    "assuming strong correlation in independent samples should leave anticorrelated innovations";
  let noiseless = stack (simulate (assume Independent (Photometry.with_noise_model Correlated (config 0)))) in
  require (noiseless.residual_lag = None && noiseless.standard_error_ppm = 0.)
    "zero measurement noise should leave no residual correlation statistic"

let test_photometry_csv () =
  let orbit = Transit.trajectory () in
  let photo = Option.get (Photometry.make ~noise_ppm:1000 ~visits:4 ~seed:13 ~timing_offset:(Some (-20)))
    |> Photometry.with_noise_model Correlated in
  let setup = { Transit.default with radius = Large; tilt = Two; brightness = Limb_darkening
    ; photometry = Some photo; frame = Some 217 } in
  let observe setup =
    let observation = Transit.observe orbit setup in
    Photometry.observe photo ~flux:(Array.map (fun (sample : Transit.reading) -> sample.flux) observation.samples)
  in
  let read setup result =
    let contents = Option.get (Transit_csv.render setup result) in
    let lines = String.split_on_char '\n' contents in
    require (List.length lines = Transit.intervals + 3 && List.hd (List.rev lines) = "")
      "CSV should include a header and every sample with a final line ending";
    let fields line =
      require (String.ends_with ~suffix:"\r" line) "CSV records should use CRLF endings";
      String.split_on_char ',' (String.sub line 0 (String.length line - 1))
    in
    let header = fields (List.hd lines) in
    let data = Array.of_list (List.tl lines) in
    let records = Array.init (Transit.intervals + 1) (fun i ->
      let row = fields data.(i) in
      require (List.length row = List.length header) "CSV rows should retain every field";
      List.combine header row) in
    fun frame name -> List.assoc name records.(frame)
  in
  let result = observe setup in
  let csv = read setup result in
  let fits = Option.get result.depths in
  let first = fits.first_depth and stack = fits.average_depth in
  let value frame field = float_of_string (csv frame field) in
  let fits_row frame =
    require (value frame "ideal_relative_flux" = result.reference_flux.(frame)
             && value frame "first_relative_flux" = result.first.(frame)
             && value frame "stacked_relative_flux" = result.average.(frame)
             && value frame "first_fit_relative_flux" = first.fitted_flux.(frame)
             && value frame "stacked_fit_relative_flux" = stack.fitted_flux.(frame)
             && value frame "first_residual_ppm" = 1e6 *. first.residual.(frame)
             && value frame "stacked_residual_ppm" = 1e6 *. stack.residual.(frame)
             && value frame "stacked_transformed_residual_ppm" = 1e6 *. stack.transformed_residual.(frame))
      "CSV should preserve full-precision observations, fits, and residuals"
  in
  List.iter fits_row [ 0; 1; Transit.midpoint; Transit.intervals ];
  let rho = Photometry.correlation Correlated in
  let before = value 24 "first_residual_ppm" and after = value 25 "first_residual_ppm" in
  require (near 1e-9 (value 25 "first_transformed_residual_ppm") ((after -. rho *. before) /. sqrt (1. -. rho *. rho))
           && csv 0 "time_from_nominal_seconds" = "-21600"
           && csv Transit.midpoint "time_from_nominal_seconds" = "0"
           && csv Transit.intervals "time_from_nominal_seconds" = "21600")
    "CSV should record the actual transformed residual and the sampled clock";
  let query = csv 0 "setup_query" in
  let query = String.sub query 1 (String.length query - 2) in
  require (Transit.from_query query = Some setup && csv 0 "simulated_noise_model" = "correlated"
           && csv 240 "fit_noise_model" = "correlated" && csv 480 "visits" = "4" && csv 0 "seed" = "13"
           && csv 0 "noise_ppm" = "1000" && csv 0 "simulated_midpoint_seconds" = "-1800"
           && int_of_string (csv 0 "stacked_fitted_midpoint_seconds") =
              90 * (Option.get stack.timing).midpoint_offset)
    "CSV metadata should reproduce the experiment and include its simulated and fitted midpoints";
  let miss = { setup with tilt = Eight } in
  let flat = read miss (observe miss) in
  require (flat 0 "ideal_relative_flux" = "1" && flat 240 "first_fit_relative_flux" = ""
           && flat 480 "stacked_residual_ppm" = "" && flat 0 "first_fitted_midpoint_seconds" = ""
           && Transit_csv.render { setup with photometry = None } result = None)
    "CSV should leave unavailable fits empty and require an active photometry setup"

let test_coverage_confidence () =
  let interval covered trials = Photometry.coverage_confidence_interval ~covered ~trials in
  let lower, upper = Option.get (interval 116 128) in
  require (near 1e-10 0.8432700274 lower && near 1e-10 0.9455561956 upper)
    "coverage bounds should match the two-sided 95% Wilson score interval";
  let none_low, none_high = Option.get (interval 0 128) in
  let all_low, all_high = Option.get (interval 128 128) in
  require (none_low = 0. && all_high = 1. && near 1e-10 0.0291369563 none_high
           && near 1e-10 (1. -. none_high) all_low)
    "all-hit and all-miss intervals should have one exact boundary and a positive width";
  require (interval 0 0 = None && interval (-1) 128 = None && interval 129 128 = None)
    "undefined or inconsistent coverage counts should have no interval";
  let extended_lower, extended_upper = Option.get (interval 464 512) in
  require (extended_lower > lower && extended_upper < upper)
    "a larger sample with the same rate should have a narrower interval"

let test_paired_coverage_confidence () =
  let interval both_covered matching_only selected_only neither_covered =
    Photometry.paired_confidence_interval { both_covered; matching_only; selected_only; neither_covered } in
  (* Published examples from Newcombe's Table III, method 10. *)
  let check counts lower upper =
    let low, high = Option.get counts in
    require (near 0.00005 low lower && near 0.00005 high upper)
      "paired bounds should agree with the published hybrid score interval"
  in
  check (interval 20 12 2 16) 0.0562 0.3292;
  check (interval 36 12 2 0) 0.0569 0.3404;
  check (interval 20 2 12 16) (-0.3292) (-0.0562);
  check (interval 0 30 0 0) 0.8395 1.;
  check (interval 54 0 0 0) (-0.0664) 0.0664;
  require (interval 0 0 0 0 = None && interval (-1) 20 10 2 = None)
    "an empty or negative table should have no paired interval"

let test_depth_coverage () =
  let orbit = Transit.trajectory () in
  let flux tilt =
    let observation = Transit.observe orbit { Transit.default with tilt; brightness = Limb_darkening } in
    Array.map (fun (sample : Transit.reading) -> sample.flux) observation.samples
  in
  let config ~noise_ppm ~visits =
    Option.get (Photometry.make ~noise_ppm ~visits ~seed:1 ~timing_offset:(Some 20))
    |> Photometry.with_noise_model Correlated
    |> Photometry.with_fit_noise_model (Some Independent)
  in
  let ideal = flux Five_half in
  let start setup = Option.get (Photometry.start_coverage setup ~flux:ideal) in
  let experiment = config ~noise_ppm:3000 ~visits:16 in
  let run = start experiment in
  let partial = Photometry.advance_coverage run ~count:17 in
  let final = Photometry.advance_coverage run ~count:111 in
  require (partial.trials = 17 && final.trials = 128
           && Array.length (Photometry.coverage_history partial) = 17
           && final = Photometry.advance_coverage (start experiment) ~count:128)
    "split batches must reproduce the same seeded coverage run";
  let extended = start (Photometry.with_coverage_trials 512 experiment) in
  require (final = Photometry.advance_coverage extended ~count:128)
    "the longer experiment should begin with the same 128 trials";
  let errors (summary : Photometry.coverage_summary) =
    match Photometry.coverage_errors summary with
    | Depth_errors { rmse_ppm; reported_error_ppm } -> rmse_ppm, reported_error_ppm
    | Midpoint_errors _ -> failwith "expected depth coverage errors"
  in
  let matched_rmse, matched_se = errors final.matching
  and selected_rmse, selected_se = errors final.selected in
  let covered level summary = (Photometry.counts_at level summary).covered in
  let first = (Photometry.coverage_history final).(0) in
  let inspect level =
    let trial = Photometry.inspect_coverage_trial level first in
    let fit = Option.get trial.matching_interval in
    let low, high = List.hd fit.intervals in
    require (trial.target = Depth && near 1e-6 (2. *. fit.estimate) (low +. high)
             && fit.covers_truth = (low <= trial.truth && trial.truth <= high) && not fit.at_limit)
      "the inspected depth interval should reproduce the coverage decision";
    high -. low
  in
  require (inspect Ninety_five > inspect One_sigma)
    "changing level should widen the interval on the same inspected trial";
  require (covered One_sigma final.matching = 85 && covered One_sigma final.selected = 22
           && selected_se < selected_rmse
           && matched_rmse /. matched_se > 0.7 && matched_rmse /. matched_se < 1.3)
    "matched covariance should give calibrated uncertainty and the independent fit should under-cover";
  List.iter (fun summary ->
    require (covered One_sigma summary < covered Ninety summary
             && covered Ninety summary < covered Ninety_five summary)
      "wider depth intervals should cover more of the same seeded stacks")
    [ final.matching; final.selected ];
  let match_simulation = Photometry.with_fit_noise_model None experiment in
  let matching = Photometry.advance_coverage (start match_simulation) ~count:128 in
  require (matching.matching = matching.selected && matching.matching = final.matching)
    "changing the selected fit must preserve the matched results on the shared stacks";
  List.iter (fun level ->
    let paired = Photometry.paired_counts_at level final in
    require (paired.both_covered + paired.matching_only = covered level final.matching
             && paired.both_covered + paired.selected_only = covered level final.selected
             && paired.both_covered + paired.matching_only + paired.selected_only
                + paired.neither_covered = final.trials)
      "paired outcomes should partition the trials and reconstruct each coverage rate";
    let same = Photometry.paired_counts_at level matching in
    require (same.matching_only = 0 && same.selected_only = 0
             && same.both_covered = covered level matching.matching)
      "using the same fit should leave only agreement") [ One_sigma; Ninety; Ninety_five ];
  let one = Photometry.advance_coverage (start (config ~noise_ppm:3000 ~visits:1)) ~count:128 in
  let one_rmse, one_se = errors one.matching in
  require (near 1e-7 one_se (4. *. matched_se) && near 1e-7 one_rmse (4. *. matched_rmse)
           && List.for_all (fun level ->
             covered level one.matching = covered level final.matching
             && covered level one.selected = covered level final.selected)
             [ One_sigma; Ninety; Ninety_five ])
    "independent visits should scale Gaussian stack noise without changing the standardized errors";
  require (Photometry.start_coverage (config ~noise_ppm:0 ~visits:16) ~flux:ideal = None
           && Photometry.start_coverage experiment ~flux:(flux Eight) = None)
    "coverage should require nonzero noise and a transit shape with depth information"

let test_timing_coverage () =
  let orbit = Transit.trajectory () in
  let observation = Transit.observe orbit { Transit.default with tilt = Five_half; brightness = Limb_darkening } in
  let flux = Array.map (fun (sample : Transit.reading) -> sample.flux) observation.samples in
  let config offset =
    Option.get (Photometry.make ~noise_ppm:3000 ~visits:1 ~seed:1 ~timing_offset:(Some offset))
    |> Photometry.with_noise_model Correlated
    |> Photometry.with_fit_noise_model (Some Independent)
    |> Photometry.with_coverage_target Midpoint
  in
  let start setup = Option.get (Photometry.start_coverage setup ~flux) in
  List.iter (fun offset ->
    let setup = config offset in
    let selected = Photometry.observe setup ~flux in
    let matching = Photometry.observe (Photometry.with_fit_noise_model None setup) ~flux in
    let report = Photometry.advance_coverage (start setup) ~count:1 in
    let trial = Photometry.inspect_coverage_trial One_sigma (Photometry.coverage_history report).(0) in
    require (trial.target = Midpoint && trial.truth = float_of_int offset)
      "the inspected trial should use the injected midpoint";
    let check (summary : Photometry.coverage_summary) (result : Photometry.result) inspected =
      let timing = (Option.get result.depths).first_depth.timing in
      let expected : Photometry.inspected_fit option = Option.map (fun (fit : Photometry.timing_fit) ->
        let intervals = List.map (fun (range : Photometry.timing_range) ->
          float_of_int range.first_offset, float_of_int range.last_offset) fit.ranges in
        let covers_truth = List.exists (fun (lo, hi) -> lo <= trial.truth && trial.truth <= hi) intervals in
        { Photometry.estimate = float_of_int fit.midpoint_offset; intervals; covers_truth; at_limit = fit.reaches_limit }) timing in
      let hits, estimates, edge_intervals, rmse_samples =
        match timing with
        | None -> 0, 0, 0, None
        | Some fit ->
          let inside = List.exists (fun (range : Photometry.timing_range) ->
            range.first_offset <= offset && offset <= range.last_offset) fit.ranges in
          Bool.to_int inside, 1, Bool.to_int fit.reaches_limit,
          Some (float_of_int (abs (fit.midpoint_offset - offset)))
      in
      require (Photometry.counts_at One_sigma summary = { covered = hits; edge_intervals }
               && Photometry.coverage_errors summary = Midpoint_errors { rmse_samples; estimates }
               && inspected = expected)
        "the first one-visit trial should count the actual saved timing bands and their edge flags";
      hits
    in
    let match_hit = check report.matching matching trial.matching_interval
    and selected_hit = check report.selected selected trial.selected_interval in
    let both_covered = match_hit * selected_hit in
    require (Photometry.paired_counts_at One_sigma report =
      { both_covered; matching_only = match_hit - both_covered
      ; selected_only = selected_hit - both_covered; neither_covered = (1 - match_hit) * (1 - selected_hit) })
      "the first timing trial should contribute to exactly one paired outcome") [ -20; 20 ];
  let setup = config 20 in
  let run = start setup in
  ignore (Photometry.advance_coverage run ~count:3);
  require (Photometry.advance_coverage run ~count:5 = Photometry.advance_coverage (start setup) ~count:8)
    "timing batches should preserve the seeded paired result";
  let single_visit = Photometry.advance_coverage (start setup) ~count:128 in
  List.iter (fun level ->
    let both, matched, selected, neither =
      Array.fold_left (fun (both, matched, selected, neither) trial ->
        match Photometry.coverage_outcome level trial with
        | Both_cover -> both + 1, matched, selected, neither
        | Matching_only -> both, matched + 1, selected, neither
        | Selected_only -> both, matched, selected + 1, neither
        | Neither_covers -> both, matched, selected, neither + 1)
        (0, 0, 0, 0) (Photometry.coverage_history single_visit)
    in
    require (Photometry.paired_counts_at level single_visit =
      { both_covered = both; matching_only = matched; selected_only = selected; neither_covered = neither })
      "the inspector filters should reconstruct every paired total") [ One_sigma; Ninety; Ninety_five ];
  require ((Photometry.counts_at One_sigma single_visit.selected) = { covered = 15; edge_intervals = 41 })
    "the original timing counts should still use the one-sigma cutoff";
  List.iter (fun summary ->
    let low = Photometry.counts_at One_sigma summary in
    let mid = Photometry.counts_at Ninety summary in
    let high = Photometry.counts_at Ninety_five summary in
    require (low.covered < mid.covered && mid.covered < high.covered
             && low.edge_intervals < mid.edge_intervals && mid.edge_intervals < high.edge_intervals)
      "wider timing profiles should reach the truth and the search limits more often")
    [ single_visit.matching; single_visit.selected ];
  let transit =
    { Transit.default with tilt = Five_half; brightness = Limb_darkening
    ; photometry = Some setup; frame = Some 225 } in
  let trials = Photometry.coverage_history single_visit in
  let csv = Option.get (Transit_csv.render_coverage transit trials) in
  let lines = Array.of_list (String.split_on_char '\n' csv) in
  require (Array.length lines = 130 && lines.(129) = ""
           && String.starts_with ~prefix:"trial,target,unit,nominal_coverage_percent," lines.(0))
    "the coverage CSV should include every completed trial with a final line ending";
  let quoted_fields number = Array.of_list (String.split_on_char '"' lines.(number)) in
  let disjoint = quoted_fields 17 and missing = quoted_fields 115 in
  require (String.starts_with ~prefix:"17,timing,seconds,68.3,1800," disjoint.(0)
           && disjoint.(3) = "[[-3600,-3600],[2250,3420]]"
           && Transit.from_query disjoint.(5) = Some transit && disjoint.(6) = "\r")
    "CSV should retain separate timing bands, the simulated midpoint, and the saved query";
  require (String.ends_with ~suffix:",," missing.(2) && missing.(3) = "[]"
           && String.starts_with ~prefix:",false,false," missing.(4))
    "a missing midpoint should export an empty estimate and no intervals";
  let wider = { transit with photometry = Some (Photometry.with_coverage_level Ninety setup) } in
  let wider_csv = Option.get (Transit_csv.render_coverage wider trials) in
  require (wider_csv <> csv && Transit_csv.render_coverage transit (Array.sub trials 0 17) = None
           && Transit_csv.render_coverage { transit with photometry = None } trials = None)
    "the export should follow the requested level and require a completed coverage run"

let test_query () =
  List.iter (fun radius -> List.iter (fun tilt -> List.iter (fun brightness ->
    List.iter (fun fit_method ->
      List.iter (fun fit_overlay ->
        List.iter (fun frame ->
          let setup : Transit.setup =
            { radius; tilt; brightness; fit_method; fit_overlay; trial = None; photometry = None; frame } in
          require (Transit.from_query (Transit.query setup) = Some setup)
            "shared observations must restore geometry, brightness, fit method, overlay, and frame")
          [ None; Some 0; Some Transit.midpoint; Some Transit.intervals ])
        [ false; true ])
      [ Transit.Deepest; Whole_curve; Radius_and_angle ])
    [ Transit.Uniform; Limb_darkening ]) [ Transit.Edge_on; Two; Five_half; Eight ])
    [ Transit.Small; Jupiter; Large ];
  List.iter (fun index ->
    let setup = { Transit.default with fit_method = Radius_and_angle; trial = Some index; frame = Some 258 } in
    require (Transit.from_query (Transit.query setup) = Some setup)
      "shared observations should restore the selected trial angle")
    [ 0; 53; Transit.trial_steps ];
  let geometry = { Transit.default with fit_method = Radius_and_angle } in
  let photo = { geometry with trial = Some 55; photometry = Some Photometry.default; frame = Some 225 } in
  require (Transit.from_query (Transit.query photo) = Some photo)
    "a bookmark should retain photometry, trial and frame settings together";
  List.iter (fun offset ->
    let config = Option.get (Photometry.make ~noise_ppm:3000 ~visits:16 ~seed:1 ~timing_offset:(Some offset)) in
    let timed = { photo with photometry = Some config } in
    require (Transit.from_query (Transit.query timed) = Some timed)
      "photometry links should retain signed offsets and distinguish zero offset from fixed timing")
    [ -20; 0; 20 ];
  require (Transit.from_query (Transit.query photo ^ "&offset=21") = Some photo)
    "an unsupported timing offset should keep the existing depth fit";
  let correlated = { photo with photometry = Some (Photometry.with_noise_model Correlated Photometry.default) } in
  require (Transit.from_query (Transit.query correlated) = Some correlated
           && Transit.from_query (Transit.query photo ^ "&noiseModel=unknown") = Some photo)
    "shared photometry should preserve valid noise models and default to independent noise";
  let config = Option.get correlated.photometry in
  List.iter (fun model ->
    let mismatch =
      { correlated with photometry = Some (Photometry.with_fit_noise_model (Some model) config) } in
    require (Transit.from_query (Transit.query mismatch) = Some mismatch)
      "a shared link should preserve the fit assumption independently of the simulated noise")
    [ Photometry.Independent; Correlated ];
  require (Transit.from_query (Transit.query correlated ^ "&fitNoise=unknown") = Some correlated)
    "unrecognized fit assumptions should match the simulated noise";
  let timing = { correlated with photometry = Some (Photometry.with_coverage_target Midpoint config) } in
  require (Transit.from_query (Transit.query timing) = Some timing
           && Transit.from_query (Transit.query correlated ^ "&coverage=unknown") = Some correlated)
    "shared timing coverage should restore its target while legacy links keep depth coverage";
  List.iter (fun level ->
    let photometry = Option.map (Photometry.with_coverage_level level) timing.photometry in
    let setup = { timing with photometry } in
    require (Transit.from_query (Transit.query setup) = Some setup)
      "a shared link should preserve a nondefault nominal level")
    [ Photometry.Ninety; Ninety_five ];
  require (Transit.from_query (Transit.query timing ^ "&coverageLevel=unknown") = Some timing)
    "an unknown level should fall back to one sigma";
  let extended =
    { timing with photometry = Option.map (Photometry.with_coverage_trials 512) timing.photometry } in
  require (Transit.from_query (Transit.query extended) = Some extended
           && Transit.from_query (Transit.query timing ^ "&coverageTrials=10000") = Some timing)
    "the extended repeat count should round trip, with unsupported counts falling back";
  List.iter (fun number ->
    let bookmark = Option.get (Transit.coverage_trial_query extended ~number) in
    let restored = Option.get (Transit.from_query bookmark) in
    require (restored = { extended with frame = None }
             && Transit.coverage_trial_from_query restored bookmark = Some number
             && Transit.coverage_trial_from_query restored (Transit.query restored) = None)
      "a coverage bookmark should retain the analysis settings and its one-based trial number")
    [ 1; 512 ];
  require (Transit.coverage_trial_query timing ~number:129 = None
           && Transit.coverage_trial_query Transit.default ~number:1 = None)
    "links require a trial within the configured run";
  List.iter (fun value ->
    require (Transit.coverage_trial_from_query extended (Transit.query extended ^ "&coverageTrial=" ^ value) = None)
      "invalid coverage trial numbers should leave the manual run available")
    [ "0"; "025"; "513"; "-1"; "1.5"; "unknown" ];
  let noiseless = { extended with photometry = Photometry.make ~noise_ppm:0 ~visits:1 ~seed:1 ~timing_offset:None } in
  require (Transit.coverage_trial_from_query noiseless (Transit.query noiseless ^ "&coverageTrial=1") = None)
    "a zero-noise setup should not launch a coverage trial";
  List.iter (fun fields ->
    require (Transit.from_query ("?transit=light-curve-v1&" ^ fields) = Some Transit.default)
      "partial and invalid photometry settings should leave the panel closed")
    [ "noise=3000&visits=16"; "noise=999&visits=16&seed=1"; "noise=0&visits=0&seed=1"
    ; "noise=3000&visits=16&seed=0"; "noise=3000&visits=16&seed=1000000" ];
  List.iter (fun value ->
    require (Transit.from_query ("?transit=light-curve-v1&method=geometry&trial=" ^ value) = Some geometry)
      "invalid trial indices should leave the panel closed")
    [ "-1"; "053"; "5.3"; "81" ];
  require (Transit.from_query "?transit=light-curve-v1&radius=unknown&tilt=NaN&frame=-1" = Some Transit.default
           && Transit.from_query "?transit=light-curve-v1&brightness=unknown&fit=unknown&method=unknown" = Some Transit.default
           && Transit.from_query "?transit=light-curve-v1&brightness=limb&fit=on&frame=240"
              = Some { Transit.default with brightness = Limb_darkening; fit_overlay = true; frame = Some 240 }
           && Transit.from_query "?transit=light-curve-v1&radius=1.4&tilt=2&frame=258"
              = Some { Transit.default with radius = Large; tilt = Two; frame = Some 258 }
           && Transit.from_query "?transit=light-curve-v1&frame=481" = Some Transit.default
           && Transit.from_query "?transit=light-curve-v1&trial=53" = Some Transit.default
           && Transit.from_query "?transit=unknown" = None
           && Transit.from_query "?transfer=hohmann-v1" = None)
    "unknown settings should use valid defaults and unrelated query routes should stay independent"

let () =
  test_geometry ();
  test_orbit ();
  test_limb_darkening ();
  test_radius_fit ();
  test_whole_curve_fit ();
  test_geometry_fit ();
  test_fit_sensitivity ();
  test_photometry ();
  test_photometry_depth ();
  test_photometry_timing ();
  test_timing_ranges ();
  test_correlated_photometry ();
  test_fit_noise_assumption ();
  test_photometry_csv ();
  test_coverage_confidence ();
  test_paired_coverage_confidence ();
  test_depth_coverage ();
  test_timing_coverage ();
  test_query ()
