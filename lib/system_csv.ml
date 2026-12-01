type t = { filename : string; contents : string }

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
  | None -> Buffer.add_string output ",,,,,,\r\n"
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
    Printf.bprintf output ",%.17g,%s,%s,%s,%s,%s\r\n" density basis period direction strength field_model

let snapshot ~system ~preset ~frame ~time rows =
  let scenario = Scenario.key preset in
  let output = Buffer.create (128 * List.length rows) in
  Buffer.add_string output
    ("scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year"
     ^ ",density_g_cm3,density_basis,spin_period_hours,spin_direction,surface_field_microtesla,surface_field_model\r\n");
  List.iter (fun (kind, (body : Physics.body)) ->
    Printf.bprintf output "%s,%d,%.17g,%d,%s,%s,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g"
      scenario frame time body.id (name_cell body.name) kind body.mass body.radius
      body.position.x body.position.y body.velocity.x body.velocity.y;
    write_properties output system body)
    rows;
  { filename = Printf.sprintf "orbit-lab-%s-frame-%d-bodies.csv" scenario frame
  ; contents = Buffer.contents output
  }
