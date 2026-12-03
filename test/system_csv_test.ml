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
  let properties = Printf.sprintf ",%.17g,mass_radius,,none,,unspecified,unspecified,0,0,0,0,0,0,1,0,0,0,0\r\n"
    (Materials.bulk_density ~mass:0.5 ~radius:0.03125) in
  let expected =
    "scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year"
    ^ ",density_g_cm3,density_basis,spin_period_hours,spin_direction,surface_field_microtesla,surface_field_model"
    ^ ",composition_basis,known_iron_mass_fraction,known_nickel_mass_fraction,known_silicon_mass_fraction"
    ^ ",known_carbon_mass_fraction,known_magnesium_mass_fraction,known_oxygen_mass_fraction,unknown_mass_fraction"
    ^ ",known_sulfur_mass_fraction,known_calcium_mass_fraction,known_aluminum_mass_fraction,other_elements_mass_fraction\r\n"
    ^ "large-belt,600,5,2,\"Glacé, \"\"🌑\"\"\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,3,\"' =1+1\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,4,\"'\tWorld\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75" ^ properties
    ^ "large-belt,600,5,5,\"Tracer\",tracer,0,0,0.125,-0.25,1.5,-1.75" ^ String.make 18 ',' ^ "\r\n" in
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
    ; 0.675 *. 48.61 /. forsterite_mass; 0.675 *. 63.996 /. forsterite_mass; 0.; 0.; 0.; 0.; 0. ];
  let quartz_blend = Result.get_ok (Materials.make_recipe [ Quartz, 7500; Silicon, 2500 ]) in
  let remnant_inventory =
    Materials.combine (Materials.inventory ~mass:0.125 (Some quartz_blend)) (Materials.inventory ~mass:0.375 None)
  in
  let csv = System_csv.snapshot ~system ~preset ~frame:128 ~time:1. [ row ~remnant_inventory "remnant" (world 8 "Remnant") ] in
  exported_fractions ~basis:"merger_inventory" csv
    [ 0.; 0.; 0.0625 +. 0.1875 *. 28.085 /. 60.083; 0.; 0.; 0.1875 *. 31.998 /. 60.083
    ; 0.75; 0.; 0.; 0.; 0. ];
  let preset = Scenario.Solar in
  let system = Scenario.initial preset in
  let export body = System_csv.snapshot ~system ~preset ~frame:0 ~time:0. [ row "body" body ] in
  exported_fractions ~basis:"bulk_reference" (export system.bodies.(1))
    [ 0.32; 0.0182; 0.161; 0.; 0.154; 0.297; 0.; 0.00635; 0.0171; 0.0159; 0.01045 ];
  exported_fractions ~basis:"unspecified" (export system.bodies.(0))
    [ 0.; 0.; 0.; 0.; 0.; 0.; 1.; 0.; 0.; 0.; 0. ]

let () =
  let preset = Scenario.Interior_demo in
  let system = Scenario.initial preset in
  let body = system.bodies.(1) in
  let profile ~system ~latitude_degrees body =
    System_csv.field_profile ~system ~preset ~frame:80 ~time:0.125
      ~probe_radius_ratio:2.95 ~latitude_degrees body
  in
  let records ~count (csv : System_csv.t) =
    match String.split_on_char '\n' csv.contents with
    | header :: rows ->
      require (header =
        "scenario,frame,time_years,body_id,body_name,magnetic_latitude_degrees,distance_body_radii,distance_km,field_strength_microtesla,inclination_degrees,selected_probe\r")
        "the field profile identifies sample units and the active probe";
      let rows = List.filter (fun line -> line <> "") rows in
      require (List.length rows = count) "the profile includes all slider positions";
      require (List.for_all (fun line -> String.ends_with ~suffix:"\r" line) rows)
        "the profile uses CRLF records";
      List.map (fun line -> String.split_on_char ',' (String.trim line)) rows
    | [] -> failwith "the profile has a header"
  in
  let csv = Option.get (profile ~system ~latitude_degrees:(-45.) body) in
  require (csv.filename =
    Printf.sprintf "orbit-lab-interior-frame-80-body-%d-lat-45s-field-profile.csv" body.id)
    "the filename identifies body, frame, and magnetic latitude";
  List.iteri (fun i -> function
    | [ "interior"; "80"; "0.125"; id; "\"Strata\""; "-45"; ratio; km; strength; inclination; selected ] ->
      let distance = float_of_int (20 + i) /. 20. in
      let expected_strength = 25. *. sqrt 2.5 /. (distance ** 3.) in
      require (int_of_string id = body.id && float_of_string ratio = distance)
        "each record identifies the body and the corresponding slider distance";
      require (float_of_string km = Materials.kilometers (body.radius *. distance))
        "the profile writes the physical distance without display rounding";
      require (abs_float (float_of_string strength -. expected_strength) < 1e-12 &&
        abs_float (float_of_string inclination +. 63.43494882292201) < 1e-12)
        "strength and signed inclination match the dipole at the chosen latitude";
      require (selected = string_of_bool (i = 39)) "only the 2.95-radius sample is marked"
    | _ -> failwith "unexpected field profile record")
    (records ~count:61 csv);
  let unsafe_name = { body with name = " =1+1, \"Glacé\"" } in
  let csv = Option.get (profile ~system ~latitude_degrees:0. unsafe_name) in
  let first = List.nth (String.split_on_char '\n' csv.contents) 1 in
  require (String.starts_with ~prefix:
    (Printf.sprintf "interior,80,0.125,%d,\"' =1+1, \"\"Glacé\"\"\",0,1.00," body.id) first)
    "the profile quotes and protects body names like the bodies export";
  require (profile ~system ~latitude_degrees:0. system.bodies.(0) = None)
    "an unspecified field has no profile";
  let sweep ~system ~probe_radius_ratio ~latitude_degrees body =
    System_csv.field_latitude_profile ~system ~preset ~frame:80 ~time:0.125
      ~probe_radius_ratio ~latitude_degrees body
  in
  let sweep_csv = Option.get (sweep ~system ~probe_radius_ratio:2.95 ~latitude_degrees:(-44.) body) in
  require (sweep_csv.filename =
    Printf.sprintf "orbit-lab-interior-frame-80-body-%d-radius-2.95-latitude-sweep.csv" body.id)
    "the sweep filename identifies the fixed distance";
  List.iteri (fun step -> function
    | [ "interior"; "80"; "0.125"; id; "\"Strata\""; latitude; "2.95"; km; strength; inclination; selected ] ->
      let degrees = float_of_int (step - 90) in
      let theta = degrees *. Float.pi /. 180. in
      let expected_strength = 25. *. sqrt (1. +. 3. *. sin theta ** 2.) /. 2.95 ** 3. in
      let expected_inclination = atan2 (2. *. sin theta) (cos theta) *. 180. /. Float.pi in
      require (int_of_string id = body.id && float_of_string latitude = degrees
        && float_of_string km = Materials.kilometers (body.radius *. 2.95))
        "the sweep covers every latitude once at the same physical distance";
      require (abs_float (float_of_string strength -. expected_strength) < 1e-12
        && abs_float (float_of_string inclination -. expected_inclination) < 1e-12)
        "the sweep gives the modeled strength and inclination in both hemispheres";
      require (selected = string_of_bool (degrees = -44.)) "the exact probe latitude is marked"
    | _ -> failwith "unexpected latitude sweep record")
    (records ~count:181 sweep_csv);
  require (sweep ~system ~probe_radius_ratio:2.95 ~latitude_degrees:0. system.bodies.(0) = None)
    "an unspecified field has no latitude sweep";
  let field = Option.get (Magnetism.dipole 1e308) in
  let system = { system with magnetism = [ body.id, { Magnetism.none with field } ] } in
  let rows = records ~count:61 (Option.get (profile ~system ~latitude_degrees:90. body)) in
  require (List.filteri (fun i _ -> i >= 8) (List.hd rows) = [ ""; ""; "false" ])
    "an unavailable surface sample keeps its row with blank readings";
  (match List.filteri (fun i _ -> i >= 8) (List.nth rows 60) with
   | [ strength; inclination; "false" ] ->
     require (float_of_string strength = 3.125e306 && float_of_string inclination = 90.)
       "a valid distant sample stays in the file after a surface overflow"
   | _ -> failwith "missing outer sample after a surface overflow");
  let rows = records ~count:181 (Option.get (sweep ~system ~probe_radius_ratio:1. ~latitude_degrees:90. body)) in
  let reading step = List.filteri (fun i _ -> i >= 8) (List.nth rows step) in
  require (reading 0 = [ ""; ""; "false" ] && reading 180 = [ ""; ""; "true" ])
    "the sweep retains both unavailable poles and the probe marker";
  match reading 90 with
  | [ strength; "0"; "false" ] ->
    require (float_of_string strength = 1e308) "the equatorial sample survives polar overflow"
  | _ -> failwith "missing equatorial sample after polar overflow"

let () =
  let preset = Scenario.Interior_demo in
  let system = Scenario.initial preset in
  let body = system.bodies.(1) in
  let export ~system ~probe_radius_ratio ~latitude_degrees body =
    System_csv.field_latitude_comparison ~pinned_radius_ratio:2. ~system ~preset
      ~frame:80 ~time:0.125 ~probe_radius_ratio ~latitude_degrees body
  in
  let csv = Option.get (export ~system ~probe_radius_ratio:3. ~latitude_degrees:45. body) in
  require (csv.filename = Printf.sprintf
    "orbit-lab-interior-frame-80-body-%d-radius-3.00-vs-2.00-latitude-comparison.csv" body.id)
    "the comparison filename identifies each distance and frame";
  let rows (csv : System_csv.t) =
    let lines = String.split_on_char '\n' csv.contents in
    let expected_header =
      "scenario,frame,time_years,body_id,body_name,magnetic_latitude_degrees,current_distance_body_radii,"
      ^ "current_distance_km,current_strength_microtesla,pinned_distance_body_radii,pinned_distance_km,"
      ^ "pinned_strength_microtesla,current_to_pinned_ratio,selected_probe\r"
    in
    require (List.hd lines = expected_header && List.length lines = 183) "the comparison has a header and 181 rows";
    List.filter_map (fun line ->
      if line = "" then None
      else (
        require (String.ends_with ~suffix:"\r" line) "the comparison uses CRLF records";
        Some (String.split_on_char ',' (String.trim line))))
      (List.tl lines)
  in
  List.iteri (fun i -> function
    | [ "interior"; "80"; "0.125"; id; "\"Strata\""; degrees; "3.00"; current_km; current
      ; "2.00"; pinned_km; pinned; ratio; selected ] ->
      let latitude = float_of_int (i - 90) in
      let factor = sqrt (1. +. 3. *. sin (latitude *. Float.pi /. 180.) ** 2.) in
      require (int_of_string id = body.id && float_of_string degrees = latitude
        && float_of_string current_km = Materials.kilometers (body.radius *. 3.)
        && float_of_string pinned_km = Materials.kilometers (body.radius *. 2.))
        "each comparison row keeps both physical distances";
      require (abs_float (float_of_string current -. 25. *. factor /. 27.) < 1e-12
        && abs_float (float_of_string pinned -. 25. *. factor /. 8.) < 1e-12
        && abs_float (float_of_string ratio -. 8. /. 27.) < 1e-12
        && selected = string_of_bool (latitude = 45.))
        "the two strengths, ratio, and marker match the field samples"
    | _ -> failwith "unexpected magnetic comparison row")
    (rows csv);
  require (export ~system ~probe_radius_ratio:3. ~latitude_degrees:45. system.bodies.(0) = None)
    "a body without a dipole has no comparison";
  let field = Option.get (Magnetism.dipole 1e308) in
  let system = { system with magnetism = [ body.id, { Magnetism.none with field } ] } in
  let partial = rows (Option.get (export ~system ~probe_radius_ratio:1. ~latitude_degrees:90. body)) in
  require (List.nth (List.nth partial 180) 8 = "" && List.nth (List.nth partial 180) 11 <> ""
    && List.nth (List.nth partial 180) 12 = "" && List.nth (List.nth partial 180) 13 = "true")
    "a polar overflow retains the available pinned strength and marker";
  require (Magnetism.strength_ratio ~current:(Some 0.) ~pinned:(Some 1.) = None
    && Magnetism.strength_ratio ~current:(Some 1.) ~pinned:(Some 0.) = None)
    "zero strengths cannot produce a comparison ratio"
