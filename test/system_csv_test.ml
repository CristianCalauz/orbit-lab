open Orbit
open Physics

let require condition message = if not condition then failwith message

let row ?remnant_inventory kind body = { System_csv.kind; body; remnant_inventory }

let exported_fractions ~basis csv expected =
  let record = List.nth (String.split_on_char '\n' csv.System_csv.contents) 1 in
  let fields = String.split_on_char ',' (String.trim record) in
  let actual_basis, fractions = match List.filteri (fun i _ -> i >= 18) fields with
    | basis :: fractions -> basis, List.map float_of_string fractions
    | [] -> failwith "the CSV row has composition fields"
  in
  require (actual_basis = basis) "the row identifies its composition basis";
  require (List.for_all2 (fun actual expected -> abs_float (actual -. expected) < 1e-12) fractions expected)
    "each element and the unknown share use the full body mass as denominator";
  require (abs_float (List.fold_left ( +. ) 0. fractions -. 1.) < 1e-12)
    "the known and unknown fractions account for the full mass"

let () =
  let world id name =
    { id; name; mass = 0.5; radius = 0.03125
    ; position = { x = 0.125; y = -0.25 }; velocity = { x = 1.5; y = -1.75 }
    ; spin = 0.; phase = 0.
    }
  in
  let rows =
    [ row "planet" (world 2 "Glacé, \"🌑\"")
    ; row "planet" (world 3 " =1+1")
    ; row "planet" (world 4 "\tWorld")
    ; row "tracer" { (world 5 "Tracer") with mass = 0.; radius = 0. }
    ] in
  let preset = Scenario.Large_belt in
  let initial = Scenario.initial preset in
  let system = { initial with recipes = []; magnetism = [] } in
  let csv = System_csv.snapshot ~system ~preset ~frame:600 ~time:5. rows in
  let properties = Printf.sprintf ",%.17g,mass_radius,,none,,unspecified,unspecified,0,0,0,0,0,0,1\r\n"
    (Materials.bulk_density ~mass:0.5 ~radius:0.03125) in
  let expected =
    "scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year"
    ^ ",density_g_cm3,density_basis,spin_period_hours,spin_direction,surface_field_microtesla,surface_field_model"
    ^ ",composition_basis,known_iron_mass_fraction,known_nickel_mass_fraction,known_silicon_mass_fraction"
    ^ ",known_carbon_mass_fraction,known_magnesium_mass_fraction,known_oxygen_mass_fraction,unknown_mass_fraction\r\n"
    ^ "large-belt,600,5,2,\"Glacé, \"\"🌑\"\"\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,3,\"' =1+1\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,4,\"'\tWorld\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,5,\"Tracer\",tracer,0,0,0.125,-0.25,1.5,-1.75" ^ String.make 14 ',' ^ "\r\n" in
  require (csv.filename = "orbit-lab-large-belt-frame-600-bodies.csv") "the filename identifies the preset and frame";
  require (csv.contents = expected) "the snapshot preserves numeric fields, order, and quoted names";
  let preset = Scenario.Interior_demo in
  let system = Scenario.initial preset in
  let planet = system.bodies.(1) in
  let recipe = List.assoc planet.id system.recipes in
  let csv = System_csv.snapshot ~system ~preset ~frame:0 ~time:0. [ row "planet" planet ] in
  let expected = Printf.sprintf ",%.17g,composition,%.17g,counterclockwise,25,illustrative_dipole,recipe,"
    (Materials.density recipe) (spin_hours planet.spin) in
  let record = List.nth (String.split_on_char '\n' csv.contents) 1 in
  let fields = String.split_on_char ',' record in
  require (String.starts_with ~prefix:expected ("," ^ String.concat "," (List.filteri (fun i _ -> i >= 12) fields)))
    "the layered preset exports its modeled density, rotation, and dipole";
  let forsterite_mass = 140.691 in
  exported_fractions ~basis:"recipe" csv
    [ 0.325; 0.; 0.675 *. 28.085 /. forsterite_mass; 0.
    ; 0.675 *. 48.61 /. forsterite_mass; 0.675 *. 63.996 /. forsterite_mass; 0. ];
  let quartz_blend = Result.get_ok (Materials.make_recipe [ Quartz, 7500; Silicon, 2500 ]) in
  let remnant_inventory =
    Materials.combine (Materials.inventory ~mass:0.125 (Some quartz_blend)) (Materials.inventory ~mass:0.375 None)
  in
  let csv = System_csv.snapshot ~system ~preset ~frame:128 ~time:1. [ row ~remnant_inventory "remnant" (world 8 "Remnant") ] in
  exported_fractions ~basis:"merger_inventory" csv
    [ 0.; 0.; 0.0625 +. 0.1875 *. 28.085 /. 60.083; 0.; 0.; 0.1875 *. 31.998 /. 60.083; 0.75 ]
