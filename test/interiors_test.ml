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
    [ 0.; -2.; nan; infinity ]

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

let () =
  test_layers ();
  test_field ();
  test_session ();
  test_reuse_layers ();
  test_edit_layers ();
  test_convert_layers ();
  test_manual_sizing ();
  test_recipe_mass_edit ()
