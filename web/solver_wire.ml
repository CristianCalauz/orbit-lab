open Js_of_ocaml
open Orbit
open Physics

let performance = Js.Unsafe.get Js.Unsafe.global "performance"

let now () =
  let milliseconds : Js.number_t = Js.Unsafe.meth_call performance "now" [||] in
  Js.float_of_number milliseconds

let to_js data = Typed_array.from_genarray Typed_array.Float64 (Bigarray.genarray_of_array1 data)
let from_js data = Bigarray.array1_of_genarray (Typed_array.to_genarray data)

let encode (timeline : Scenario.timeline) bodies =
  let data = Replay.buffer (3 + (6 * Array.length bodies)) in
  data.{0} <- timeline.duration;
  data.{1} <- float_of_int timeline.intervals;
  data.{2} <- timeline.max_step;
  Array.iteri
    (fun i body ->
      let offset = 3 + (6 * i) in
      data.{offset} <- body.mass;
      data.{offset + 1} <- body.radius;
      data.{offset + 2} <- body.position.x;
      data.{offset + 3} <- body.position.y;
      data.{offset + 4} <- body.velocity.x;
      data.{offset + 5} <- body.velocity.y)
    bodies;
  to_js data

type job =
  { run : Physics.run
  ; width : int
  ; intervals : int
  ; mutable next : int
  ; mutable elapsed_ms : float
  }

let create (timeline : Scenario.timeline) bodies =
  let { Scenario.duration; intervals; max_step } = timeline in
  let started = now () in
  let run = Physics.prepare ~duration ~intervals ~max_step bodies in
  { run; width = Replay.width (Array.length bodies); intervals; next = 1; elapsed_ms = now () -. started }

let decode values =
  let data = from_js values in
  let length = Bigarray.Array1.dim data in
  if length < 3 || (length - 3) mod 6 <> 0 then invalid_arg "Invalid orbit input";
  let timeline : Scenario.timeline =
    { duration = data.{0}; intervals = int_of_float data.{1}; max_step = data.{2} }
  in
  let bodies =
    Array.init ((length - 3) / 6) (fun i ->
      let offset = 3 + (6 * i) in
      { id = i
      ; name = ""
      ; mass = data.{offset}
      ; radius = data.{offset + 1}
      ; position = { x = data.{offset + 2}; y = data.{offset + 3} }
      ; velocity = { x = data.{offset + 4}; y = data.{offset + 5} }
      })
  in
  create timeline bodies

let complete job = job.next > job.intervals

(* Send the first playable frame immediately, then send batches to limit message overhead. *)
let pump ~budget_ms job =
  let started = now () in
  let start = job.next in
  let capacity = min (if start = 1 then 1 else 32) (job.intervals - start + 1) in
  let data = Replay.buffer (capacity * job.width) in
  let frames = ref 0 in
  while !frames < capacity && (!frames = 0 || now () -. started < budget_ms) do
    Physics.next_frame job.run;
    let offset = !frames * job.width in
    Physics.write_frame job.run (fun index value -> data.{offset + index} <- value);
    incr frames
  done;
  job.next <- job.next + !frames;
  job.elapsed_ms <- job.elapsed_ms +. (now () -. started);
  let data = if !frames = capacity then data else Bigarray.Array1.sub data 0 (!frames * job.width) in
  start, data, job.elapsed_ms
