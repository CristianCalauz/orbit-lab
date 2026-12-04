open Orbit
open Materials

let require condition message = if not condition then failwith message

let recipe parts =
  match make_recipe parts with
  | Ok recipe -> recipe
  | Error _ -> failwith "expected a valid recipe"

let close actual expected = abs_float (actual -. expected) < 1e-10

let test_calculation () =
  let iron = recipe [ Iron, 10_000 ] in
  let blend = recipe [ Iron, 5_000; Silicon, 5_000 ] in
  let expected_blend = 2. /. ((1. /. 7.874) +. (1. /. 2.330)) in
  require (close (density iron) 7.874) "pure iron should reproduce its reference density";
  require (close (density blend) expected_blend) "mass fractions should combine by volume";
  let mass = 0.000003003 in
  let radius = radius_au ~mass iron in
  require (kilometers radius > 5_650. && kilometers radius < 5_665.) "incorrect Earth-mass iron radius";
  require (close (bulk_density ~mass ~radius) (density iron)) "radius and bulk density should agree";
  require (bulk_density ~mass ~radius:0.0000426 > 5.5) "manual Earth density should be about 5.5 g/cm³"

let test_validation () =
  require (parse_percentage "33.33" = Some 3333) "two decimal places should be accepted";
  require (parse_percentage "" = Some 0) "blank ingredients should count as zero";
  List.iter
    (fun value -> require (parse_percentage value = None) ("invalid percentage accepted: " ^ value))
    [ "0.001"; "100.01"; "-5"; "nan"; "inf" ];
  require (make_recipe [ Iron, 5000 ] = Error (Total 5000)) "incomplete mix accepted";
  require (make_recipe [ Iron, 8000; Nickel, 4000 ] = Error (Total 12_000)) "overfilled mix accepted";
  require (make_recipe [ Iron, 4000; Iron, 6000 ] = Error Repeated_element) "duplicate ingredient accepted";
  let thirds = recipe [ Iron, 3333; Nickel, 3333; Silicon, 3334 ] in
  require (List.length (ingredients thirds) = 3) "decimal composition should add to exactly 100%"

let test_session () =
  let open Session in
  let draft = make Scenario.Solar |> fun model -> update model (Set_sizing Recipe) in
  let invalid = update draft (Change (Percentage Iron, "60")) |> fun model -> update model Add in
  require (Option.is_some invalid.error && Array.length invalid.initial.bodies = 2)
    "an invalid composition added a body";
  let created = update draft Add in
  let planet = created.initial.bodies.(2) in
  let mix = List.assoc planet.id created.system.recipes in
  require (close (bulk_density ~mass:planet.mass ~radius:planet.radius) (density mix))
    "the created planet must use the recipe radius";
  let replay = update created Start |> fun model -> update model (Seek 300) in
  require (List.assoc planet.id replay.system.recipes = mix)
    "a recipe must survive playback and seeking";
  let manual =
    update created (Remove planet.id)
    |> fun model -> update model (Set_sizing Manual)
    |> fun model -> update model Add
  in
  let replacement = manual.initial.bodies.(2) in
  require (replacement.id = planet.id && not (List.mem_assoc replacement.id manual.system.recipes))
    "reusing a removed body's ID must not attach its old recipe";
  require (close replacement.radius 0.0005) "manual radius should survive a mode change"

let test_preset () =
  let system = Scenario.initial Scenario.Composition_demo in
  let iron = system.bodies.(1) and silicon = system.bodies.(2) in
  require (iron.mass = silicon.mass && iron.radius < silicon.radius)
    "the iron-rich equal-mass planet should have the smaller radius";
  require (density (List.assoc iron.id system.recipes) > density (List.assoc silicon.id system.recipes))
    "the preset should retain both recipes"

let test_reuse () =
  let open Session in
  let source = make Scenario.Composition_demo in
  let mix = recipe [ Quartz, 8333; Carbon, 1667 ] in
  let source = { source with selected = 1; system = { source.system with recipes = [ 1, mix ] } } in
  let apply action model = update model action in
  let draft = source |> apply Toggle_form |> apply (Change (Name, "Variant"))
    |> apply (Change (Mass, "0.000004")) |> apply (Change (Distance, "2.2")) in
  let copied = update draft Use_recipe in
  let copied_mix = Result.get_ok (draft_recipe copied.draft) in
  require (copied.form_open && copied.draft.sizing = Recipe && copied.system == source.system)
    "using a recipe should open a draft without placing a body";
  require (List.sort compare (ingredients copied_mix) = List.sort compare (ingredients mix))
    "the draft should preserve exact recipe parts and clear unused ingredients";
  require (copied.draft.name = "Variant" && copied.draft.mass = "0.000004" && copied.draft.distance = "2.2")
    "using a recipe should preserve other draft inputs";
  let replay = update source Start in
  require (update replay Use_recipe == replay) "replay should block recipe reuse";
  let tracer_draft = update draft (Set_kind Scenario.Tracer) in
  require (update tracer_draft Use_recipe == tracer_draft) "an open tracer draft should keep its type";
  let ready = update (update tracer_draft Toggle_form) Use_recipe in
  require (ready.form_open && ready.draft.kind = Scenario.Planet) "a closed tracer draft should allow planet recipe reuse";
  let manual = update source (Select 0) in
  require (update manual Use_recipe == manual) "a manual body should have no recipe to reuse";
  let capped = make Scenario.Large_belt in
  let capped = { capped with system = { capped.system with recipes = [ capped.selected, mix ] } } in
  require (update capped Use_recipe == capped) "a full massive system should block recipe reuse"

let test_edit_overlap () =
  let open Session in
  let preset = Scenario.Impact_demo in
  let initial = Scenario.initial preset in
  let first = initial.bodies.(0) and second = initial.bodies.(1) in
  let expanded = radius_au ~mass:first.mass (recipe [ Carbon, 10_000 ]) in
  let gap = second.radius +. (first.radius +. expanded) /. 2. in
  let close_neighbor = { second with position = { first.position with x = first.position.x +. gap } } in
  let source = make_system preset { initial with bodies = [| first; close_neighbor |] } in
  let apply action model = update model action in
  let edited = source |> apply (Select first.id) |> apply Open_recipe_editor
    |> apply (Change_recipe (Percentage Iron, "0")) |> apply (Change_recipe (Percentage Nickel, "0"))
    |> apply (Change_recipe (Percentage Carbon, "100")) |> apply Save_recipe in
  require (edited.system == source.system && edited.initial == source.initial
    && (Option.get edited.recipe_edit).recipe_error = Some "The new radius would overlap Silica at the starting frame.")
    "an overlapping radius should keep the old body and show an editor error";
  let repaired = edited |> apply (Change_recipe (Percentage Carbon, "0"))
    |> apply (Change_recipe (Percentage Nickel, "100")) |> apply Save_recipe in
  require (repaired.recipe_edit = None && repaired.initial.bodies.(0).radius < first.radius
    && repaired.initial.bodies.(1) == close_neighbor)
    "a smaller replacement should save without changing the neighbor";
  let layered = repaired |> apply Open_recipe_editor |> apply (Set_recipe_sizing Layered) in
  let draft = (Option.get layered.recipe_edit).recipe_draft in
  require (draft.core = Nickel && draft.mantle = Nickel && draft.core_share = "50")
    "a pure material should fill both layers with an initial equal split";
  let manual = source |> apply (Select first.id) |> apply Open_recipe_editor |> apply (Set_recipe_sizing Manual) in
  let too_large = manual |> apply (Change_recipe (Radius, "0.06")) |> apply Save_recipe in
  require (too_large.system == source.system
    && (Option.get too_large.recipe_edit).recipe_error = Some "Body radius must be between 1e-10 and 0.05 AU.")
    "manual sizing should reject an out-of-range radius";
  let overlapping = manual |> apply (Change_recipe (Radius, Printf.sprintf "%.17g" expanded)) |> apply Save_recipe in
  require (overlapping.system == source.system
    && (Option.get overlapping.recipe_edit).recipe_error = Some "The new radius would overlap Silica at the starting frame.")
    "manual sizing should reject an overlapping radius";
  let heavy = source |> apply (Select first.id) |> apply Open_recipe_editor
    |> apply (Change_recipe (Mass, Printf.sprintf "%.17g" (8. *. first.mass))) |> apply Save_recipe in
  require (heavy.system == source.system
    && (Option.get heavy.recipe_edit).recipe_error = Some "The new radius would overlap Silica at the starting frame.")
    "a mass-driven recipe expansion should use the same overlap check"

let test_convert_mix () =
  let open Session in
  let apply action model = update model action in
  let draft model = (Option.get model.recipe_edit).recipe_draft in
  let source = update (make Scenario.Composition_demo) (Select 2) in
  let layered = source |> apply Open_recipe_editor |> apply (Set_recipe_sizing Layered) in
  let layers = draft layered in
  require (layers.core = Iron && layers.mantle = Silicon && layers.core_share = "10")
    "the denser ingredient should start in the core with its original mass share";
  let saved = update layered Save_recipe in
  require (saved.initial.bodies = source.initial.bodies) "an exact conversion should reproduce the starting radius";
  let modified = layered |> apply (Change_recipe (Core_share, "26.1")) |> apply (Set_recipe_sizing Recipe) in
  require (List.assoc Iron (draft modified).percentages = "10" && List.assoc Silicon (draft modified).percentages = "90")
    "switching back should recover the original mixed draft";
  require ((draft (update modified (Set_recipe_sizing Layered))).core_share = "26.1")
    "switching again should recover the edited layer draft";
  let many = make Scenario.Solar |> apply (Set_sizing Recipe) |> apply Add in
  let many_edit = many |> apply Open_recipe_editor |> apply (Change_recipe (Percentage Iron, "60"))
    |> apply (Set_recipe_sizing Layered) in
  require ((draft many_edit).core = Iron && (draft many_edit).mantle = Silicon
    && (draft many_edit).core_share = "")
    "a many-material mix should suggest two materials and require a core share";
  let rejected = update many_edit Save_recipe in
  require (rejected.system == many.system && Option.is_some (Option.get rejected.recipe_edit).recipe_error)
    "a many-material conversion should not save before the user chooses the share";
  require (List.assoc Iron (draft (update rejected (Set_recipe_sizing Recipe))).percentages = "60")
    "the invalid original input should stay available when returning to the mixed draft"

let test_assign_recipe () =
  let open Session in
  let apply action model = update model action in
  let source = make Scenario.Solar |> apply (Select 1) |> apply Toggle_form
    |> apply (Set_sizing Recipe) |> apply (Change (Percentage Quartz, "50")) in
  let before = source.initial.bodies.(1) in
  let edit = source |> apply Open_recipe_editor |> apply (Set_recipe_sizing Recipe) in
  let editing = Option.get edit.recipe_edit in
  require (editing.starting_radius = before.radius && List.for_all (fun (_, value) -> value = "") editing.recipe_draft.percentages
    && Option.is_none (List.assoc_opt before.id source.system.recipes))
    "a manual body should start without an inferred mixture or inputs inherited from Add body";
  let blank = update edit Save_recipe in
  require (blank.system == source.system && Option.is_some (Option.get blank.recipe_edit).recipe_error)
    "a blank recipe should leave the manual sizing intact";
  let layered = update edit (Set_recipe_sizing Layered) in
  require ((Option.get layered.recipe_edit).recipe_draft.core_share = "")
    "the first layered recipe should require a chosen mass split";
  let saved = layered |> apply (Change_recipe (Core_share, "22.75")) |> apply Save_recipe in
  let after = saved.initial.bodies.(1) in
  let assigned = List.assoc before.id saved.system.recipes in
  require ((Option.get (Materials.layers assigned)).core_share = 2275 && saved.recipe_edit = None
    && { after with radius = before.radius } = before && after.radius <> before.radius && saved.draft == source.draft)
    "the first recipe should update the radius on the same body and preserve the other draft";
  require (not (List.mem_assoc 1 saved.system.elemental_references)
    && List.assoc_opt 0 saved.system.elemental_references = Some Materials.Solar_photosphere)
    "an applied recipe should replace only the edited body's reference";
  let capped = make Scenario.Large_belt |> apply (Select 1) in
  let updated = capped |> apply Open_recipe_editor |> apply (Set_recipe_sizing Recipe)
    |> apply (Change_recipe (Percentage Iron, "100")) |> apply Save_recipe in
  require (List.mem_assoc 1 updated.system.recipes && Array.length updated.initial.bodies = Array.length capped.initial.bodies)
    "assigning composition should work at capacity because it edits an existing body";
  let tracer = Array.find_opt Physics.is_tracer capped.initial.bodies |> Option.get in
  let selected_tracer = update capped (Select tracer.id) in
  require (update selected_tracer Open_recipe_editor == selected_tracer)
    "massless tracers should not open the recipe editor"

let test_mass_edit () =
  let open Session in
  let source = make Scenario.Moon_demo in
  let before = source.initial.bodies.(0) in
  let maneuver : Physics.maneuver = { frame = 40; body_id = before.id; delta = { x = 0.01; y = 0. } } in
  let source = { source with maneuvers = [ maneuver ] } in
  let edit = update source Open_recipe_editor in
  let changed value = update edit (Change_recipe (Mass, value)) in
  let invalid = update (changed "0") Save_recipe in
  require (invalid.system == source.system
    && (Option.get invalid.recipe_edit).recipe_error = Some "Mass must be between 1e-15 and 5 M☉.")
    "an invalid mass should leave the system intact";
  let pending = changed (Printf.sprintf "%.17g" (2. *. before.mass)) in
  require ((update pending Close_recipe_editor).system == source.system) "cancel should discard a mass edit";
  let saved = update pending Save_recipe in
  let body = saved.initial.bodies.(0) in
  require (body.mass = 2. *. before.mass && { body with mass = before.mass } = before)
    "editing mass at a manual radius should retain the radius, identity, and initial state";
  require (saved.system.elemental_references = source.system.elemental_references)
    "editing measured mass should preserve the reference proportions";
  require (saved.timeline = Scenario.timeline source.preset saved.system
    && saved.timeline.max_step < source.timeline.max_step && saved.maneuvers = [ maneuver ])
    "mass edits should refresh the integration step and preserve planned frames";
  let old_step = Physics.step ~dt:0.0001 source.initial.bodies in
  let new_step = Physics.step ~dt:0.0001 saved.initial.bodies in
  require (Physics.distance old_step.(1).velocity new_step.(1).velocity > 1e-5)
    "the edited mass should change the Moon's simulated acceleration"

let test_reference_inventory () =
  let open Materials in
  let check_reference reference source expected remainder =
    let inventory = reference_inventory ~mass:1. reference in
    let elements = elemental_masses inventory in
    List.iter (fun (element, fraction) ->
      require (abs_float (List.assoc element elements -. fraction) < 1e-6)
        ("Elemental mass fraction should match " ^ source))
      expected;
    let total = List.fold_left (fun sum (_, fraction) -> sum +. fraction) inventory.other elements in
    require (abs_float (inventory.other -. remainder) < 1e-6 &&
      abs_float (total -. 1.) < 1e-12 && inventory.unknown = 0.)
      ("The reference composition should account for its full scope in " ^ source)
  in
  check_reference Earth_bulk "McDonough's bulk Earth table"
    [ Fe, 0.32; O, 0.297; Si, 0.161; Mg, 0.154; Ni, 0.0182; Ca, 0.0171; Al, 0.0159; S, 0.00635 ]
    0.01045;
  check_reference Solar_photosphere "Asplund et al.'s photospheric mass fractions"
    [ H, 0.7438; He, 0.2423 ] 0.0139;
  (* O'Neill's oxide proportions in Charlier et al., converted using standard
     atomic weights and divided by the 100.16% tabulated oxide total. *)
  check_reference Moon_silicate "O'Neill's lunar silicate model"
    [ O, 0.4342260919; Mg, 0.2113295732; Si, 0.2081437438; Fe, 0.0962323653
    ; Ca, 0.0235472879; Al, 0.0206082132 ] 0.0059127248;
  let earth = inventory ~reference:Earth_bulk ~mass:2. None in
  let remnant = combine earth (inventory ~mass:3. None) in
  let debris = portion 0.25 remnant in
  let elements = elemental_masses debris in
  require (abs_float (List.assoc Fe elements -. 0.16) < 1e-12
    && abs_float (debris.other -. 0.005225) < 1e-12 && debris.unknown = 0.75)
    "an impact should preserve known elements, other elements, and unknown mass in the correct proportions";
  require (abs_float (List.fold_left (fun sum (_, mass) -> sum +. mass)
    (debris.other +. debris.unknown) elements -. 1.25) < 1e-12)
    "reference and unknown inventories should account for all debris mass";
  List.iter (fun reference ->
    require ((inventory ~reference ~mass:2. None).unknown = 2.)
      "Regional references leave the whole-body inventory unknown")
    [ Solar_photosphere; Moon_silicate ]

let () =
  test_calculation ();
  test_validation ();
  test_session ();
  test_preset ();
  test_reuse ();
  test_edit_overlap ();
  test_convert_mix ();
  test_assign_recipe ();
  test_mass_edit ();
  test_reference_inventory ()
