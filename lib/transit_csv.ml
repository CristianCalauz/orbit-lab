let header =
  String.concat "," [
    "frame"; "time_from_nominal_seconds"; "ideal_relative_flux";
    "first_relative_flux"; "stacked_relative_flux";
    "first_fit_relative_flux"; "first_residual_ppm"; "first_transformed_residual_ppm";
    "stacked_fit_relative_flux"; "stacked_residual_ppm"; "stacked_transformed_residual_ppm";
    "simulated_noise_model"; "fit_noise_model"; "noise_ppm"; "visits"; "seed";
    "simulated_midpoint_seconds"; "first_fitted_midpoint_seconds";
    "stacked_fitted_midpoint_seconds"; "setup_query"
  ]

let seconds frame = Printf.sprintf "%.0f" (3600. *. Transit.hours frame)
let offset_seconds offset = seconds (Transit.midpoint + offset)

let fitted_midpoint (fit : Photometry.depth_fit option) =
  let timing = Option.bind fit (fun fitted -> fitted.timing) in
  Option.fold ~none:"" ~some:(fun (value : Photometry.timing_fit) ->
    offset_seconds value.midpoint_offset) timing

let quoted field = "\"" ^ String.concat "\"\"" (String.split_on_char '"' field) ^ "\""

let render (setup : Transit.setup) (samples : Photometry.result) =
  Option.map (fun (photo : Photometry.setup) ->
    let first_fit = Option.map (fun (fit : Photometry.depth_comparison) -> fit.first_depth) samples.depths
    and stack_fit = Option.map (fun (fit : Photometry.depth_comparison) -> fit.average_depth) samples.depths in
    let context = Printf.sprintf ",%s,%s,%d,%d,%d,%s,%s,%s,%s\r\n"
      (Photometry.noise_model_key photo.noise_model)
      (Photometry.noise_model_key (Photometry.assumed_noise_model photo))
      photo.noise_ppm photo.visits photo.seed
      (offset_seconds (Option.value photo.timing_offset ~default:0))
      (fitted_midpoint first_fit) (fitted_midpoint stack_fit)
      (quoted (Transit.query setup)) in
    let output = Buffer.create 65536 in
    let write_fit frame = function
      | None -> Buffer.add_string output ",,,"
      | Some (fit : Photometry.depth_fit) ->
        Printf.bprintf output ",%.17g,%.17g,%.17g"
          fit.fitted_flux.(frame) (1e6 *. fit.residual.(frame)) (1e6 *. fit.transformed_residual.(frame))
    in
    Buffer.add_string output header;
    Buffer.add_string output "\r\n";
    Array.iteri (fun frame ideal ->
      Printf.bprintf output "%d,%s,%.17g,%.17g,%.17g"
        frame (seconds frame) ideal samples.first.(frame) samples.average.(frame);
      write_fit frame first_fit;
      write_fit frame stack_fit;
      Buffer.add_string output context) samples.reference_flux;
    Buffer.contents output) setup.photometry
