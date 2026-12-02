open Orbit

let require condition message = if not condition then failwith message
let close a b = abs_float (a -. b) < 1e-10

let valid = function Ok value -> value | Error _ -> failwith "expected valid interior"

let test_layers () =
  let open Materials in
  let recipe = valid (make_layers ~core:Iron ~mantle:Forsterite ~core_share:3250) in
  let core_volume = 0.325 /. 7.874 and mantle_volume = 0.675 /. 3.275 in
  require (close (density recipe) (1. /. (core_volume +. mantle_volume))) "incorrect layered density";
  let layers = Option.get (layers recipe) in
  require (close (core_radius_fraction layers ** 3.) (core_volume /. (core_volume +. mantle_volume)))
    "cutaway must use volume fractions";
  let quartz = valid (make_layers ~core:Quartz ~mantle:Quartz ~core_share:5000) in
  require (ingredients quartz = [ Quartz, 10_000 ]) "identical materials must share an inventory entry";
  require (close (density quartz) 2.65) "layered quartz should reproduce its reference density";
  let mixed = combine (inventory ~mass:4. (Some recipe)) (inventory ~mass:1. (Some quartz)) in
  require (close (List.assoc Iron mixed.known) 1.3) "iron mass changed";
  require (close (List.assoc Forsterite mixed.known) 2.7) "forsterite mass changed";
  require (close (List.assoc Quartz mixed.known) 1.) "quartz mass changed";
  List.iter
    (fun core_share ->
      require (Result.is_error (make_layers ~core:Iron ~mantle:Quartz ~core_share)) "invalid core share accepted")
    [ -1; 0; 10_000; 10_001 ]

let test_field () =
  let open Magnetism in
  let field = Option.get (dipole 25.) in
  require (equatorial_at ~radius_ratio:1. field = Some 25.) "incorrect equatorial surface strength";
  require (equatorial_at ~radius_ratio:2. field = Some 3.125) "strength should fall by eight at two radii";
  require (equatorial_at ~radius_ratio:0.5 field = None) "exterior model applied to the interior";
  require (equatorial_at ~radius_ratio:2. unspecified = None) "unspecified field acquired a strength";
  List.iter (fun strength -> require (dipole strength = None) "invalid dipole strength accepted")
    [ 0.; -2.; nan; infinity ];
  let sample latitude_degrees = strength_at ~radius_ratio:2. ~latitude_degrees field in
  require (sample 0. = Some 3.125 && sample 90. = Some 6.25 && sample (-90.) = Some 6.25)
    "both magnetic poles should double the equatorial strength at the same radius";
  let midlatitude = 3.125 *. sqrt 2.5 in
  require (close (Option.get (sample 45.)) midlatitude && close (Option.get (sample (-45.))) midlatitude)
    "the ideal dipole magnitude should be symmetric at intermediate latitudes";
  List.iter (fun angle -> require (sample angle = None) "invalid latitude accepted") [ 91.; -91.; nan; infinity ];
  let extreme = Option.get (dipole max_float) in
  require (strength_at ~radius_ratio:1. ~latitude_degrees:90. extreme = None)
    "a dipole sample beyond the numeric range should not return infinity";
  let direction latitude_degrees = Option.get (sample_at ~radius_ratio:2. ~latitude_degrees field) in
  let equator = direction 0. and north = direction 90. and south = direction (-90.) in
  require (equator.direction = (0., 1.) && equator.inclination_degrees = 0.)
    "the equatorial field should point north along the local horizontal";
  let check_pole reading expected =
    let x, y = reading.direction in
    close x 0. && close y (-1.) && close reading.inclination_degrees expected
  in
  require (check_pole north 90. && check_pole south (-90.))
    "the polarity should point inward at the north pole and outward at the south pole";
  let middle = direction 45. in
  let x, y = middle.direction in
  require (x < 0. && y < 0. && close (x *. x +. y *. y) 1.
    && close middle.inclination_degrees (atan 2. *. 180. /. Float.pi))
    "a midlatitude sample should give a unit direction at the expected inclination";
  let expected_inclinations =
    [ -90., -90.; -45., -.middle.inclination_degrees; 0., 0.
    ; 45., middle.inclination_degrees; 90., 90. ]
  in
  List.iter (fun (latitude_degrees, expected) ->
    let angle = Option.get (inclination_at ~latitude_degrees) in
    let farther = Option.get (sample_at ~radius_ratio:4. ~latitude_degrees extreme) in
    require (close angle expected && angle = farther.inclination_degrees)
      "the inclination curve matches the sampled direction regardless of field strength or radius")
    expected_inclinations;
  List.iter (fun latitude_degrees ->
    require (inclination_at ~latitude_degrees = None) "invalid inclination latitude accepted")
    [ -91.; 91.; nan; infinity ];
  require (sample_at ~radius_ratio:2. ~latitude_degrees:0. unspecified = None)
    "an unspecified field should not have a direction"

let test_session () =
  let open Session in
  let change field value model = update model (Change (field, value)) in
  let layer =
    update (make Scenario.Solar) (Set_sizing Layered)
    |> change Conducting_liquid "true" |> change Convection "true" |> change Spin_hours "24"
  in
  let invalid_layer = update (change Core_share "100" layer) Add in
  require (Option.is_some invalid_layer.error && Array.length invalid_layer.initial.bodies = 2)
    "invalid layered body was placed";
  let model = update layer Add in
  let body = model.initial.bodies.(2) in
  let recipe = List.assoc body.id model.system.recipes in
  let settings = List.assoc body.id model.system.magnetism in
  require (close body.radius (Materials.radius_au ~mass:body.mass recipe)) "placement used the wrong radius";
  require (Magnetism.missing_conditions ~rotating:(body.spin <> 0.) settings.core = []) "dynamo inputs were lost";
  require (Magnetism.surface_strength settings.field = None) "iron core and rotation implied a field";
  let dipole = change Field_mode "dipole" layer in
  let invalid_field = update (change Field_strength "0" dipole) Add in
  require (Option.is_some invalid_field.error && Array.length invalid_field.initial.bodies = 2)
    "invalid dipole body was placed";
  let model = update (change Field_strength "40" dipole) Add in
  let replay = update model Start in
  let settings = List.assoc body.id replay.system.magnetism in
  require (Magnetism.surface_strength settings.field = Some 40.) "field lost when entering replay";
  let recycled = update model (Remove body.id) in
  require (not (List.mem_assoc body.id recycled.system.magnetism)) "removed body left magnetic settings behind";
  let tracer = update dipole (Set_kind Scenario.Tracer) |> change Field_strength "0" in
  let model = update tracer Add in
  require (model.error = None && Array.length model.initial.bodies = 3 && model.system.magnetism = [])
    "tracers should bypass the interior and field model"

let test_reuse_layers () =
  let open Session in
  let source = update (make Scenario.Interior_demo) (Select 1) in
  let recipe = List.assoc 1 source.system.recipes in
  let copied = update source Use_recipe in
  require (copied.draft.sizing = Layered && valid (draft_layers copied.draft) = recipe)
    "the draft should reuse both layers and the core mass share";
  require (copied.draft.spin_hours = "0" && not copied.draft.dipole
    && copied.draft.core_assumptions = source.draft.core_assumptions)
    "the copied layers should use the draft's spin and magnetic settings";
  let placed = update copied Add in
  require (placed.selected <> 1 && List.assoc placed.selected placed.system.recipes = recipe)
    "placing the draft should save the copied recipe on the new body"

let test_edit_layers () =
  let open Session in
  let source = update (make Scenario.Interior_demo) (Select 1) in
  let before = source.initial.bodies.(1) in
  let maneuver : Physics.maneuver = { frame = 30; body_id = before.id; delta = { x = 0.1; y = 0. } } in
  let source = { source with maneuvers = [ maneuver ]; undo_velocity = Some (before.id, before.velocity) } in
  let source = update (update source Toggle_form) (Change (Name, "Pending planet")) in
  let edit = update source Open_recipe_editor in
  let invalid = update (update edit (Change_recipe (Core_share, "0"))) Save_recipe in
  require (invalid.system == source.system && Option.is_some (Option.get invalid.recipe_edit).recipe_error)
    "invalid layer edits should keep the starting system";
  let changed = update edit (Change_recipe (Core_share, "44.25")) in
  let canceled = update changed Close_recipe_editor in
  require (canceled.system == source.system && canceled.recipe_edit = None) "cancel should discard the edit";
  let saved = update changed Save_recipe in
  let after = saved.initial.bodies.(1) in
  let recipe = List.assoc after.id saved.system.recipes in
  require (saved.recipe_edit = None && saved.form_open && saved.draft == source.draft)
    "saving should close the editor and preserve the independent Add body draft";
  require ((Option.get (Materials.layers recipe)).core_share = 4425
    && close after.radius (Materials.radius_au ~mass:before.mass recipe)
    && after.radius <> before.radius && { after with radius = before.radius } = before)
    "saving a recipe should update radius on the same body and starting trajectory";
  require (saved.system.magnetism = source.system.magnetism && saved.timeline = source.timeline
    && saved.maneuvers = source.maneuvers && saved.undo_velocity = source.undo_velocity)
    "saving composition should retain magnetic settings, timeline and planned velocity changes";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup saved))) in
  require (restored.system.bodies = saved.system.bodies && restored.system.recipes = saved.system.recipes
    && restored.system.magnetism = saved.system.magnetism && restored.maneuvers = saved.maneuvers)
    "shared setup files should round-trip the edited recipe and radius";
  let replay = update saved Start in
  require (update replay Open_recipe_editor == replay) "recipes are edited through setup"

let test_convert_layers () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Interior_demo |> apply (Select 1) in
  let flat = source |> apply Open_recipe_editor |> apply (Set_recipe_sizing Recipe) |> apply Save_recipe in
  let original_recipe = List.assoc 1 source.system.recipes in
  let flat_recipe = List.assoc 1 flat.system.recipes in
  let settings = List.assoc 1 flat.system.magnetism in
  require (Materials.layers flat_recipe = None && Materials.ingredients flat_recipe = Materials.ingredients original_recipe)
    "flattening should copy the exact material percentages";
  require (flat.initial.bodies = source.initial.bodies) "flattening should retain mass, radius and trajectory";
  require (settings.core = None && Magnetism.surface_strength settings.field = Some 25.)
    "flattening should clear the layer-specific assumptions while retaining the dipole";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup flat))) in
  require (restored.system.recipes = flat.system.recipes && restored.system.magnetism = flat.system.magnetism)
    "converted recipe and magnetism should round-trip through a setup file";
  let layered = flat |> apply Open_recipe_editor |> apply (Set_recipe_sizing Layered) |> apply Save_recipe in
  require (List.assoc 1 layered.system.recipes = original_recipe && List.assoc 1 layered.system.magnetism = settings)
    "restoring exact layers should preserve the saved field and leave dynamo assumptions unset"

let test_manual_sizing () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Interior_demo |> apply (Select 1) in
  let before = source.initial.bodies.(1) in
  let draft model = (Option.get model.recipe_edit).recipe_draft in
  let manual = source |> apply Open_recipe_editor |> apply (Set_recipe_sizing Manual) in
  require (float_of_string (draft manual).radius = before.radius)
    "the manual draft should start with the exact body radius";
  let same_radius = update manual Save_recipe in
  require (same_radius.initial.bodies = source.initial.bodies && not (List.mem_assoc 1 same_radius.system.recipes))
    "the user can keep the same radius while removing the recipe";
  let edited = manual |> apply (Change_recipe (Radius, "0.000049")) |> apply (Set_recipe_sizing Layered)
    |> apply (Change_recipe (Core_share, "44.25")) |> apply (Set_recipe_sizing Manual)
    |> apply (Set_recipe_sizing Recipe) in
  require (List.assoc Materials.Iron (draft edited).percentages = "44.25")
    "the new mixed draft should seed from the edited layers through manual mode";
  let manual = update edited (Set_recipe_sizing Manual) in
  require ((draft manual).radius = "0.000049") "the manual radius should survive mode changes";
  let canceled = update manual Close_recipe_editor in
  require (canceled.system == source.system) "cancel should discard the manual draft";
  let saved = update manual Save_recipe in
  let body = saved.initial.bodies.(1) in
  let settings = List.assoc 1 saved.system.magnetism in
  require (body.radius = 0.000049 && { body with radius = before.radius } = before
    && not (List.mem_assoc 1 saved.system.recipes))
    "saving manual sizing should update the same body and clear its recipe";
  require (settings.core = None && Magnetism.surface_strength settings.field = Some 25.)
    "manual sizing should keep the illustrative field and clear the core assumptions";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup saved))) in
  require (restored.system.bodies.(1) = body && not (List.mem_assoc 1 restored.system.recipes)
    && List.assoc 1 restored.system.magnetism = settings)
    "manual sizing should survive a setup file round trip"

let test_recipe_mass_edit () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Interior_demo |> apply (Select 1) in
  let before = source.initial.bodies.(1) in
  let saved = source |> apply Open_recipe_editor
    |> apply (Change_recipe (Mass, Printf.sprintf "%.17g" (8. *. before.mass))) |> apply Save_recipe in
  let after = saved.initial.bodies.(1) in
  require (after.mass = 8. *. before.mass && close after.radius (2. *. before.radius)
    && { after with mass = before.mass; radius = before.radius } = before)
    "eight times the mass at the same recipe density should double the radius";
  require (saved.system.recipes = source.system.recipes && saved.system.magnetism = source.system.magnetism)
    "mass edits should retain the active recipe and field";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup saved))) in
  require (restored.system.bodies.(1) = after && restored.system.recipes = saved.system.recipes)
    "mass and the derived radius should round-trip through a setup file"

let test_spin_edit () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Interior_demo |> apply (Select 1) in
  let before = source.initial.bodies.(1) in
  let edit = update source Open_recipe_editor in
  let draft = (Option.get edit.recipe_edit).recipe_draft in
  require (float_of_string draft.spin_hours = Physics.spin_hours before.spin && not draft.clockwise)
    "the editor should prefill the saved period and direction";
  let invalid = edit |> apply (Change_recipe (Spin_hours, "0.001")) |> apply Save_recipe in
  require (invalid.system == source.system
    && (Option.get invalid.recipe_edit).recipe_error = Some Scenario.spin_hours_error)
    "an out-of-range spin edit should leave the source intact";
  let draft = edit |> apply (Change_recipe (Spin_hours, "12")) |> apply (Change_recipe (Spin_direction, "clockwise")) in
  require ((update draft Close_recipe_editor).system == source.system) "cancel should discard spin edits";
  let saved = update draft Save_recipe in
  let after = saved.initial.bodies.(1) in
  require (after.spin = Physics.spin_from_hours (-12.) && { after with spin = before.spin } = before)
    "spin should update on the same body and retain its starting orientation and orbit";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup saved))) in
  require (restored.system.bodies.(1) = after && restored.system.magnetism = source.system.magnetism)
    "the edited spin and field should round-trip through a setup file";
  let stopped = saved |> apply Open_recipe_editor |> apply (Change_recipe (Spin_hours, "0")) |> apply Save_recipe in
  require (stopped.initial.bodies.(1).spin = 0.) "a zero period should stop the spin";
  List.iter (fun spin ->
    let bodies = Array.copy source.initial.bodies in
    bodies.(1) <- { before with spin };
    let imported = make_system source.preset { source.system with bodies } |> apply (Select 1) in
    let opened = update imported Open_recipe_editor in
    let no_change = update opened Save_recipe in
    require (no_change.initial.bodies.(1).spin = spin)
      "saving an imported slow spin should preserve its original rate";
    let reversed = opened |> apply (Change_recipe (Spin_direction, "clockwise")) |> apply Save_recipe in
    require (reversed.initial.bodies.(1).spin = -.spin)
      "reversing a saved period should preserve the exact speed")
    [ Physics.spin_from_hours 2e8; 1e-320 ]

let test_merger_spin_edit () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Impact_demo |> apply (Select 0) in
  let changed = source |> apply Open_recipe_editor |> apply (Change_recipe (Spin_hours, "6"))
    |> apply (Change_recipe (Spin_direction, "clockwise")) |> apply Save_recipe in
  let remnant model =
    let timeline = model.timeline in
    let frames = Physics.trajectory ~last_frame:130 ~duration:timeline.duration
      ~intervals:timeline.intervals ~max_step:timeline.max_step model.initial.bodies in
    let bodies = frames.(130).bodies in
    require (Array.length bodies = 1) "the glancing impact should result in one remnant";
    bodies.(0)
  in
  let before = remnant source and after = remnant changed in
  require (before.mass = after.mass && before.position = after.position && before.spin <> after.spin)
    "a precursor spin edit should change the remnant spin at the same merger"

let test_orientation_edit () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Interior_demo |> apply (Select 1) in
  let original = source.initial.bodies.(1) in
  let edit = update source Open_recipe_editor in
  let invalid = edit |> apply (Change_orientation "1e999") |> apply Save_recipe in
  require (invalid.system == source.system && Option.is_some (Option.get invalid.recipe_edit).recipe_error)
    "a nonfinite orientation should preserve the source";
  let pending = update edit (Change_orientation "-90") in
  require ((update pending Close_recipe_editor).system == source.system) "cancel should discard the new orientation";
  let changed = update pending Save_recipe in
  let body = changed.initial.bodies.(1) in
  require (close (Physics.orientation_degrees body.phase) 270. && { body with phase = original.phase } = original)
    "negative orientations should wrap and update only the starting angle";
  let quarter_turn = (Physics.spin_hours body.spin /. 4.) /. 8766. in
  let advanced = Physics.orientation_degrees (Physics.orientation_at ~time:quarter_turn body) in
  require (close advanced 0. || close advanced 360.)
    "the starting orientation should advance with spin";
  let stopped = changed |> apply Open_recipe_editor |> apply (Change_orientation "810")
    |> apply (Change_recipe (Spin_hours, "0")) |> apply Save_recipe in
  let body = stopped.initial.bodies.(1) in
  require (body.spin = 0. && close (Physics.orientation_degrees (Physics.orientation_at ~time:5. body)) 90.)
    "a stationary body should keep its wrapped orientation";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup stopped))) in
  require (restored.system.bodies.(1) = body) "the starting orientation should round-trip through a setup file";
  let legacy = { original with phase = -0.7 } in
  let legacy_system = { source.system with bodies = [| source.initial.bodies.(0); legacy |] } in
  let legacy_model = make_system source.preset legacy_system |> apply (Select 1)
    |> apply Open_recipe_editor |> apply Save_recipe in
  require (legacy_model.initial.bodies.(1).phase = legacy.phase) "an untouched imported orientation should retain its exact phase"

let test_magnetic_edit () =
  let open Session in
  let apply action model = update model action in
  let change field value = apply (Change_recipe (field, value)) in
  let source = make Scenario.Interior_demo |> apply (Select 1) in
  let edit = update source Open_recipe_editor in
  let draft = (Option.get edit.recipe_edit).recipe_draft in
  require (draft.dipole && float_of_string draft.field_strength = 25.
    && draft.core_assumptions.conducting_liquid && draft.core_assumptions.convection)
    "the editor should prefill saved dipole and dynamo assumptions";
  let invalid = edit |> change Field_strength "0" |> apply Save_recipe in
  require (invalid.system == source.system && Option.is_some (Option.get invalid.recipe_edit).recipe_error)
    "an invalid field edit should leave the source system intact";
  let pending = edit |> change Field_strength "64" |> change Conducting_liquid "false" in
  require ((update pending Close_recipe_editor).system == source.system) "cancel should discard the magnetic edit";
  let saved = update pending Save_recipe in
  let settings = List.assoc 1 saved.system.magnetism in
  require (saved.initial = source.initial && saved.system.recipes = source.system.recipes
    && Magnetism.surface_strength settings.field = Some 64.
    && Magnetism.equatorial_at ~radius_ratio:2. settings.field = Some 8.
    && Magnetism.missing_conditions ~rotating:true settings.core = [ "conducting liquid" ])
    "a magnetic edit should update the field and assumptions on the same starting body";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup saved))) in
  require (restored.system.magnetism = saved.system.magnetism) "magnetic edits should round-trip through the setup file";
  let cleared = saved |> apply Open_recipe_editor |> change Field_mode "unspecified" |> apply Save_recipe in
  let cleared_settings = List.assoc 1 cleared.system.magnetism in
  require (cleared_settings.field = Magnetism.unspecified && cleared_settings.core = settings.core)
    "clearing the dipole should retain saved layered core assumptions";
  let manual = make Scenario.Solar |> apply (Select 1) in
  let assigned = manual |> apply Open_recipe_editor |> change Field_mode "dipole"
    |> change Field_strength "32" |> apply Save_recipe in
  let field = List.assoc 1 assigned.system.magnetism in
  require (Magnetism.surface_strength field.field = Some 32. && field.core = None)
    "a manually sized body should accept an illustrative field";
  let cleared = assigned |> apply Open_recipe_editor |> change Field_mode "unspecified" |> apply Save_recipe in
  require (cleared.system.magnetism = manual.system.magnetism)
    "clearing the field from a manually sized body should remove the empty magnetic record"

let test_dynamo_estimate () =
  let open Magnetism in
  let layers : Materials.layers = { core = Iron; mantle = Forsterite; core_share = 3250 } in
  let estimate effective_flux ohmic_fraction equatorial_fraction =
    estimate_dynamo layers ~effective_flux ~ohmic_fraction ~equatorial_fraction in
  let reference = Option.get (estimate 2. 1. 0.1) in
  require (close reference.core_rms_microteslas 7071.30285942725
    && close reference.surface_equator_microteslas 117.982983795353)
    "the reference density, flux, and core geometry should give the expected field in microteslas";
  let scaled = Option.get (estimate 16. 0.25 0.2) in
  require (close reference.core_rms_microteslas scaled.core_rms_microteslas
    && close (2. *. reference.surface_equator_microteslas) scaled.surface_equator_microteslas)
    "flux scales by the cube root, Ohmic dissipation by the square root, and dipole projection linearly";
  List.iter (fun (flux, ohmic, dipole) -> require (estimate flux ohmic dipole = None) "invalid dynamo input accepted")
    [ 0., 1., 0.1; infinity, 1., 0.1; 2., 1.01, 0.1; 2., nan, 0.1; 2., 1., 0.; 2., 1., 1.01 ]

let test_apply_dynamo () =
  let open Session in
  let apply action model = update model action in
  let take_field id model = Magnetism.surface_strength (Body_properties.magnetism model.system id).field in
  let draft = make Scenario.Solar |> apply (Set_sizing Layered)
    |> apply (Change (Dynamo_flux, "2")) |> apply (Change (Spin_hours, "24"))
    |> apply (Change (Conducting_liquid, "true")) in
  require (update draft Apply_dynamo == draft) "a missing convection assumption should block the estimate";
  let draft = draft |> apply (Change (Convection, "true")) in
  let invalid = draft |> apply (Change (Core_share, "100")) in
  require (update invalid Apply_dynamo == invalid) "an invalid recipe should block the estimate";
  let planet = draft |> apply Apply_dynamo |> apply Add in
  let id = planet.selected in
  let strength = Option.get (take_field id planet) in
  require (close strength 117.982983795353) "a new body should use the copied dipole";
  let edit = planet |> apply Open_recipe_editor |> apply (Change_recipe (Dynamo_flux, "16")) in
  let invalid = edit |> apply (Change_recipe (Spin_hours, "0")) in
  require (update invalid Apply_edit_dynamo == invalid) "a non-rotating core should block the estimate";
  let pending = update edit Apply_edit_dynamo in
  require (take_field id pending = Some strength && (update pending Close_recipe_editor).system == planet.system)
    "the estimate should change only the draft until saved";
  let saved = update pending Save_recipe in
  require (close (Option.get (take_field id saved)) (2. *. strength) && saved.initial = planet.initial)
    "the copied dipole should save without changing the starting bodies";
  let restored = valid (Shared_setup.decode (Shared_setup.encode ~compact:false (shared_setup saved))) in
  require (restored.system.magnetism = saved.system.magnetism) "the estimated dipole should round-trip"

let () =
  test_layers ();
  test_field ();
  test_session ();
  test_reuse_layers ();
  test_edit_layers ();
  test_convert_layers ();
  test_manual_sizing ();
  test_recipe_mass_edit ();
  test_spin_edit ();
  test_merger_spin_edit ();
  test_orientation_edit ();
  test_magnetic_edit ();
  test_dynamo_estimate ();
  test_apply_dynamo ()
