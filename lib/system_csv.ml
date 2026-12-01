type t = { filename : string; contents : string }

type row =
  { kind : string
  ; body : Physics.body
  ; remnant_inventory : Materials.inventory option
  }

let name_cell name =
  let trimmed = String.trim name in
  let formula = List.exists (fun prefix -> String.starts_with ~prefix trimmed)
    [ "="; "+"; "-"; "@"; "＝"; "＋"; "－"; "＠" ] in
  let leading_control = name <> "" && List.mem name.[0] [ '\t'; '\r'; '\n' ] in
  let text = if formula || leading_control then "'" ^ name else name in
  "\"" ^ String.concat "\"\"" (String.split_on_char '"' text) ^ "\""

let number value = Printf.sprintf "%.17g" value

let write_properties output system (body : Physics.body) =
  match Body_properties.density system body with
  | None -> Buffer.add_string output ",,,,,,"
  | Some (density, basis) ->
    let basis = match basis with Composition -> "composition" | Mass_radius -> "mass_radius" in
    let period, direction =
      match Body_properties.rotation body with
      | No_spin -> "", "none"
      | Spinning (period, direction) ->
        let direction = match direction with Clockwise -> "clockwise" | Counterclockwise -> "counterclockwise" in
        number period, direction
    in
    let strength, field_model =
      let settings = Body_properties.magnetism system body.id in
      match Magnetism.surface_strength settings.field with
      | None -> "", "unspecified"
      | Some strength -> number strength, "illustrative_dipole"
    in
    Printf.bprintf output ",%.17g,%s,%s,%s,%s,%s" density basis period direction strength field_model

let write_composition output system (body : Physics.body) remnant_inventory =
  if Physics.is_tracer body then Buffer.add_string output ",,,,,,,,"
  else (
    let basis, inventory =
      match remnant_inventory with
      | Some inventory -> "merger_inventory", inventory
      | None ->
        let recipe = List.assoc_opt body.id system.Scenario.recipes in
        let basis = if Option.is_some recipe then "recipe" else "unspecified" in
        basis, Materials.inventory ~mass:body.mass recipe
    in
    let known = Materials.elemental_masses inventory in
    let fraction element = List.assoc element known /. body.mass in
    Printf.bprintf output ",%s,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g" basis
      (fraction Fe) (fraction Ni) (fraction Si) (fraction C) (fraction Mg) (fraction O)
      (inventory.unknown /. body.mass))

let snapshot ~system ~preset ~frame ~time rows =
  let scenario = Scenario.key preset in
  let output = Buffer.create (128 * List.length rows) in
  Buffer.add_string output
    ("scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year"
     ^ ",density_g_cm3,density_basis,spin_period_hours,spin_direction,surface_field_microtesla,surface_field_model"
     ^ ",composition_basis,known_iron_mass_fraction,known_nickel_mass_fraction,known_silicon_mass_fraction"
     ^ ",known_carbon_mass_fraction,known_magnesium_mass_fraction,known_oxygen_mass_fraction,unknown_mass_fraction\r\n");
  List.iter (fun { kind; body; remnant_inventory } ->
    Printf.bprintf output "%s,%d,%.17g,%d,%s,%s,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g"
      scenario frame time body.id (name_cell body.name) kind body.mass body.radius
      body.position.x body.position.y body.velocity.x body.velocity.y;
    write_properties output system body;
    write_composition output system body remnant_inventory;
    Buffer.add_string output "\r\n")
    rows;
  { filename = Printf.sprintf "orbit-lab-%s-frame-%d-bodies.csv" scenario frame
  ; contents = Buffer.contents output
  }

let write_field_profile ~system ~preset ~frame ~time ~suffix (body : Physics.body) points =
  let field = (Body_properties.magnetism system body.id).field in
  Option.map (fun _ ->
    let scenario = Scenario.key preset in
    let output = Buffer.create 8_192 in
    Buffer.add_string output
      ("scenario,frame,time_years,body_id,body_name,magnetic_latitude_degrees,distance_body_radii,distance_km"
       ^ ",field_strength_microtesla,inclination_degrees,selected_probe\r\n");
    let context = Printf.sprintf "%s,%d,%.17g,%d,%s" scenario frame time body.id (name_cell body.name) in
    List.iter (fun (radius_ratio, latitude_degrees, selected) ->
      let distance = Materials.kilometers (body.radius *. radius_ratio) in
      Printf.bprintf output "%s,%.17g,%.2f,%.17g" context latitude_degrees radius_ratio distance;
      (match Magnetism.sample_at ~radius_ratio ~latitude_degrees field with
       | None -> Buffer.add_string output ",,"
       | Some sample -> Printf.bprintf output ",%.17g,%.17g" sample.magnitude sample.inclination_degrees);
      Printf.bprintf output ",%b\r\n" selected)
      points;
    { filename = Printf.sprintf "orbit-lab-%s-frame-%d-body-%d-%s.csv" scenario frame body.id suffix
    ; contents = Buffer.contents output
    })
    (Magnetism.surface_strength field)

let field_profile ~system ~preset ~frame ~time ~probe_radius_ratio ~latitude_degrees body =
  let latitude =
    if latitude_degrees < 0. then Printf.sprintf "%gs" (-.latitude_degrees)
    else if latitude_degrees > 0. then Printf.sprintf "%gn" latitude_degrees
    else "0"
  in
  let suffix = Printf.sprintf "lat-%s-field-profile" latitude in
  let points = List.init 61 (fun step ->
    let radius_ratio = float_of_int (step + 20) /. 20. in
    radius_ratio, latitude_degrees, radius_ratio = probe_radius_ratio)
  in
  write_field_profile ~system ~preset ~frame ~time ~suffix body points

let field_latitude_profile ~system ~preset ~frame ~time ~probe_radius_ratio ~latitude_degrees body =
  let suffix = Printf.sprintf "radius-%.2f-latitude-sweep" probe_radius_ratio in
  let points = List.init 181 (fun step ->
    let latitude = float_of_int (step - 90) in
    probe_radius_ratio, latitude, latitude = latitude_degrees)
  in
  write_field_profile ~system ~preset ~frame ~time ~suffix body points
