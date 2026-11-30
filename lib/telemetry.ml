type metric = Speed of int | Separation of int * int | Energy_drift
type point = { frame : int; value : float }
type bounds = { lowest : point; highest : point }
type csv = { filename : string; contents : string }

type t =
  { track : Replay.t
  ; metric : metric
  ; values : float option array
  ; mutable available : int
  ; mutable bounds : bounds option
  }

let create track metric =
  { track; metric; values = Array.make (Replay.intervals track + 1) None; available = -1; bounds = None }

let measure track metric frame =
  match metric with
  | Speed body -> Option.map Physics.norm (Replay.velocity track ~frame ~body)
  | Separation (first, second) ->
    (match Replay.position track ~frame ~body:first, Replay.position track ~frame ~body:second with
     | Some first, Some second -> Some (Physics.distance first second)
     | _ -> None)
  | Energy_drift -> Replay.energy_drift track ~frame

let expand point = function
  | None -> Some { lowest = point; highest = point }
  | Some { lowest; highest } ->
    let lowest = if point.value < lowest.value then point else lowest in
    let highest = if point.value > highest.value then point else highest in
    Some { lowest; highest }

let refresh series =
  let latest = Replay.available series.track in
  for frame = series.available + 1 to latest do
    match measure series.track series.metric frame with
    | Some value when Float.is_finite value ->
      series.values.(frame) <- Some value;
      series.bounds <- expand { frame; value } series.bounds
    | _ -> ()
  done;
  series.available <- latest

let available series = series.available
let bounds series = series.bounds
let value series ~frame =
  if frame >= 0 && frame <= series.available then series.values.(frame) else None

let csv series =
  refresh series;
  let name, columns, bodies =
    match series.metric with
    | Speed id -> "speed", "body_id,speed_au_per_year", Printf.sprintf "%d," id
    | Separation (id, reference) ->
      "separation", "body_id,reference_body_id,separation_au", Printf.sprintf "%d,%d," id reference
    | Energy_drift -> "energy-drift", "energy_drift_percent", ""
  in
  let output = Buffer.create ((series.available + 1) * 48) in
  Printf.bprintf output "frame,time_years,%s\r\n" columns;
  for frame = 0 to series.available do
    Printf.bprintf output "%d,%.17g,%s" frame (Replay.time_at series.track frame) bodies;
    Option.iter (Printf.bprintf output "%.17g") series.values.(frame);
    Buffer.add_string output "\r\n"
  done;
  { filename = "orbit-lab-" ^ name ^ ".csv"; contents = Buffer.contents output }
