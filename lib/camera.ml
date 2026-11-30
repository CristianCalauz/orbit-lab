open Physics

type pair = { primary : int; secondary : int; fraction : float }
type frame = { origin : vector; axis : vector }

let make (first : body) (second : body) =
  { primary = first.id; secondary = second.id; fraction = second.mass /. (first.mass +. second.mass) }

let pair bodies ~primary ~secondary =
  let find id = Array.find_opt (fun body -> body.id = id && body.mass > 0.) bodies in
  if primary = secondary then None
  else
    match find primary, find secondary with
    | Some first, Some second -> Some (make first second)
    | _ -> None

let default_pair bodies =
  match Array.find_opt (fun body -> body.mass > 0.) bodies with
  | Some first ->
    Option.map (make first) (Array.find_opt (fun body -> body.mass > 0. && body.id <> first.id) bodies)
  | None -> None

let frame_at pair position =
  match position pair.primary, position pair.secondary with
  | Some primary, Some secondary ->
    let separation = subtract secondary primary in
    let length = norm separation in
    if length <= 0. || not (Float.is_finite length) then None
    else Some { origin = add primary (scale pair.fraction separation); axis = scale (1. /. length) separation }
  | _ -> None

let local frame point =
  let relative = subtract point frame.origin in
  { x = frame.axis.x *. relative.x +. frame.axis.y *. relative.y
  ; y = frame.axis.x *. relative.y -. frame.axis.y *. relative.x }
