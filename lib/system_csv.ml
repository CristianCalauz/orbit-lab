type t = { filename : string; contents : string }

let name_cell name =
  let trimmed = String.trim name in
  let formula = List.exists (fun prefix -> String.starts_with ~prefix trimmed)
    [ "="; "+"; "-"; "@"; "＝"; "＋"; "－"; "＠" ] in
  let leading_control = name <> "" && List.mem name.[0] [ '\t'; '\r'; '\n' ] in
  let text = if formula || leading_control then "'" ^ name else name in
  "\"" ^ String.concat "\"\"" (String.split_on_char '"' text) ^ "\""

let snapshot ~preset ~frame ~time rows =
  let scenario = Scenario.key preset in
  let output = Buffer.create (128 * List.length rows) in
  Buffer.add_string output
    "scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year\r\n";
  List.iter (fun (kind, (body : Physics.body)) ->
    Printf.bprintf output "%s,%d,%.17g,%d,%s,%s,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g\r\n"
      scenario frame time body.id (name_cell body.name) kind body.mass body.radius
      body.position.x body.position.y body.velocity.x body.velocity.y)
    rows;
  { filename = Printf.sprintf "orbit-lab-%s-frame-%d-bodies.csv" scenario frame
  ; contents = Buffer.contents output
  }
