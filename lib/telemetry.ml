type metric = Speed of int | Separation of int * int | Near_tide of int * int | Roche_ratio of int * int | Energy_drift
type point = { frame : int; value : float }
type bounds = { lowest : point; highest : point }
type csv = { filename : string; contents : string }
type encounter =
  { first_frame : int
  ; last_frame : int
  ; closest : point
  ; relative_speed : float option
  }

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
  | (Near_tide (id, reference) | Roche_ratio (id, reference)) as tide ->
    (match Replay.body track ~frame id, Replay.body track ~frame reference with
     | Some body, Some reference ->
       Option.bind (Tides.estimate ~reference body) (fun reading ->
         match tide with
         | Near_tide _ -> Some reading.near_outward
         | _ -> Option.map (fun limit -> reading.separation /. limit) reading.fluid_roche_distance)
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

let crossing_time series ~before ~threshold =
  match value series ~frame:before, value series ~frame:(before + 1) with
  | Some first, Some second when (first <= threshold) <> (second <= threshold) ->
    let fraction = (threshold -. first) /. (second -. first) in
    let start = Replay.time_at series.track before in
    let finish = Replay.time_at series.track (before + 1) in
    Some (start +. (fraction *. (finish -. start)))
  | _ -> None

let encounters series ~within =
  match series.metric with
  | (Separation (first, second) | Roche_ratio (first, second)) when Float.is_finite within && within > 0. ->
    refresh series;
    let close first_frame last_frame closest =
      let frame = closest.frame in
      let relative_speed =
        match Replay.velocity series.track ~frame ~body:first, Replay.velocity series.track ~frame ~body:second with
        | Some first, Some second ->
          let speed = Physics.distance first second in
          if Float.is_finite speed then Some speed else None
        | _ -> None
      in
      { first_frame; last_frame; closest; relative_speed }
    in
    let rec scan frame active found =
      if frame > series.available then
        List.rev (match active with
          | None -> found
          | Some (start, closest) -> close start (frame - 1) closest :: found)
      else
        match series.values.(frame), active with
        | Some distance, None when distance <= within ->
          scan (frame + 1) (Some (frame, { frame; value = distance })) found
        | Some distance, Some (start, closest) when distance <= within ->
          let active = if distance < closest.value then Some (start, { frame; value = distance }) else active in
          scan (frame + 1) active found
        | _, Some (start, closest) ->
          scan (frame + 1) None (close start (frame - 1) closest :: found)
        | _, None -> scan (frame + 1) None found
    in
    scan 0 None []
  | _ -> []

let csv series =
  refresh series;
  let name, columns, bodies =
    match series.metric with
    | Speed id -> "speed", "body_id,speed_au_per_year", Printf.sprintf "%d," id
    | Separation (id, reference) ->
      "separation", "body_id,reference_body_id,separation_au", Printf.sprintf "%d,%d," id reference
    | Near_tide (id, reference) ->
      "near-side-tide", "body_id,reference_body_id,near_side_tide_m_per_s2", Printf.sprintf "%d,%d," id reference
    | Roche_ratio (id, reference) ->
      "roche-ratio", "body_id,reference_body_id,separation_over_fluid_roche_distance", Printf.sprintf "%d,%d," id reference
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
