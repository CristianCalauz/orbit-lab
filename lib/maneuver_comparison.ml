open Physics

type positions = { original : vector option; modified : vector option }
type bounds = { minimum : vector; maximum : vector }
type separation = { frame : int; distance : float }

type t =
  { original : Replay.t
  ; modified : Replay.t
  ; plan : Physics.maneuver
  ; mutable available : int
  ; mutable bounds : bounds option
  ; mutable widest : separation option
  }

let create ~original ~modified plan =
  { original; modified; plan; available = -1; bounds = None; widest = None }

let common_frames t = min (Replay.available t.original) (Replay.available t.modified)

let positions t ~frame : positions =
  let read track =
    match Replay.position track ~frame ~body:t.plan.body_id with
    | Some point when Float.is_finite point.x && Float.is_finite point.y -> Some point
    | _ -> None
  in
  if frame > common_frames t then { original = None; modified = None }
  else { original = read t.original; modified = read t.modified }

let separation (pair : positions) =
  match pair with
  | { original = Some first; modified = Some second } ->
    let dx = first.x -. second.x and dy = first.y -. second.y in
    let distance = Float.hypot dx dy in
    if Float.is_finite distance then Some distance else None
  | _ -> None

let include_point t point =
  t.bounds <- Some (
    match t.bounds with
    | None -> { minimum = point; maximum = point }
    | Some { minimum; maximum } ->
      { minimum = { x = min minimum.x point.x; y = min minimum.y point.y }
      ; maximum = { x = max maximum.x point.x; y = max maximum.y point.y }
      })

let refresh t =
  let last = common_frames t in
  for frame = t.available + 1 to last do
    let pair = positions t ~frame in
    Option.iter (include_point t) pair.original;
    Option.iter (include_point t) pair.modified;
    if frame >= t.plan.frame then
      match separation pair, t.widest with
      | Some distance, None -> t.widest <- Some { frame; distance }
      | Some distance, Some previous when distance > previous.distance -> t.widest <- Some { frame; distance }
      | _ -> ()
  done;
  t.available <- last

let available t = t.available
let bounds t = t.bounds
let widest t = t.widest
