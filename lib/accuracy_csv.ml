let header =
  String.concat ","
    [ "frame"; "elapsed_days"; "steps_per_orbit"; "reference_x_au"; "reference_y_au"
    ; "planet_x_au"; "planet_y_au"; "planet_vx_au_per_year"; "planet_vy_au_per_year"
    ; "position_error_km"; "radial_error_km"; "transverse_error_km"
    ; "semimajor_axis_drift_km"; "eccentricity_drift"; "energy_drift_percent"; "setup_query" ]

let render (setup : Accuracy.setup) (result : Accuracy.result) =
  let output = Buffer.create 65536 in
  let query = Accuracy.query setup and steps = Accuracy.steps setup.resolution in
  let km = Materials.kilometers in
  let optional format = Option.fold ~none:"" ~some:format in
  let write frame elapsed (reference : Physics.vector) steps (reading : Accuracy.reading) =
    Printf.bprintf output "%d,%.17g,%d,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%s,%s,%.17g,\"%s\"\r\n"
      frame elapsed steps reference.x reference.y reading.position.x reading.position.y
      reading.velocity.x reading.velocity.y (km reading.error) (km reading.radial_error)
      (km reading.transverse_error)
      (optional (fun axis -> Printf.sprintf "%.17g" (km axis)) reading.semimajor_error)
      (optional (Printf.sprintf "%.17g") reading.eccentricity_error)
      reading.energy_drift_percent query
  in
  Buffer.add_string output header;
  Buffer.add_string output "\r\n";
  Array.iteri (fun frame reference ->
    let elapsed = Accuracy.elapsed_days frame in
    write frame elapsed reference steps result.coarse.readings.(frame);
    write frame elapsed reference (2 * steps) result.fine.readings.(frame)) result.reference;
  Buffer.contents output
