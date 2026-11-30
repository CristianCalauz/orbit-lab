open Physics

type multiplier = One | Two | Five | Ten
type setup = { multiplier : multiplier; frame : int option }

let factor = function One -> 1 | Two -> 2 | Five -> 5 | Ten -> 10
let multiplier = function "1" -> Some One | "2" -> Some Two | "5" -> Some Five | "10" -> Some Ten | _ -> None
let default = { multiplier = Five; frame = None }
let timeline : Scenario.timeline = { duration = 3.; intervals = 480; max_step = 1. /. 51_200. }

let query { multiplier; frame } =
  let link = "?compare=mass-v1&mass=" ^ string_of_int (factor multiplier) in
  match frame with None -> link | Some index -> link ^ "&frame=" ^ string_of_int index

let from_query search =
  let query = if String.starts_with ~prefix:"?" search then String.sub search 1 (String.length search - 1) else search in
  let fields = List.filter_map (fun entry -> match String.split_on_char '=' entry with
    | [ key; value ] -> Some (key, value) | _ -> None) (String.split_on_char '&' query) in
  if List.assoc_opt "compare" fields <> Some "mass-v1" then None
  else
    let selected = Option.bind (List.assoc_opt "mass" fields) multiplier in
    let frame =
      Option.bind (List.assoc_opt "frame" fields) (fun value ->
        match int_of_string_opt value with
        | Some index when string_of_int index = value && index >= 0 && index <= timeline.intervals -> Some index
        | _ -> None)
    in
    Some { multiplier = Option.value selected ~default:default.multiplier; frame }

let outer_mass = 0.001
let star = 0
let earth = 1
let outer = 2

let reference =
  let planet : Scenario.planet =
    { name = "Outer planet"; kind = Planet; mass = outer_mass; size = Radius 0.00047
    ; parent = star; distance = 1.24; phase = 72.; spin_hours = 0.
    }
  in
  match Scenario.add (Scenario.initial Solar) planet with
  | Ok system -> system.bodies
  | Error message -> invalid_arg message

let initial multiplier =
  let mass = outer_mass *. float_of_int (factor multiplier) in
  Array.map (fun body -> if body.id = outer then { body with mass } else body) reference

let start multiplier =
  let bodies = initial multiplier in
  let first = { time = 0.; bodies; energy = energy bodies } in
  let track = Replay.create ~duration:timeline.duration ~intervals:timeline.intervals ~recipes:[] first in
  bodies, track

let relative track ~frame ~body =
  if frame < 0 || frame > Replay.available track then None
  else
    Option.bind (Replay.position track ~frame ~body:star) (fun origin ->
      Option.map (fun position -> subtract position origin) (Replay.position track ~frame ~body))

type measure =
  { reference_distance : float
  ; variant_distance : float
  ; path_gap : float
  ; variant_pass : float
  }

let measure ~reference ~variant frame =
  match relative reference ~frame ~body:earth, relative variant ~frame ~body:earth,
        relative variant ~frame ~body:outer with
  | Some first, Some second, Some perturber ->
    Some { reference_distance = norm first; variant_distance = norm second
         ; path_gap = distance first second; variant_pass = distance second perturber }
  | _ -> None

type moments = { closest_pass : int; widest_gap : int; extent : float }

let moments ~reference ~variant =
  let last = min (Replay.available reference) (Replay.available variant) in
  let nearest = ref (infinity, 0) and widest = ref (-1., 0) in
  let extent = ref 1.24 in
  for frame = 0 to last do
    Option.iter (fun sample ->
      if sample.variant_pass < fst !nearest then nearest := sample.variant_pass, frame;
      if sample.path_gap > fst !widest then widest := sample.path_gap, frame;
      extent := max !extent (max sample.reference_distance sample.variant_distance))
      (measure ~reference ~variant frame);
    Option.iter (fun position -> extent := max !extent (norm position)) (relative variant ~frame ~body:outer)
  done;
  { closest_pass = snd !nearest; widest_gap = snd !widest; extent = !extent }

let time frame = timeline.duration *. float_of_int frame /. float_of_int timeline.intervals
