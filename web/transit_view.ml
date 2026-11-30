open Js_of_ocaml
open Orbit
open Browser

let time frame =
  let elapsed = Transit.hours frame in
  if elapsed = 0. then "0.00 h" else Printf.sprintf "%+.2f h" elapsed

let alternate brightness (fits : Transit.fits) =
  match brightness with
  | Transit.Uniform -> "Limb-darkened", fits.limb_darkened
  | Transit.Limb_darkening -> "Uniform-disc", fits.uniform

let comparison (setup : Transit.setup) (observation : Transit.result) ~best ~trial =
  let overlay label fits =
    let model, fit = alternate setup.brightness fits in
    Some ("Simulated curve", model ^ label, fit.flux)
  in
  match setup.fit_overlay, trial, best with
  | true, Some fits, _ -> overlay " trial" fits
  | true, None, Some fits -> overlay " fit" fits
  | _ when setup.brightness = Transit.Limb_darkening ->
    let uniform = Array.map (fun (sample : Transit.reading) -> sample.uniform_flux) observation.samples in
    Some ("Limb darkening", "Uniform disc", uniform)
  | _ -> None

let start ?coverage_trial (setup : Transit.setup) =
  let trajectory = Transit.trajectory () in
  let selection = ref setup in
  let observe (setup : Transit.setup) =
    let result = Transit.observe trajectory setup in
    result, Transit.fit_radius ~fit_method:setup.fit_method trajectory result
  in
  let measurement = ref (observe setup) in
  let sensitivity (observation, _) = lazy (Transit.fit_sensitivity trajectory observation) in
  let profile = ref (sensitivity !measurement) in
  let trial = ref None in
  let reference = ref None in
  let compare () =
    let observation, fits = !measurement in
    reference := comparison !selection observation ~best:fits ~trial:(Option.map snd !trial)
  in
  let render_trial () =
    Option.iter (fun (index, (fits : Transit.fits)) ->
      let angle = Printf.sprintf "%.1f°" (Transit.trial_degrees index) in
      let reading id (fit : Transit.fit) =
        set id (Printf.sprintf "%.3f Rⱼ" fit.jupiter_radii);
        set (id ^ "-rms") (Printf.sprintf "%.1f ppm RMS" fit.rms_ppm)
      in
      set_input "transit-trial-angle" (string_of_int index);
      attribute (get "transit-trial-angle") "aria-valuetext" angle;
      set "transit-trial-degrees" angle;
      reading "transit-trial-uniform" fits.uniform;
      reading "transit-trial-limb" fits.limb_darkened;
      Option.iter (Transit_plot.sensitivity ~trial:index) (Lazy.force !profile)) !trial
  in
  let trials = get "transit-trials" in
  let refresh_trial () =
    let observation, fits = !measurement in
    let available = (!selection).fit_method = Transit.Radius_and_angle && Option.is_some fits in
    hide "transit-trials" (not available);
    if not available then selection := { !selection with trial = None };
    trial := Option.bind (!selection).trial (fun index ->
      Option.map (fun fits -> index, fits) (Transit.fit_trial ~index trajectory observation));
    if Option.is_some !trial then attribute trials "open" ""
    else trials##removeAttribute (string "open");
    compare ();
    render_trial ()
  in
  let frame = ref (Option.value setup.frame ~default:Transit.midpoint) in
  let current_setup () = { !selection with frame = Some !frame } in
  let playing = ref false and sharing = ref false in
  let moments : (string * (Transit.moments -> int)) list =
    [ "transit-ingress", (fun m -> m.ingress)
    ; "transit-deepest", (fun m -> m.deepest)
    ; "transit-egress", (fun m -> m.egress) ]
  in
  let render () =
    let observation, fits = !measurement in
    let current = observation.samples.(!frame) in
    let brightness = (!selection).brightness in
    let show_fit = (!selection).fit_overlay && Option.is_some fits in
    let compare_uniform = brightness = Transit.Limb_darkening && not show_fit in
    let clock = time !frame in
    set "transit-overlay-label" (if Option.is_some !trial then "Overlay the alternate trial" else "Overlay the alternate fit");
    set "transit-time" clock;
    set "transit-flux" (Printf.sprintf "%.3f%%" (100. *. current.flux));
    set "transit-depth" (Printf.sprintf "%.3f%%" (100. *. observation.depth));
    hide "transit-uniform-reading" (not compare_uniform);
    hide "transit-comparison-key" (Option.is_none !reference);
    Option.iter (fun (primary, model, _) ->
      set "transit-observed-key" primary;
      set "transit-reference-key" model) !reference;
    set "transit-uniform-depth" (Printf.sprintf "%.3f%%" (100. *. observation.uniform_depth));
    set "transit-fit-description"
      (if (!selection).fit_method = Transit.Radius_and_angle then
         "The fit matches the measured depth at each angle from 0° to 8°, then compares all 481 samples. Radii are in Jupiter radii."
       else
         "The fit uses the supplied stellar size and viewing angle. Radii are in Jupiter radii. RMS error uses all 481 samples.");
    let render_fit id select =
      let fitted = Option.map select fits in
      let show measure format =
        Option.fold ~none:"—" ~some:(fun (fit : Transit.fit) -> format (measure fit)) fitted
      in
      set id (show (fun fit -> fit.jupiter_radii) (Printf.sprintf "%.3f"));
      let angle = Option.bind fitted (fun fit -> fit.angle_degrees) in
      hide (id ^ "-angle") (Option.is_none angle);
      set (id ^ "-angle") (Option.fold ~none:"" ~some:(Printf.sprintf "%.3f° above plane") angle);
      hide (id ^ "-rms") (Option.is_none fitted);
      set (id ^ "-rms") (show (fun fit -> fit.rms_ppm) (Printf.sprintf "%.1f ppm RMS"))
    in
    render_fit "transit-fit-uniform" (fun fitted -> fitted.uniform);
    render_fit "transit-fit-limb" (fun fitted -> fitted.limb_darkened);
    hide "transit-fit-empty" (Option.is_some fits);
    disable "transit-fit-overlay" (Option.is_none fits);
    set_checked "transit-fit-overlay" show_fit;
    set "transit-model-description"
      (if brightness = Transit.Limb_darkening then
         "The star’s edge is 40% as bright as its centre in this model. The planet follows a circular orbit at 0.05 AU."
       else
         "The star has uniform brightness. The planet blocks light where the two discs overlap. Its mass and circular orbit at 0.05 AU stay fixed as you change its radius.");
    set "transit-kind" (match observation.kind with Full -> "Full transit" | Grazing -> "Grazing transit" | Miss -> "No transit");
    set "transit-duration"
      (Option.fold ~none:"—" ~some:(fun (m : Transit.moments) -> Printf.sprintf "%.2f h" m.duration_hours) observation.moments);
    set_input "transit-playhead" (string_of_int !frame);
    attribute (get "transit-playhead") "aria-valuetext" clock;
    attribute (get "transit-playhead") "style" (Printf.sprintf "--progress:%.4f%%"
      (100. *. float_of_int !frame /. float_of_int Transit.intervals));
    set "transit-play" (if !playing then "Pause" else if !frame = Transit.intervals then "Play from start" else "Play");
    List.iter (fun (id, pick) ->
      let index = Option.map pick observation.moments in
      disable id (Option.is_none index);
      set (id ^ "-time") (Option.fold ~none:"—" ~some:time index)) moments;
    hide "transit-share-box" (not !sharing);
    attribute (get "transit-share") "aria-expanded" (string_of_bool !sharing);
    if !sharing then (
      let url = Share_link.absolute (Transit.query (current_setup ())) in
      if Js.to_string (input "transit-url")##.value <> url then set "transit-share-status" "";
      set_input "transit-url" url);
    Transit_plot.sky (!selection).radius brightness observation ~frame:!frame;
    Transit_plot.curve observation ~reference:(Option.map (fun (_, _, flux) -> flux) !reference)
      ~frame:!frame ~inspect_depth:(Option.is_some !trial)
  in
  let seek index =
    playing := false;
    frame := index;
    render ()
  in
  hide "sandbox" true;
  hide "transit" false;
  let update_photometry = Transit_photometry.start ?coverage_trial ~initial:setup.photometry ~current_setup (fst !measurement)
    ~on_change:(fun photometry ->
      selection := { !selection with photometry };
      render ()) in
  let change setup =
    selection := setup;
    measurement := observe setup;
    profile := sensitivity !measurement;
    refresh_trial ();
    update_photometry (fst !measurement);
    seek !frame
  in
  let set_trial index =
    if (!selection).trial <> index then (
      selection := { !selection with trial = index };
      refresh_trial ();
      render ())
  in
  (get "sandbox-nav")##removeAttribute (string "aria-current");
  attribute (get "transit-nav") "aria-current" "page";
  attribute (get "transit-playhead") "max" (string_of_int Transit.intervals);
  attribute (get "transit-trial-angle") "max" (string_of_int Transit.trial_steps);
  set_select "transit-radius" (Transit.radius_key setup.radius);
  set_select "transit-tilt" (Transit.tilt_key setup.tilt);
  set_select "transit-brightness" (Transit.brightness_key setup.brightness);
  set_select "transit-fit-method" (Transit.fit_method_key setup.fit_method);
  on (select "transit-radius") Dom_html.Event.change (fun _ ->
    Option.iter (fun radius -> change { !selection with radius }) (Transit.radius_of_key (get_select "transit-radius")));
  on (select "transit-tilt") Dom_html.Event.change (fun _ ->
    Option.iter (fun tilt -> change { !selection with tilt }) (Transit.tilt_of_key (get_select "transit-tilt")));
  on (select "transit-brightness") Dom_html.Event.change (fun _ ->
    Option.iter (fun brightness -> change { !selection with brightness })
      (Transit.brightness_of_key (get_select "transit-brightness")));
  on (select "transit-fit-method") Dom_html.Event.change (fun _ ->
    Option.iter (fun fit_method ->
      let observation, _ = !measurement in
      selection := { !selection with fit_method };
      measurement := observation, Transit.fit_radius ~fit_method trajectory observation;
      refresh_trial ();
      seek !frame) (Transit.fit_method_of_key (get_select "transit-fit-method")));
  on trials (Dom_html.Event.make "toggle") (fun _ ->
    if Js.to_bool (trials##hasAttribute (string "open")) then (
      if Option.is_none (!selection).trial then (
        let _, fits = !measurement in
        let matching (fits : Transit.fits) =
          match (!selection).brightness with Transit.Uniform -> fits.uniform | Transit.Limb_darkening -> fits.limb_darkened
        in
        let angle = Option.bind (Option.map matching fits) (fun fit -> fit.angle_degrees) in
        Option.iter (fun angle ->
          let index = Float.round (angle /. Transit.trial_degrees 1) |> int_of_float in
          set_trial (Some index)) angle))
    else set_trial None);
  let trial_slider = input "transit-trial-angle" in
  on trial_slider Dom_html.Event.input (fun _ ->
    Option.iter (fun index -> set_trial (Some index)) (int_of_string_opt (Js.to_string trial_slider##.value)));
  on (get "transit-sensitivity") Dom_html.Event.click (fun event ->
    set_trial (Some (Transit_plot.select_trial event)));
  let overlay = input "transit-fit-overlay" in
  on overlay Dom_html.Event.change (fun _ ->
    selection := { !selection with fit_overlay = Js.to_bool overlay##.checked };
    compare ();
    seek !frame);
  let slider = input "transit-playhead" in
  on slider Dom_html.Event.input (fun _ -> Option.iter seek (int_of_string_opt (Js.to_string slider##.value)));
  on (get "transit-curve") Dom_html.Event.click (fun event -> seek (Transit_plot.select_frame event));
  List.iter (fun (id, pick) -> click id (fun () ->
    let observation, _ = !measurement in
    Option.iter (fun m -> seek (pick m)) observation.moments)) moments;
  click "transit-restart" (fun () -> seek 0);
  click "transit-play" (fun () ->
    if !frame = Transit.intervals then frame := 0;
    playing := not !playing;
    render ());
  click "transit-share" (fun () ->
    playing := false;
    sharing := not !sharing;
    set "transit-share-status" "";
    render ());
  click "transit-copy" (Share_link.copy ~input_id:"transit-url" ~panel_id:"transit-share-box" ~status_id:"transit-share-status");
  on Dom_html.window Dom_html.Event.resize (fun _ -> render_trial (); render ());
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () ->
    if !playing then (
      frame := min Transit.intervals (!frame + 3);
      if !frame = Transit.intervals then playing := false;
      render ()))) (Js.number_of_float 33.));
  refresh_trial ();
  render ()
