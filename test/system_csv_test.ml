open Orbit
open Physics

let require condition message = if not condition then failwith message

let () =
  let world id name =
    { id; name; mass = 0.5; radius = 0.03125
    ; position = { x = 0.125; y = -0.25 }; velocity = { x = 1.5; y = -1.75 }
    ; spin = 0.; phase = 0.
    }
  in
  let rows =
    [ "planet", world 2 "Glacé, \"🌑\""
    ; "planet", world 3 " =1+1"
    ; "planet", world 4 "\tWorld"
    ; "tracer", { (world 5 "Tracer") with mass = 0.; radius = 0. }
    ] in
  let preset = Scenario.Large_belt in
  let initial = Scenario.initial preset in
  let system = { initial with recipes = []; magnetism = [] } in
  let csv = System_csv.snapshot ~system ~preset ~frame:600 ~time:5. rows in
  let properties = Printf.sprintf ",%.17g,mass_radius,,none,,unspecified\r\n"
    (Materials.bulk_density ~mass:0.5 ~radius:0.03125) in
  let expected =
    "scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year"
    ^ ",density_g_cm3,density_basis,spin_period_hours,spin_direction,surface_field_microtesla,surface_field_model\r\n"
    ^ "large-belt,600,5,2,\"Glacé, \"\"🌑\"\"\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,3,\"' =1+1\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,4,\"'\tWorld\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,5,\"Tracer\",tracer,0,0,0.125,-0.25,1.5,-1.75,,,,,,\r\n" in
  require (csv.filename = "orbit-lab-large-belt-frame-600-bodies.csv") "the filename identifies the preset and frame";
  require (csv.contents = expected) "the snapshot preserves numeric fields, order, and quoted names";
  let preset = Scenario.Interior_demo in
  let system = Scenario.initial preset in
  let planet = system.bodies.(1) in
  let recipe = List.assoc planet.id system.recipes in
  let csv = System_csv.snapshot ~system ~preset ~frame:0 ~time:0. [ "planet", planet ] in
  let expected = Printf.sprintf ",%.17g,composition,%.17g,counterclockwise,25,illustrative_dipole\r\n"
    (Materials.density recipe) (spin_hours planet.spin) in
  require (String.ends_with ~suffix:expected csv.contents) "the layered preset exports its modeled density, rotation, and dipole"
