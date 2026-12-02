open Js_of_ocaml
open Orbit
open Physics

let performance = Js.Unsafe.get Js.Unsafe.global "performance"

let now () =
  let milliseconds : Js.number_t = Js.Unsafe.meth_call performance "now" [||] in
  Js.float_of_number milliseconds

let to_js data = Typed_array.from_genarray Typed_array.Float64 (Bigarray.genarray_of_array1 data)
let from_js data = Bigarray.array1_of_genarray (Typed_array.to_genarray data)

let body_width = 9

let write_body data offset body =
  data.{offset} <- float_of_int body.id;
  data.{offset + 1} <- body.mass;
  data.{offset + 2} <- body.radius;
  data.{offset + 3} <- body.position.x;
  data.{offset + 4} <- body.position.y;
  data.{offset + 5} <- body.velocity.x;
  data.{offset + 6} <- body.velocity.y;
  data.{offset + 7} <- body.spin;
  data.{offset + 8} <- body.phase

let read_body data offset =
  { id = int_of_float data.{offset}
  ; name = ""
  ; mass = data.{offset + 1}
  ; radius = data.{offset + 2}
  ; position = { x = data.{offset + 3}; y = data.{offset + 4} }
  ; velocity = { x = data.{offset + 5}; y = data.{offset + 6} }
  ; spin = data.{offset + 7}
  ; phase = data.{offset + 8}
  }

let input_width = 5
let maneuver_width = 4

let encode ~collision ~maneuvers (timeline : Scenario.timeline) bodies =
  let count = List.length maneuvers in
  let body_start = input_width + (maneuver_width * count) in
  let data = Replay.buffer (body_start + (body_width * Array.length bodies)) in
  data.{0} <- timeline.duration;
  data.{1} <- float_of_int timeline.intervals;
  data.{2} <- timeline.max_step;
  data.{3} <- (match collision with Merge -> 0. | Elastic -> 1. | Fragmentation -> 2.);
  data.{4} <- float_of_int count;
  List.iteri (fun i (plan : Physics.maneuver) ->
    let offset = input_width + (maneuver_width * i) in
    data.{offset} <- float_of_int plan.frame;
    data.{offset + 1} <- float_of_int plan.body_id;
    data.{offset + 2} <- plan.delta.x;
    data.{offset + 3} <- plan.delta.y) maneuvers;
  Array.iteri (fun i body -> write_body data (body_start + (body_width * i)) body) bodies;
  to_js data

let event_width = 5 + (2 * body_width) + 2

let encode_impacts impacts =
  let data = Replay.buffer (event_width * List.length impacts) in
  List.iteri
    (fun i (frame, (impact : impact)) ->
      let offset = event_width * i in
      data.{offset} <- float_of_int frame;
      data.{offset + 1} <- impact.time;
      data.{offset + 2} <- float_of_int impact.first_slot;
      data.{offset + 3} <- float_of_int impact.second_slot;
      (match impact.outcome with
       | Merger remnant ->
         data.{offset + 4} <- 0.;
         write_body data (offset + 5) remnant
       | Elastic_rebound { normal_speed } ->
         data.{offset + 4} <- 1.;
         data.{offset + 5} <- normal_speed
       | Breakup { remnant; debris } ->
         data.{offset + 4} <- 2.;
         write_body data (offset + 5) remnant;
         write_body data (offset + 5 + body_width) debris);
      data.{offset + event_width - 2} <- impact.kinetic_loss;
      data.{offset + event_width - 1} <- impact.energy_change)
    impacts;
  to_js data

let decode_impacts values =
  let data = from_js values in
  let length = Bigarray.Array1.dim data in
  if length mod event_width <> 0 then invalid_arg "Invalid impact data";
  List.init (length / event_width) (fun i ->
    let offset = event_width * i in
    let outcome =
      match data.{offset + 4} with
      | 0. -> Merger (read_body data (offset + 5))
      | 1. -> Elastic_rebound { normal_speed = data.{offset + 5} }
      | 2. -> Breakup { remnant = read_body data (offset + 5); debris = read_body data (offset + 5 + body_width) }
      | _ -> invalid_arg "Invalid impact outcome"
    in
    ( int_of_float data.{offset}
    , { time = data.{offset + 1}
      ; first_slot = int_of_float data.{offset + 2}
      ; second_slot = int_of_float data.{offset + 3}
      ; outcome
      ; kinetic_loss = data.{offset + event_width - 2}
      ; energy_change = data.{offset + event_width - 1}
      } ))

let encode_maneuver_events events =
  let values = Array.make (3 * List.length events) (Js.number_of_float 0.) in
  List.iteri (fun i (event : Physics.maneuver_event) ->
    let code, energy =
      match event.outcome with
      | Applied energy -> 1., energy
      | Body_missing -> 2., 0.
      | Velocity_out_of_range -> 3., 0.
    in
    values.(3 * i) <- Js.number_of_float (float_of_int event.frame);
    values.(3 * i + 1) <- Js.number_of_float code;
    values.(3 * i + 2) <- Js.number_of_float energy) events;
  Js.array values

let decode_maneuver_events values : Physics.maneuver_event list =
  let values = Js.to_array values in
  let length = Array.length values in
  if length mod 3 <> 0 then invalid_arg "Invalid maneuver results";
  List.init (length / 3) (fun i ->
    let offset = 3 * i in
    let frame = int_of_float (Js.float_of_number values.(offset)) in
    let outcome =
      match Js.float_of_number values.(offset + 1) with
      | 1. -> Applied (Js.float_of_number values.(offset + 2))
      | 2. -> Body_missing
      | 3. -> Velocity_out_of_range
      | _ -> invalid_arg "Invalid maneuver result"
    in
    { frame; outcome })

type batch =
  { start : int
  ; data : Replay.buffer
  ; impacts : (int * Physics.impact) list
  ; maneuver_events : Physics.maneuver_event list
  ; elapsed : float
  }

type job =
  { run : Physics.run
  ; width : int
  ; intervals : int
  ; mutable next : int
  ; mutable elapsed_ms : float
  }

let create ~collision ~maneuvers (timeline : Scenario.timeline) bodies =
  let { Scenario.duration; intervals; max_step } = timeline in
  let started = now () in
  let run = Physics.prepare ~collision ~maneuvers ~duration ~intervals ~max_step bodies in
  { run; width = Replay.width (Array.length bodies); intervals; next = 1; elapsed_ms = now () -. started }

let decode values =
  let data = from_js values in
  let length = Bigarray.Array1.dim data in
  if length < input_width then invalid_arg "Invalid orbit input";
  let count = int_of_float data.{4} in
  if count < 0 || count > (length - input_width) / maneuver_width then invalid_arg "Invalid maneuver count";
  let body_start = input_width + (maneuver_width * count) in
  if (length - body_start) mod body_width <> 0 then invalid_arg "Invalid orbit input";
  let timeline : Scenario.timeline =
    { duration = data.{0}; intervals = int_of_float data.{1}; max_step = data.{2} }
  in
  let bodies =
    Array.init ((length - body_start) / body_width) (fun i -> read_body data (body_start + (body_width * i)))
  in
  let collision =
    match data.{3} with 0. -> Merge | 1. -> Elastic | 2. -> Fragmentation | _ -> invalid_arg "Invalid collision rule"
  in
  let maneuvers : Physics.maneuver list =
    List.init count (fun i ->
      let offset = input_width + (maneuver_width * i) in
      { frame = int_of_float data.{offset}; body_id = int_of_float data.{offset + 1}
      ; delta = { x = data.{offset + 2}; y = data.{offset + 3} } })
  in
  create ~collision ~maneuvers timeline bodies

let complete job = job.next > job.intervals

(* Send the first playable frame immediately, then send batches to limit message overhead. *)
let pump ~budget_ms job =
  let started = now () in
  let start = job.next in
  let capacity = min (if start = 1 then 1 else 32) (job.intervals - start + 1) in
  let data = Replay.buffer (capacity * job.width) in
  let frames = ref 0 in
  let impacts = ref [] in
  while !frames < capacity && (!frames = 0 || now () -. started < budget_ms) do
    Physics.next_frame job.run;
    List.iter (fun event -> impacts := (start + !frames, event) :: !impacts) (Physics.take_impacts job.run);
    let offset = !frames * job.width in
    Physics.write_frame job.run (fun index value -> data.{offset + index} <- value);
    incr frames
  done;
  job.next <- job.next + !frames;
  job.elapsed_ms <- job.elapsed_ms +. (now () -. started);
  let data = if !frames = capacity then data else Bigarray.Array1.sub data 0 (!frames * job.width) in
  { start; data; impacts = List.rev !impacts; maneuver_events = Physics.take_maneuvers job.run; elapsed = job.elapsed_ms }
