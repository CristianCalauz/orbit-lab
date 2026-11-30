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

let () =
  test_calculation ();
  test_validation ();
  test_session ();
  test_preset ()
