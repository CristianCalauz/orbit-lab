open Orbit
open Physics

let require condition message = if not condition then failwith message
let close actual expected = abs_float (actual -. expected) <= 1e-10 *. abs_float expected

let world id mass radius x =
  { id; name = "Test"; mass; radius; position = { x; y = 0. }
  ; velocity = { x = 0.; y = 0. }; spin = 0.; phase = 0. }

let reading ~reference body = Option.get (Tides.estimate ~reference body)

let test_acceleration () =
  let reference = world 0 1. 0.2 0. in
  let body = world 1 0.001 0.1 2. in
  let estimate = reading ~reference body in
  let solar_acceleration_at_1au = 0.00593030752023 in
  let near = solar_acceleration_at_1au *. (1. /. (1.9 ** 2.) -. 0.25) in
  let far = solar_acceleration_at_1au *. (0.25 -. (1. /. (2.1 ** 2.))) in
  require (abs_float (estimate.near_outward -. near) < 1e-11
    && abs_float (estimate.far_outward -. far) < 1e-11
    && estimate.near_outward > estimate.far_outward && estimate.separation = 2.)
    "the two surface readings should match the inverse-square differences in SI units";
  require (close (Option.get estimate.fluid_roche_distance) 2.44)
    "a thousandfold mass ratio should give a Roche estimate of 24.4 selected radii";
  let remote = reading ~reference (world 1 0.001 0.1 1e15) in
  require (remote.near_outward > 0. && close remote.near_outward remote.far_outward)
    "a distant reference should give two nearly symmetric nonzero tides";
  let doubled = reading ~reference:{ reference with mass = 2. } body in
  require (close doubled.near_outward (2. *. estimate.near_outward)
    && close doubled.surface_gravity estimate.surface_gravity)
    "doubling the reference mass should double the tide and leave surface gravity constant";
  require ((reading ~reference:{ reference with mass = 0.001 } body).fluid_roche_distance = None)
    "a comparable-mass perturber is outside the small-satellite Roche estimate";
  List.iter (fun invalid -> require (Tides.estimate ~reference invalid = None) "invalid pair gave tides")
    [ reference; world 1 0. 0. 2.; world 1 0.001 0.1 0.25; world 1 0.001 0.1 nan ]

let test_close_pass () =
  let system = Scenario.initial Scenario.Tidal_demo in
  let timeline = Scenario.timeline Scenario.Tidal_demo system in
  let samples = trajectory ~duration:timeline.duration ~intervals:timeline.intervals
    ~max_step:timeline.max_step system.bodies in
  let measure (sample : sample) =
    require (Array.length sample.bodies = 2) "the tidal demo should stay clear of contact";
    reading ~reference:sample.bodies.(0) sample.bodies.(1)
  in
  let start = measure samples.(0) in
  let strongest = Array.fold_left (fun strongest sample ->
    let current = measure sample in
    if current.near_outward > strongest.Tides.near_outward then current else strongest)
    start samples in
  let roche = Option.get start.fluid_roche_distance in
  require (start.separation > roche && strongest.separation < roche
    && strongest.near_outward > 15. *. start.near_outward)
    "the replay should cross the fluid Roche estimate and show a much stronger near-side tide"

let test_synchronization () =
  let reference = world 0 1. 0.01 0. in
  let circular radius sign =
    let moon = world 1 0.001 0.001 radius in
    { moon with spin = spin_from_hours 12.
    ; velocity = { x = 0.; y = sign *. sqrt (gravity *. (reference.mass +. moon.mass) /. radius) } }
  in
  let forecast body response =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Tides.synchronization ~reference body orbit ~response_seconds:response in
  let moon = circular 0.25 1. in
  let model = Option.get (forecast moon 1.) in
  let faster = Option.get (forecast moon 2.) in
  let farther = Option.get (forecast (circular 0.5 1.) 1.) in
  require (close faster.relaxation_years (0.5 *. model.relaxation_years)
    && close farther.relaxation_years (64. *. model.relaxation_years))
    "synchronization time should scale with the sixth power of distance and the inverse response";
  let initial = Option.get (Tides.spin_after model ~years:0.) in
  let at_ninety = Option.get (Tides.spin_after model ~years:(log 10. *. model.relaxation_years)) in
  require (initial = moon.spin && close (at_ninety -. model.synchronous_spin)
    (0.1 *. (initial -. model.synchronous_spin)))
    "after log(10) time constants only a tenth of the spin difference should remain";
  let clockwise = Option.get (forecast (circular 0.25 (-1.)) 1.) in
  let late_spin = Option.get (Tides.spin_after clockwise ~years:(100. *. clockwise.relaxation_years)) in
  require (clockwise.synchronous_spin < 0. && close late_spin clockwise.synchronous_spin)
    "the spin should approach the signed orbital rate for a clockwise orbit";
  require (Tides.spin_after model ~years:(-1.) = None && forecast moon nan = None && forecast moon 0. = None)
    "invalid elapsed time or response must not produce a forecast";
  let system = Scenario.initial Scenario.Tidal_demo in
  let reference = system.bodies.(0) and eccentric = system.bodies.(1) in
  let orbit = Option.get (Orbit_estimate.estimate ~reference eccentric) in
  require (Tides.synchronization ~reference eccentric orbit ~response_seconds:1. = None)
    "the circular forecast should decline an eccentric orbit"

let test_tidal_heating () =
  let demo = Scenario.initial Scenario.Tidal_lock_demo in
  let reference = demo.bodies.(0) and moon = demo.bodies.(1) in
  let model body response_seconds =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Option.get (Tides.synchronization ~reference body orbit ~response_seconds) in
  let heat model years = Option.get (Tides.heating_after model ~years) in
  let forecast = model moon 1. in
  let start = heat forecast 0. and later = heat forecast forecast.relaxation_years in
  require (start.torque_nm < 0. && abs_float ((start.power_watts /. 6.196e18) -. 1.) < 0.005
    && start.heat_joules = 0.)
    "the fast-spinning demo should start with a braking torque, positive SI heating, and no accumulated heat";
  require (close later.torque_nm (start.torque_nm /. exp 1.)
    && close later.power_watts (start.power_watts /. exp 2.))
    "torque should decay with the spin offset and heating power with its square";
  let limit = 0.5 *. start.power_watts *. forecast.relaxation_years *. (365.25 *. 86_400.) in
  let reported_limit = Option.get (Tides.heat_limit_joules forecast) in
  require (close reported_limit limit && close later.heat_joules (limit *. (1. -. exp (-2.)))
    && close (heat forecast (100. *. forecast.relaxation_years)).heat_joules limit)
    "the integrated power should approach the spin energy relative to the orbit";
  let remaining model years = Option.get (Tides.heat_remaining_after model ~years) in
  let later_remaining = remaining forecast forecast.relaxation_years in
  let late_years = 30. *. forecast.relaxation_years in
  require (remaining forecast 0. = reported_limit && close later_remaining (reported_limit *. exp (-2.))
    && close (later.heat_joules +. later_remaining) reported_limit
    && (heat forecast late_years).heat_joules = reported_limit
    && close (remaining forecast late_years) (reported_limit *. exp (-60.)))
    "the heat budget should close and retain a late residual after generated heat rounds to the limit";
  require (classify_float (remaining forecast (400. *. forecast.relaxation_years)) = FP_subnormal)
    "remaining joules should survive underflow of the exponential fraction when the energy is representable";
  let interval start_years end_years = Tides.heat_interval ~start_years ~end_years in
  let interval_heat forecast start finish =
    Option.get (Tides.heat_in_interval forecast (Option.get (interval start finish))) in
  let tau = forecast.relaxation_years in
  require (close (interval_heat forecast 0. tau) later.heat_joules
    && close (interval_heat forecast tau (2. *. tau)) ((heat forecast (2. *. tau)).heat_joules -. later.heat_joules)
    && interval_heat forecast tau tau = 0.)
    "the heat in an interval should agree with the change in generated heat at ordinary times";
  let finish = late_years +. (1e-12 *. tau) in
  let late_increment = interval_heat forecast late_years finish in
  let rate = 2. *. remaining forecast late_years /. tau in
  require ((heat forecast finish).heat_joules = (heat forecast late_years).heat_joules
    && close late_increment (rate *. (finish -. late_years))
    && interval_heat forecast 0. (Int64.float_of_bits 1L) > 0.)
    "short intervals should retain physical heat after rounding and fraction underflow";
  require (interval 2. 1. = None && interval (-1.) 3. = None
    && interval nan 1. = None && interval 0. infinity = None)
    "interval endpoints must be ordered, finite, and nonnegative";
  let move from finish start_years =
    let measured = Option.get (interval from finish) in
    Tides.move_heat_interval measured ~start_years in
  let shifted = Option.get (move 1.25 3.75 20.) in
  require (shifted.start_years = 20. && shifted.end_years = 22.5
    && Tides.heat_interval_duration shifted = 2.5 && move 2. 2. 10. = interval 10. 10.)
    "moving an interval should preserve its length, including a zero length";
  require (move 0. 5. (-1.) = None && move 0. max_float max_float = None
    && move 0. Float.min_float 10. = None)
    "an invalid start, overflowing end, or collapsed positive duration should prevent a move";
  let doubled = model moon 2. in
  let at_same_offset = heat doubled doubled.relaxation_years in
  require (close at_same_offset.heat_joules later.heat_joules
    && close at_same_offset.power_watts (2. *. later.power_watts))
    "doubling the lag should dissipate the same heat in half the time at the same spin offset";
  let at_same_time = heat doubled forecast.relaxation_years in
  require (Tides.heat_limit_joules doubled = Some reported_limit
    && later.heat_joules < at_same_time.heat_joules && at_same_time.heat_joules < reported_limit)
    "a stronger response generates more heat at the same time and approaches the same energy limit";
  let faster_spin = Option.get (Tides.spin_after doubled ~years:forecast.relaxation_years) in
  require (close at_same_time.power_watts (2. *. start.power_watts *. exp (-4.))
    && close at_same_time.heat_joules (limit *. (1. -. exp (-4.)))
    && close (faster_spin -. doubled.synchronous_spin)
      ((doubled.initial_spin -. doubled.synchronous_spin) *. exp (-2.)))
    "comparison at the same elapsed time should evaluate the faster response at twice the relaxation times";
  let stationary = heat (model { moon with spin = 0. } 1.) 0. in
  let synchronous_model = model { moon with spin = forecast.synchronous_spin } 1. in
  let synchronized = heat synchronous_model 100. in
  require (stationary.torque_nm > 0. && stationary.power_watts > 0.
    && synchronized.torque_nm = 0. && synchronized.power_watts = 0. && synchronized.heat_joules = 0.
    && Tides.heat_limit_joules synchronous_model = Some 0. && remaining synchronous_model 100. = 0.
    && interval_heat synchronous_model 10. 50. = 0.)
    "a slow spin should accelerate while dissipating heat, and exact synchrony should have no torque";
  let tiny = heat forecast 1e-16 in
  require (close tiny.heat_joules (start.power_watts *. (365.25 *. 86_400.) *. 1e-16)
    && Tides.heating_after forecast ~years:(-1.) = None)
    "small positive times should retain their heat increment and negative times should be unavailable";
  require (List.for_all (fun years -> Tides.heat_remaining_after forecast ~years = None)
    [ -1.; nan; infinity ] && Tides.heat_remaining_after (model { moon with spin = 1e200 } 1.) ~years:100. = None)
    "remaining heat should be unavailable for invalid elapsed times and overflowing energy budgets"

let test_heating_power_crossing () =
  let demo = Scenario.initial Scenario.Tidal_lock_demo in
  let reference = demo.bodies.(0) and body = demo.bodies.(1) in
  let forecast body response_seconds =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Option.get (Tides.synchronization ~reference body orbit ~response_seconds) in
  let primary = forecast body 2. and faster = forecast body 4. in
  let cross = Option.get (Tides.heating_power_crossing_years primary faster) in
  let power model years = (Option.get (Tides.heating_after model ~years)).power_watts in
  require (close cross (0.5 *. log 2. *. primary.relaxation_years)
    && close (power primary cross) (power faster cross)
    && power primary (0.9 *. cross) < power faster (0.9 *. cross)
    && power primary (1.1 *. cross) > power faster (1.1 *. cross)
    && Tides.heating_power_crossing_years faster primary = Some cross)
    "the stronger response should start above, cross once, and fall below the other power curve";
  let heat model years = (Option.get (Tides.heating_after model ~years)).heat_joules in
  let gap years = heat faster years -. heat primary years in
  let peak = Option.get (Tides.peak_heat_difference primary faster) in
  let reversed = Option.get (Tides.peak_heat_difference faster primary) in
  require (peak.peak_years = cross && close peak.comparison_minus_primary_joules (gap cross)
    && close peak.comparison_minus_primary_joules (0.25 *. Option.get (Tides.heat_limit_joules primary))
    && gap (0.9 *. cross) < peak.comparison_minus_primary_joules
    && gap (1.1 *. cross) < peak.comparison_minus_primary_joules
    && reversed.comparison_minus_primary_joules = -.peak.comparison_minus_primary_joules)
    "the power crossing should have the largest heat gap and reversing the responses should reverse the lead";
  let nearby = forecast body (2. +. 1e-10) in
  let nearby_cross = Option.get (Tides.heating_power_crossing_years primary nearby) in
  require (close nearby_cross (0.5 *. primary.relaxation_years))
    "nearby responses should cross close to half a relaxation time";
  let nearby_peak = Option.get (Tides.peak_heat_difference primary nearby) in
  let relative_change = (primary.relaxation_years -. nearby.relaxation_years) /. primary.relaxation_years in
  require (close nearby_peak.comparison_minus_primary_joules
    (Option.get (Tides.heat_limit_joules primary) *. exp (-1.) *. relative_change))
    "a nearly equal response should retain its small positive heat lead";
  let slow = forecast body 1e-8 in
  let late = Option.get (Tides.heating_power_crossing_years primary slow) in
  let late_peak = Option.get (Tides.peak_heat_difference primary slow) in
  require (late > 5. *. primary.relaxation_years && close (power primary late) (power slow late)
    && late_peak.peak_years = late && late_peak.comparison_minus_primary_joules < 0.)
    "late crossings should remain available past the preview";
  let synchronous = { body with spin = primary.synchronous_spin } in
  require (Tides.heating_power_crossing_years primary primary = None
    && Tides.heating_power_crossing_years (forecast synchronous 2.) (forecast synchronous 4.) = None)
    "equal response and synchronous starts have no distinct crossing";
  require (Tides.peak_heat_difference primary primary = None
    && Tides.peak_heat_difference (forecast synchronous 2.) (forecast synchronous 4.) = None
    && Tides.peak_heat_difference (forecast { body with spin = 1e200 } 2.)
         (forecast { body with spin = 1e200 } 4.) = None)
    "equal, synchronous, and unavailable heat comparisons have no reportable peak";
  let interval length = Option.get (Tides.heat_interval ~start_years:0. ~end_years:length) in
  let measured = interval 5. in
  let balanced = Option.get (Tides.equal_heat_interval primary faster measured) in
  let tau = primary.relaxation_years in
  let expected_start length = 0.5 *. tau *. log1p (exp (-2. *. length /. tau)) in
  let delta start_years =
    let window = Option.get (Tides.move_heat_interval measured ~start_years) in
    let reading = Tides.compare_interval_heat primary faster window in
    Option.get reading.comparison_minus_primary_joules in
  let reading = Tides.compare_interval_heat primary faster balanced in
  require (close balanced.start_years (expected_start 5.) && close (Tides.heat_interval_duration balanced) 5.
    && close (Option.get reading.primary_joules) (Option.get reading.comparison_joules)
    && delta (balanced.start_years -. 1.) > 0. && delta (balanced.start_years +. 1.) < 0.
    && Tides.equal_heat_interval faster primary measured = Some balanced)
    "a fixed-duration balance should be symmetric and separate the early and late leads";
  let long = 30. *. tau in
  let long_balance = Option.get (Tides.equal_heat_interval primary faster (interval long)) in
  let short = 1e-6 in
  let short_balance = Option.get (Tides.equal_heat_interval primary faster (interval short)) in
  let nearby_balance = Option.get (Tides.equal_heat_interval primary nearby measured) in
  require (close long_balance.start_years (expected_start long)
    && close (short_balance.start_years +. 0.5 *. short) cross
    && close nearby_balance.start_years (5. /. expm1 (10. /. tau)))
    "balancing should retain late-tail precision and the limits for short intervals and close responses";
  require (Tides.equal_heat_interval primary primary measured = None
    && Tides.equal_heat_interval primary faster (interval 0.) = None
    && Tides.equal_heat_interval (forecast synchronous 2.) (forecast synchronous 4.) measured = None
    && Tides.equal_heat_interval primary (forecast { body with spin = 0. } 4.) measured = None)
    "equal, zero-width, synchronous, and mismatched energy cases have no unique balance interval";
  let model_peaks ~span primary comparison interval =
    Tides.heat_interval_model_peaks ~span ~primary ~comparison interval in
  let peaks = model_peaks ~span:5 primary faster measured in
  let first, first_gap = Option.get peaks.primary_maximum in
  let second, second_gap = Option.get peaks.comparison_maximum in
  let expected_peak = 0.5 *. tau *. log (2. *. (1. +. exp (-10. /. tau))) in
  require (close first.start_years expected_peak && close (Tides.heat_interval_duration first) 5.
    && first_gap = delta first.start_years && first_gap < delta (first.start_years -. 1.)
    && first_gap < delta (first.start_years +. 1.) && first_gap < 0.
    && second = measured && second_gap = delta 0. && second_gap > 0.)
    "model peaks should find the interior turning point and the initial boundary";
  let reversed = model_peaks ~span:5 faster primary measured in
  let capped = model_peaks ~span:1 faster primary measured in
  let boundary, gap = Option.get capped.comparison_maximum in
  let outside_sample = Tides.relaxation_times_at_step ~span:5 61 *. tau in
  require (reversed.primary_maximum = Some (second, -.second_gap)
    && reversed.comparison_maximum = Some (first, -.first_gap)
    && boundary.start_years = faster.relaxation_years && first.start_years > boundary.start_years
    && 0. < gap && gap < -.first_gap && first_gap < delta outside_sample)
    "reversing responses should reverse the peaks, and narrowing the preview should choose its boundary";
  let short_preview = model_peaks ~span:1 primary faster (interval 1e-30) in
  let no_peak responses = responses.Tides.primary_maximum = None && responses.Tides.comparison_maximum = None in
  require (short_preview.primary_maximum = None && Option.is_some short_preview.comparison_maximum
    && no_peak (model_peaks ~span:5 primary primary measured)
    && no_peak (model_peaks ~span:5 primary faster (interval 0.))
    && no_peak (model_peaks ~span:5 primary (forecast { body with spin = 0. } 4.) measured))
    "unrepresentable shifts and unavailable or equal heats should omit the affected peaks";
  let sweep span comparison = Tides.heat_duration_sweep ~span ~primary ~comparison in
  let samples = Option.get (sweep 5 faster) in
  let narrow = Option.get (sweep 1 faster) in
  let final_sample = samples.(Tides.heat_duration_steps) in
  let sample = samples.(20) in
  require (Array.length samples = 101 && samples.(0).duration_years = 0. && no_peak samples.(0).model_peaks
    && final_sample.duration_years = 5. *. tau && sample.duration_years = tau
    && narrow.(100).model_peaks = model_peaks ~span:1 primary faster (interval sample.duration_years)
    && sample.model_peaks = model_peaks ~span:5 primary faster (interval sample.duration_years)
    && Array.for_all (fun sample -> no_peak sample.Tides.model_peaks) (Option.get (sweep 5 primary))
    && sweep 5 (forecast { body with spin = 1e200 } 4.) = None)
    "the duration sweep should measure each length from zero to the preview horizon and respect the chosen span";
  let csv = Tides.heat_duration_csv ~span:5 ~body_id:body.id ~reference_id:reference.id
    ~primary_seconds:2. ~comparison_seconds:4. samples in
  let rows = String.split_on_char '\n' csv |> List.map String.trim |> Array.of_list in
  let row cells = Array.of_list (String.split_on_char ',' cells) in
  let first = row rows.(1) and selected = row rows.(21) in
  let matches offset (window, gap) =
    float_of_string selected.(offset) = window.Tides.start_years
    && float_of_string selected.(offset + 1) = window.end_years
    && float_of_string selected.(offset + 2) = abs_float gap in
  require (Array.length rows = 103 && Array.length first = 13 && Array.sub first 7 6 = Array.make 6 ""
    && selected.(4) = "5" && selected.(5) = "20" && float_of_string selected.(6) = sample.duration_years
    && matches 7 (Option.get sample.model_peaks.primary_maximum)
    && matches 10 (Option.get sample.model_peaks.comparison_maximum))
    "the duration CSV should use the sweep's exact endpoints, positive lead magnitudes and empty fields for ties";
  let best = Tides.heat_duration_sweep_peaks samples in
  let primary_best = Option.get best.primary_duration_peak and second_best = Option.get best.comparison_duration_peak in
  let lead_at peak column = float_of_string (row rows.(peak.Tides.duration_step + 1)).(column) in
  let all_rows = Array.sub rows 1 (Array.length samples) in
  require (primary_best.duration_step = 100 && second_best.duration_step = 7
    && primary_best.lead_joules = lead_at primary_best 9 && second_best.lead_joules = lead_at second_best 12
    && Array.for_all (fun cells ->
      let values = row cells in
      let no_larger column peak = values.(column) = "" || float_of_string values.(column) <= peak.Tides.lead_joules in
      no_larger 9 primary_best && no_larger 12 second_best) all_rows)
    "the best lengths should agree with the largest lead in each exported column";
  let tied_lengths = Tides.heat_duration_sweep_peaks [| samples.(0); sample; sample |] in
  let equal_responses = Tides.heat_duration_sweep_peaks (Option.get (sweep 5 primary)) in
  let only_primary = Tides.heat_duration_sweep_peaks (Option.get (sweep 1 (forecast body 2e-6))) in
  require ((Option.get tied_lengths.primary_duration_peak).duration_step = 1
    && (Option.get tied_lengths.comparison_duration_peak).duration_step = 1
    && equal_responses.primary_duration_peak = None && equal_responses.comparison_duration_peak = None
    && Option.is_some only_primary.primary_duration_peak && only_primary.comparison_duration_peak = None)
    "the best lengths should favor the first tie and omit any response without a lead";
  let best_modelled span primary comparison = Tides.heat_duration_model_peaks ~span ~primary ~comparison in
  let exact = best_modelled 5 primary faster in
  let short_window, short_lead = Option.get exact.comparison_maximum in
  let long_window, long_lead = Option.get exact.primary_maximum in
  require (short_window.start_years = 0. && short_window.end_years = cross
    && short_lead = (Option.get (Tides.compare_interval_heat primary faster short_window).comparison_minus_primary_joules)
    && short_lead > second_best.lead_joules && close short_lead (Option.get (Tides.heat_limit_joules primary) /. 4.)
    && close (Tides.heat_interval_duration long_window) final_sample.duration_years
    && exact.primary_maximum = final_sample.model_peaks.primary_maximum && -.long_lead = primary_best.lead_joules)
    "the best modelled lengths should find the faster power crossing and the slower preview boundary";
  let reversed_exact = best_modelled 5 faster primary in
  let slow_response = forecast body 2e-6 in
  let clipped = best_modelled 1 primary slow_response in
  let clipped_window, clipped_lead = Option.get clipped.primary_maximum in
  require (reversed_exact.primary_maximum = Some (short_window, -.short_lead)
    && close (Tides.heat_interval_duration (fst (Option.get reversed_exact.comparison_maximum))) (5. *. faster.relaxation_years)
    && Option.get (Tides.heating_power_crossing_years primary slow_response) > tau
    && clipped_window.start_years = 0. && clipped_window.end_years = tau && clipped_lead < 0.
    && clipped.comparison_maximum = None && no_peak (best_modelled 5 primary primary)
    && no_peak (best_modelled 5 primary (forecast { body with spin = 1e200 } 4.)))
    "modelled lengths should respect the preview boundary, response order, and unavailable or equal heat"

let test_forecast_series () =
  let start = Tides.forecast_fractions 0. in
  let later = Tides.forecast_fractions 1. in
  require (start.spin_remaining = 1. && start.power_remaining = 1. && start.heat_fraction = 0.)
    "the normalized curves should start with full spin offset and power and no heat";
  require (close later.spin_remaining (exp (-1.)) && close later.power_remaining (exp (-2.))
    && close (later.power_remaining +. later.heat_fraction) 1.)
    "power and integrated heat should follow complementary normalized curves";
  let demo = Scenario.initial Scenario.Tidal_lock_demo in
  let reference = demo.bodies.(0) and body = demo.bodies.(1) in
  let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
  let model = Option.get (Tides.synchronization ~reference body orbit ~response_seconds:1.) in
  let archive = Tides.forecast_csv ~body_id:body.id ~reference_id:reference.id ~response_seconds:1. model in
  let rows = String.split_on_char '\n' (String.trim archive) |> Array.of_list in
  let row step = String.trim rows.(step + 1) |> String.split_on_char ',' |> Array.of_list in
  require (Array.length rows = 502 && String.trim rows.(0) =
    "body_id,reference_body_id,response_seconds,relaxation_times,elapsed_years,spin_rad_per_year,synchronous_spin_rad_per_year,torque_nm,heating_power_w,heat_generated_j,heat_remaining_j")
    "export should include its parameters, units, and all 501 slider positions";
  let first = row 0 and middle = row 100 and last = row 500 in
  let heat = Option.get (Tides.heating_after model ~years:model.relaxation_years) in
  let limit = Option.get (Tides.heat_limit_joules model) in
  require (first.(0) = "1" && first.(1) = "0" && first.(2) = "1" && first.(3) = "0.00"
    && float_of_string first.(5) = model.initial_spin && float_of_string first.(9) = 0.
    && float_of_string first.(10) = limit
    && float_of_string middle.(4) = model.relaxation_years
    && float_of_string middle.(8) = heat.power_watts && float_of_string middle.(9) = heat.heat_joules
    && close (float_of_string middle.(10)) (limit *. exp (-2.))
    && last.(3) = "5.00" && float_of_string last.(4) = 5. *. model.relaxation_years
    && close (float_of_string last.(10)) (limit *. exp (-10.)))
    "exported readings must match the model at the start, on the slider grid, and at the endpoint";
  let short = Tides.forecast_csv ~span:1 ~body_id:body.id ~reference_id:reference.id ~response_seconds:1. model in
  let rows = String.split_on_char '\n' (String.trim short) |> Array.of_list in
  let second = String.split_on_char ',' (String.trim rows.(2)) |> Array.of_list in
  require (Array.length rows = 502 && second.(3) = "0.002"
    && float_of_string second.(4) = 0.002 *. model.relaxation_years)
    "zooming in should keep 501 samples and export the fractional relaxation times accurately"

let test_comparison_csv () =
  let demo = Scenario.initial Scenario.Tidal_lock_demo in
  let reference = demo.bodies.(0) and body = demo.bodies.(1) in
  let forecast body response_seconds =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Option.get (Tides.synchronization ~reference body orbit ~response_seconds) in
  let export ?(span = Tides.default_preview_span) ?(comparison_seconds = 4.) ?reduction_percent ?heat_target_percent body =
    let primary = forecast body 2. and comparison = forecast body comparison_seconds in
    let csv = Tides.comparison_csv ~span ~body_id:body.id ~reference_id:reference.id
      ~reduction_percent ~heat_target_percent ~primary:(2., primary) ~comparison:(comparison_seconds, comparison) in
    let rows = String.split_on_char '\n' (String.trim csv)
      |> List.map (fun line -> String.trim line |> String.split_on_char ',' |> Array.of_list)
      |> Array.of_list in
    rows, primary, comparison
  in
  let rows, primary, comparison = export ~reduction_percent:95. ~heat_target_percent:90. body in
  let header = rows.(0) in
  require (Array.length rows = 502 && Array.for_all (fun row -> Array.length row = 26) rows
    && header.(5) = "elapsed_years" && header.(10) = "primary_spin_difference_remaining_percent"
    && header.(18) = "comparison_heating_power_w"
    && Array.sub header 20 4 = [| "heat_target_percent"; "heat_target_j"; "primary_heat_target_elapsed_years"
                               ; "comparison_heat_target_elapsed_years" |]
    && header.(24) = "primary_heat_remaining_j" && header.(25) = "comparison_heat_remaining_j")
    "both responses should have labeled columns at each of the 501 primary slider positions";
  let limit = Option.get (Tides.heat_limit_joules primary) in
  let heat_target_time (model : Tides.synchronization) = 0.5 *. log 10. *. model.relaxation_years in
  let check_response model row offset years =
    let spin = Option.get (Tides.spin_after model ~years) in
    let heat = Option.get (Tides.heating_after model ~years) in
    let target = Option.get (Tides.spin_reduction_target model ~percent:95.) in
    let number index = float_of_string row.(offset + index) in
    require (number 0 = target.elapsed_years && number 1 = spin
      && close (number 2) (100. *. exp (-.years /. model.relaxation_years))
      && number 3 = heat.torque_nm && number 4 = heat.power_watts && number 5 = heat.heat_joules)
      "every exported spin and heating reading should come from the shared physical time"
  in
  for step = 0 to Tides.preview_steps do
    let row = rows.(step + 1) in
    let years = Tides.relaxation_times_at_step step *. primary.relaxation_years in
    require (row.(0) = "1" && row.(1) = "0" && row.(2) = "2" && row.(3) = "4"
      && int_of_string row.(4) = step && float_of_string row.(5) = years
      && row.(6) = "95" && float_of_string row.(7) = primary.synchronous_spin)
      "comparison rows should record the pair, assumptions, and exact primary slider time";
    check_response primary row 8 years;
    check_response comparison row 14 years;
    require (close (float_of_string row.(24)) (limit *. exp (-2. *. years /. primary.relaxation_years))
      && close (float_of_string row.(25)) (limit *. exp (-2. *. years /. comparison.relaxation_years)))
      "both remaining heat columns should use the same elapsed time and their own response";
    require (row.(20) = "90" && close (float_of_string row.(21)) (0.9 *. limit)
      && close (float_of_string row.(22)) (heat_target_time primary)
      && close (float_of_string row.(23)) (heat_target_time comparison))
      "each sample should carry the same heat energy target and exact crossing times"
  done;
  let extended, _, _ = export ~span:20 ~reduction_percent:95. ~heat_target_percent:90. body in
  let end_time = 20. *. primary.relaxation_years in
  require (Array.length extended = 502 && extended.(501).(4) = "500"
    && float_of_string extended.(501).(5) = end_time
    && extended.(26).(5) = rows.(101).(5) && Array.sub extended.(501) 20 4 = Array.sub rows.(501) 20 4)
    "an extended comparison should preserve physical readings at common samples and exact heat target metadata";
  check_response primary extended.(26) 8 primary.relaxation_years;
  check_response comparison extended.(26) 14 primary.relaxation_years;
  check_response comparison extended.(501) 14 end_time;
  let no_target, _, _ = export body in
  let no_heat_target, _, _ = export ~reduction_percent:95. body in
  let empty_heat_target row = Array.sub row 20 4 = [| ""; ""; ""; "" |] in
  for index = 1 to Tides.preview_steps + 1 do
    require (Array.sub no_heat_target.(index) 0 20 = Array.sub rows.(index) 0 20
      && Array.sub no_heat_target.(index) 24 2 = Array.sub rows.(index) 24 2
      && empty_heat_target no_heat_target.(index))
      "clearing the heat target should only clear its metadata"
  done;
  require (no_target.(101).(6) = "" && no_target.(101).(8) = "" && no_target.(101).(14) = ""
    && no_target.(101).(18) = rows.(101).(18))
    "without a target the shared-time comparison readings should still be available";
  List.iter (fun percent ->
    let invalid, _, _ = export ~heat_target_percent:percent body in
    require (empty_heat_target invalid.(101)) "invalid percentages should leave the heat target blank") [ 0.; 100.; nan ];
  let late, _, slower = export ~span:1 ~comparison_seconds:0.4 ~heat_target_percent:90. body in
  require (float_of_string late.(501).(22) > float_of_string late.(501).(5)
    && close (float_of_string late.(501).(23)) (heat_target_time slower))
    "crossing times should still export when they fall outside the preview";
  let synchronous, _, _ = export ~reduction_percent:95. ~heat_target_percent:90.
    { body with spin = primary.synchronous_spin } in
  let row = synchronous.(101) in
  require (row.(8) = "" && row.(14) = "" && row.(10) = "0" && row.(16) = "0"
    && float_of_string row.(12) = 0. && float_of_string row.(19) = 0.
    && Array.sub row 20 4 = [| "90"; ""; ""; "" |] && row.(24) = "0" && row.(25) = "0")
    "synchronous starts should have zero remaining spin and heating and no target time";
  let extreme, extreme_model, _ = export ~heat_target_percent:90. { body with spin = 1e200 } in
  let row = extreme.(101) in
  require (Tides.heat_limit_joules extreme_model = None && row.(9) <> "" && row.(15) <> ""
    && row.(20) = "90" && List.for_all (fun index -> row.(index) = "") [ 11; 12; 13; 17; 18; 19; 21; 22; 23; 24; 25 ])
    "unavailable heating values should leave only their cells blank"

let test_heat_interval_csv () =
  let demo = Scenario.initial Scenario.Tidal_lock_demo in
  let reference = demo.bodies.(0) and body = demo.bodies.(1) in
  let forecast body response_seconds =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Option.get (Tides.synchronization ~reference body orbit ~response_seconds) in
  let primary = forecast body 2. and comparison = forecast body 4. in
  let export primary comparison interval =
    let csv = Tides.heat_interval_csv ~body_id:body.id ~reference_id:reference.id
      ~primary:(2., primary) ~comparison:(4., comparison) interval in
    match String.split_on_char '\n' csv with
    | [ header; row; "" ] -> String.trim header, Array.of_list (String.split_on_char ',' (String.trim row))
    | _ -> failwith "an interval export must contain exactly one data row" in
  let start_years = 30. *. primary.relaxation_years in
  let end_years = start_years +. (1e-8 *. primary.relaxation_years) in
  let interval = Option.get (Tides.heat_interval ~start_years ~end_years) in
  let header, row = export primary comparison interval in
  require (header = "body_id,reference_body_id,primary_response_seconds,comparison_response_seconds,\
    start_elapsed_years,end_elapsed_years,primary_interval_heat_j,comparison_interval_heat_j,comparison_minus_primary_heat_j"
    && Array.length row = 9 && Array.sub row 0 4 = [| "1"; "0"; "2"; "4" |]
    && float_of_string row.(4) = start_years && float_of_string row.(5) = end_years
    && float_of_string row.(6) = Option.get (Tides.heat_in_interval primary interval)
    && float_of_string row.(7) = Option.get (Tides.heat_in_interval comparison interval)
    && float_of_string row.(6) > 0. && float_of_string row.(7) > 0.
    && float_of_string row.(8) = float_of_string row.(7) -. float_of_string row.(6)
    && float_of_string row.(8) < 0.)
    "interval export should retain exact endpoints, both late measurements, and their negative difference";
  let early = Option.get (Tides.heat_interval ~start_years:0. ~end_years:5.) in
  let difference first second = (Tides.compare_interval_heat first second early).comparison_minus_primary_joules in
  let gap = Option.get (difference primary comparison) in
  let instant = Option.get (Tides.heat_interval ~start_years ~end_years:start_years) in
  let _, zero = export primary comparison instant in
  let extreme = { body with spin = 1e200 } in
  let _, unavailable = export (forecast extreme 2.) (forecast extreme 4.) interval in
  require (gap > 0. && difference comparison primary = Some (-.gap) && difference primary primary = Some 0.)
    "faster responses should lead early, swapping responses should invert the gap, and equal runs should tie";
  require (Array.sub zero 6 3 = [| "0"; "0"; "0" |] && Array.sub unavailable 6 3 = [| ""; ""; "" |]
    && difference primary (forecast extreme 4.) = None)
    "interval export should distinguish a tie from unavailable values";
  let sweep span interval =
    Tides.heat_interval_sweep_csv ~span ~body_id:body.id ~reference_id:reference.id
      ~primary:(2., primary) ~comparison:(4., comparison) interval
    |> String.trim |> String.split_on_char '\n'
    |> List.map (fun row -> Array.of_list (String.split_on_char ',' (String.trim row))) |> Array.of_list in
  let rows = sweep 5 early in
  require (Array.length rows = Tides.preview_steps + 2 && Array.for_all (fun row -> Array.length row = 11) rows
    && rows.(0).(4) = "forecast_step" && rows.(0).(7) = "interval_duration_years"
    && rows.(0).(10) = "comparison_minus_primary_heat_j")
    "the sweep should include all 501 forecast positions and their column names";
  for step = 0 to Tides.preview_steps do
    let row = rows.(step + 1) in
    let start_years = Tides.relaxation_times_at_step step *. primary.relaxation_years in
    let end_years = start_years +. 5. in
    let window = Option.get (Tides.heat_interval ~start_years ~end_years) in
    let first = Option.get (Tides.heat_in_interval primary window) in
    let second = Option.get (Tides.heat_in_interval comparison window) in
    require (Array.sub row 0 4 = [| "1"; "0"; "2"; "4" |] && int_of_string row.(4) = step
      && float_of_string row.(5) = start_years && float_of_string row.(6) = end_years && row.(7) = "5"
      && float_of_string row.(8) = first && float_of_string row.(9) = second && float_of_string row.(10) = second -. first)
      "each sample should export both endpoints and the exact heat calculations"
  done;
  let longer = sweep 10 early in
  let narrow = sweep 5 (Option.get (Tides.heat_interval ~start_years:0. ~end_years:1e-30)) in
  require (Array.sub longer.(51) 5 6 = Array.sub rows.(101) 5 6
    && float_of_string longer.(501).(6) > float_of_string longer.(501).(5)
    && narrow.(1).(6) <> "" && narrow.(2).(5) = rows.(2).(5) && narrow.(2).(6) = ""
    && Array.sub narrow.(2) 8 3 = [| ""; ""; "" |])
    "the sweep should preserve common starts across previews and retain rows when the interval cannot move";
  let samples = Tides.heat_interval_sweep ~span:5 ~primary ~comparison early in
  let peaks = Tides.heat_interval_sweep_peaks samples in
  let first = Option.get peaks.primary_peak and second = Option.get peaks.comparison_peak in
  let gaps = Array.sub rows 1 (Array.length rows - 1) in
  require (first.step = 61 && second.step = 0
    && float_of_string rows.(first.step + 1).(10) = first.gap_joules
    && float_of_string rows.(second.step + 1).(10) = second.gap_joules
    && Array.for_all (fun row ->
      let gap = float_of_string row.(10) in
      first.gap_joules <= gap && gap <= second.gap_joules) gaps
    && first.interval.start_years = float_of_string rows.(first.step + 1).(5)
    && first.interval.end_years = float_of_string rows.(first.step + 1).(6))
    "both largest leads should point to the exact intervals in the sampled export";
  let ties = Tides.heat_interval_sweep_peaks [| samples.(0); samples.(0) |] in
  let equal = Tides.heat_interval_sweep_peaks (Tides.heat_interval_sweep ~span:5 ~primary ~comparison:primary early) in
  require (ties.primary_peak = None && (Option.get ties.comparison_peak).step = 0
    && equal.primary_peak = None && equal.comparison_peak = None)
    "tied peak values should select the earliest sample and a tied curve should have no leader";
  let report span seconds comparison =
    let peaks = Tides.heat_duration_model_peaks ~span ~primary ~comparison in
    let rows = Tides.heat_duration_model_peaks_csv ~span ~body_id:body.id ~reference_id:reference.id
      ~primary:(2., primary) ~comparison:(seconds, comparison) peaks
      |> String.trim |> String.split_on_char '\n'
      |> List.map (fun row -> Array.of_list (String.split_on_char ',' (String.trim row))) |> Array.of_list in
    peaks, rows in
  let optima, optimal_rows = report 5 4. comparison in
  let matches row leader peak =
    let interval, gap = Option.get peak in
    let _, measured = export primary comparison interval in
    Array.length row = 12 && Array.sub row 0 4 = Array.sub measured 0 4
    && row.(4) = "5" && row.(5) = leader && Array.sub row 6 2 = Array.sub measured 4 2
    && float_of_string row.(8) = Tides.heat_interval_duration interval
    && Array.sub row 9 3 = Array.sub measured 6 3 && float_of_string row.(11) = gap in
  require (Array.length optimal_rows = 3 && optimal_rows.(0).(5) = "leading_response"
    && matches optimal_rows.(1) "primary" optima.primary_maximum
    && matches optimal_rows.(2) "comparison" optima.comparison_maximum)
    "the best-interval report should preserve both single-interval exports and label their leads";
  let _, clipped = report 1 2e-6 (forecast body 2e-6) in
  let _, equal_report = report 5 2. primary in
  require (Array.length clipped = 2 && clipped.(1).(4) = "1" && clipped.(1).(5) = "primary"
    && float_of_string clipped.(1).(7) = primary.relaxation_years && Array.length equal_report = 1)
    "the best-interval report should omit a response that never leads and retain the clipped interval"

let test_spin_reduction_target () =
  let demo = Scenario.initial Scenario.Tidal_lock_demo in
  let reference = demo.bodies.(0) and body = demo.bodies.(1) in
  let forecast body response_seconds =
    let orbit = Option.get (Orbit_estimate.estimate ~reference body) in
    Option.get (Tides.synchronization ~reference body orbit ~response_seconds) in
  let model = forecast body 1. in
  let span ~minimum times =
    Tides.preview_span_covering ~minimum model ~years:(times *. model.relaxation_years) in
  require (span ~minimum:5 0.5 = Some 5
    && span ~minimum:1 5. = Some 5
    && span ~minimum:5 9.25 = Some 10
    && span ~minimum:10 11. = Some 20
    && span ~minimum:20 50. = Some 50
    && span ~minimum:5 50.1 = None
    && span ~minimum:5 (-1.) = None
    && span ~minimum:5 infinity = None)
    "an event should use the smallest finite supported span that covers its time and does not shrink the preview";
  let sample ~minimum times =
    Tides.nearest_preview_sample ~minimum model ~years:(times *. model.relaxation_years) in
  require (sample ~minimum:5 0. = Some (5, 0)
    && sample ~minimum:5 1.002 = Some (5, 100)
    && sample ~minimum:5 1.006 = Some (5, 101)
    && sample ~minimum:5 5. = Some (5, 500)
    && sample ~minimum:20 1. = Some (20, 25)
    && sample ~minimum:5 5.4 = Some (10, 270)
    && sample ~minimum:5 50. = Some (50, 500)
    && sample ~minimum:5 51. = None && sample ~minimum:5 nan = None)
    "direct time seeks should pick the nearest sample, include both endpoints, and extend only when needed";
  let read model percent = Option.get (Tides.spin_reduction_target model ~percent) in
  let ninety = read model Tides.default_reduction_percent in
  let at_target = Option.get (Tides.spin_after model ~years:ninety.elapsed_years) in
  require (close ninety.elapsed_years (log 10. *. model.relaxation_years)
    && close (at_target -. model.synchronous_spin) (0.1 *. (model.initial_spin -. model.synchronous_spin))
    && ninety.preview_step = Some 231)
    "the original 90 percent target should preserve its time and jump to the next satisfying preview position";
  let required model response_seconds years =
    Tides.response_for_target model ~response_seconds ~percent:95. ~years in
  let deadline = (read model 95.).elapsed_years /. 2. in
  let response = Option.get (required model 1. deadline) in
  let applied = read (forecast body response) 95. in
  require (close response 2. && close applied.elapsed_years deadline
    && close (Option.get (required (forecast body 3.) 3. deadline)) response
    && close (Option.get (required model 1. (2. *. deadline))) 1.)
    "the calculated response should meet the deadline and be independent of the starting response";
  let heat_response model response_seconds percent years =
    Tides.response_for_target ~goal:Tides.Heat_fraction model ~response_seconds ~percent ~years in
  let heat_seconds = Option.get (heat_response model 1. 95. deadline) in
  let heat_model = forecast body heat_seconds in
  let generated = Option.get (Tides.heating_after heat_model ~years:deadline) in
  let limit = Option.get (Tides.heat_limit_joules heat_model) in
  require (close heat_seconds (response /. 2.) && close (generated.heat_joules /. limit) 0.95
    && close (Option.get (heat_response (forecast body 3.) 3. 95. deadline)) heat_seconds)
    "the heat estimate should reproduce the chosen heat share at the deadline for either starting response";
  require (heat_response model 1. 0. deadline = None
    && heat_response model 1. 100. deadline = None && heat_response model 1. 95. 0. = None
    && heat_response (forecast { body with spin = 1e200 } 1.) 1. 95. deadline = None)
    "heat targets need an attainable share, a positive deadline, and a finite energy limit";
  let target_joules = 4e27 in
  let percent_at joules = Tides.heat_target_percent model ~joules in
  let percent = Option.get (percent_at target_joules) in
  let energy_response = Option.get (heat_response model 1. percent 50.) in
  let energy_model = forecast body energy_response in
  let target_reading = Option.get (Tides.heating_after energy_model ~years:50.) in
  require (close percent (100. *. target_joules /. limit)
    && close (Option.get (Tides.heat_target_joules model ~percent)) target_joules
    && close target_reading.heat_joules target_joules
    && Option.get (percent_at (limit *. (1. -. 1e-12))) < 100.)
    "an absolute heat target should round trip through the equivalent share and the applied response";
  List.iter (fun joules -> require (percent_at joules = None)
    "absolute heat targets must be positive, finite, and strictly below the heat limit")
    [ 0.; -1.; nan; infinity; limit; 2. *. limit ];
  let synchronous = forecast { body with spin = model.synchronous_spin } 1. in
  require (Tides.heat_target_percent synchronous ~joules:target_joules = None
    && Tides.heat_target_percent (forecast { body with spin = 1e200 } 1.) ~joules:target_joules = None)
    "the energy target needs a positive finite heat limit";
  let heat_target ?span model = Tides.forecast_target ~goal:Tides.Heat_fraction ~preview_clock:(forecast body 1.)
    ?span model ~percent:90. in
  let primary_heat = Option.get (heat_target model) in
  let slower_heat_model = forecast body 0.2 in
  let slower_heat = Option.get (heat_target slower_heat_model) in
  let extended_heat = Option.get (heat_target ~span:10 slower_heat_model) in
  let share_at years =
    (Option.get (Tides.heating_after slower_heat_model ~years)).heat_joules /. limit in
  let share_at_step step = share_at (Tides.relaxation_times_at_step ~span:10 step *. model.relaxation_years) in
  require (close primary_heat.elapsed_years (ninety.elapsed_years /. 2.)
    && primary_heat.preview_step = Some 116 && slower_heat.preview_step = None
    && extended_heat.preview_step = Some 288 && close (share_at slower_heat.elapsed_years) 0.9
    && share_at_step 287 < 0.9 && share_at_step 288 >= 0.9
    && heat_target (forecast { body with spin = model.synchronous_spin } 1.) = None)
    "heat targets use the common clock and jump to the first sample that reaches the chosen share";
  require (List.for_all (fun years -> required model 1. years = None) [ 0.; -1.; nan; infinity; Float.min_float /. 1024. ]
    && required model 0. deadline = None
    && Tides.response_for_target model ~response_seconds:1. ~percent:100. ~years:deadline = None)
    "invalid deadlines, out-of-range responses, and unattainable reductions need no estimate";
  let half = read model 50. and fast = read (forecast body 2.) 50. in
  let first_step = Option.get half.preview_step in
  let remaining step = (Tides.forecast_fractions (Tides.relaxation_times_at_step step)).spin_remaining in
  require (close fast.elapsed_years (half.elapsed_years /. 2.)
    && fast.preview_step = half.preview_step
    && remaining first_step <= 0.5 && remaining (first_step - 1) > 0.5)
    "response should rescale the elapsed time while the first satisfying slider step remains fixed";
  let faster = forecast body 2. in
  let own_target = read faster 95. in
  let shared = Option.get (Tides.spin_reduction_target ~preview_clock:model faster ~percent:95.) in
  let time step = Tides.relaxation_times_at_step step *. model.relaxation_years in
  let second_remaining step =
    Tides.spin_remaining_percent faster ~relaxation_times:(time step /. faster.relaxation_years) in
  require (shared.elapsed_years = own_target.elapsed_years && own_target.preview_step = Some 300
    && shared.preview_step = Some 150 && second_remaining 149 > 5. && second_remaining 150 <= 5.)
    "the faster response should jump to the first qualifying position on the primary time grid";
  let slower = forecast body 0.25 in
  let late = Option.get (Tides.spin_reduction_target ~preview_clock:model slower ~percent:95.) in
  let extended_late = Option.get (Tides.spin_reduction_target ~span:20 ~preview_clock:model slower ~percent:95.) in
  require (late.preview_step = None && extended_late.preview_step = Some 300
    && extended_late.elapsed_years = late.elapsed_years
    && Tides.spin_reduction_target ~preview_clock:model model ~percent:90. = Some ninety)
    "a longer shared grid should reveal the late target, and equal responses should seek the same position";
  let retrograde = forecast { body with spin = -.body.spin } 1. in
  let retrograde_half = read retrograde 50. in
  let spin = Option.get (Tides.spin_after retrograde ~years:retrograde_half.elapsed_years) in
  require (retrograde_half.elapsed_years = half.elapsed_years
    && close (spin -. retrograde.synchronous_spin) (0.5 *. (retrograde.initial_spin -. retrograde.synchronous_spin)))
    "the reduction target should apply to the absolute offset for either starting spin direction";
  let end_inside = read model 99.325 and beyond = read model 99.99 in
  let extended = Option.get (Tides.spin_reduction_target ~span:20 model ~percent:99.99) in
  require (extended.elapsed_years = beyond.elapsed_years && extended.preview_step = Some 231)
    "changing the span should make a late target seekable while preserving its elapsed time";
  let tiny = read model 1e-12 in
  let almost_total = read model 99.99999999999999 in
  require (end_inside.preview_step = Some Tides.preview_steps && beyond.preview_step = None
    && beyond.elapsed_years > 5. *. model.relaxation_years
    && tiny.preview_step = Some 1 && close tiny.relaxation_times 1e-14
    && close almost_total.relaxation_times (-.log ((100. -. 99.99999999999999) /. 100.)))
    "edge targets should retain precision and keep beyond-preview times available";
  List.iter (fun percent -> require (Tides.spin_reduction_target model ~percent = None)
    "a reduction target must lie strictly between zero and 100 percent") [ -1.; 0.; 100.; 101.; nan; infinity ];
  let synchronous = forecast { body with spin = model.synchronous_spin } 1. in
  require (Tides.is_synchronous synchronous && Tides.spin_reduction_target synchronous ~percent:50. = None)
    "an already synchronous start has no spin reduction target";
  require (required synchronous 1. deadline = None && heat_response synchronous 1. 95. deadline = None)
    "an already synchronous start requires no response estimate"

let () =
  test_acceleration ();
  test_close_pass ();
  test_synchronization ();
  test_tidal_heating ();
  test_heating_power_crossing ();
  test_forecast_series ();
  test_comparison_csv ();
  test_heat_interval_csv ();
  test_spin_reduction_target ()
