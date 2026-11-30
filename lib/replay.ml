open Physics

type buffer = (float, Bigarray.float64_elt, Bigarray.c_layout) Bigarray.Array1.t
type t =
  { initial : sample
  ; data : buffer
  ; duration : float
  ; intervals : int
  ; width : int
  ; mutable available : int
  }

let buffer length = Bigarray.Array1.create Bigarray.float64 Bigarray.c_layout length
let width bodies = 1 + (4 * bodies)

let create ~duration ~intervals (initial : sample) =
  let width = width (Array.length initial.bodies) in
  let data = buffer ((intervals + 1) * width) in
  data.{0} <- initial.energy;
  Array.iteri
    (fun i body ->
      let offset = 1 + (4 * i) in
      data.{offset} <- body.position.x;
      data.{offset + 1} <- body.position.y;
      data.{offset + 2} <- body.velocity.x;
      data.{offset + 3} <- body.velocity.y)
    initial.bodies;
  { initial; data; duration; intervals; width; available = 0 }

let append track ~start incoming =
  let length = Bigarray.Array1.dim incoming in
  let count = length / track.width in
  if start <> track.available + 1 || count = 0 || length mod track.width <> 0
     || count > track.intervals - track.available
  then false
  else (
    Bigarray.Array1.blit incoming (Bigarray.Array1.sub track.data (start * track.width) length);
    track.available <- track.available + count;
    true)

let available track = track.available
let complete track = track.available = track.intervals
let bytes track = 8 * Bigarray.Array1.dim track.data

let vector track offset = { x = track.data.{offset}; y = track.data.{offset + 1} }
let position track ~frame ~body = vector track ((frame * track.width) + 1 + (4 * body))

let sample track index =
  if index = 0 then track.initial
  else
    let offset = index * track.width in
    let bodies =
      Array.mapi
        (fun i body ->
          let cursor = offset + 1 + (4 * i) in
          { body with position = vector track cursor; velocity = vector track (cursor + 2) })
        track.initial.bodies
    in
    { time = track.duration *. float_of_int index /. float_of_int track.intervals
    ; energy = track.data.{offset}
    ; bodies
    }
