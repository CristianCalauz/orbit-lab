open Physics

type buffer = (float, Bigarray.float64_elt, Bigarray.c_layout) Bigarray.Array1.t

type event =
  { frame : int
  ; impact : impact
  ; first : body
  ; second : body
  ; remnant : body
  }

type layout = { frame : int; slots : body option array; energy_change : float }

type occupant =
  { slot : int
  ; first_frame : int
  ; parent : int option
  ; inventory : Materials.inventory
  ; mutable successor : (int * int) option
  }

type t =
  { initial : sample
  ; data : buffer
  ; duration : float
  ; intervals : int
  ; width : int
  ; occupants : (int, occupant) Hashtbl.t
  ; mutable layouts : layout list
  ; mutable events : event list
  ; mutable available : int
  }

let buffer length = Bigarray.Array1.create Bigarray.float64 Bigarray.c_layout length
let width bodies = 1 + (4 * bodies)

let create ~duration ~intervals ~recipes (initial : sample) =
  let width = width (Array.length initial.bodies) in
  let data = buffer ((intervals + 1) * width) in
  let occupants = Hashtbl.create (Array.length initial.bodies) in
  data.{0} <- initial.energy;
  Array.iteri
    (fun i body ->
      let offset = 1 + (4 * i) in
      data.{offset} <- body.position.x;
      data.{offset + 1} <- body.position.y;
      data.{offset + 2} <- body.velocity.x;
      data.{offset + 3} <- body.velocity.y;
      let inventory = Materials.inventory ~mass:body.mass (List.assoc_opt body.id recipes) in
      Hashtbl.add occupants body.id { slot = i; first_frame = 0; parent = None; inventory; successor = None })
    initial.bodies;
  let layout = { frame = 0; slots = Array.map Option.some initial.bodies; energy_change = 0. } in
  { initial; data; duration; intervals; width; occupants; layouts = [ layout ]; events = []; available = 0 }

let apply_impacts track ~start ~finish impacts =
  let rec build (layouts, events, ids) = function
    | [] -> Some (layouts, events)
    | (frame, (impact : impact)) :: rest ->
      let last = List.hd layouts in
      let i = impact.first_slot and j = impact.second_slot in
      let remnant = impact.remnant in
      let slots = last.slots in
      if frame < start || frame > finish || frame < last.frame
         || i < 0 || j <= i || j >= Array.length slots
         || Hashtbl.mem track.occupants remnant.id || List.mem remnant.id ids
      then None
      else
        match slots.(i), slots.(j) with
        | Some first, Some second ->
          let slots = Array.copy slots in
          let remnant = { remnant with name = Printf.sprintf "Remnant %d" (List.length track.events + List.length events + 1) } in
          slots.(i) <- Some remnant;
          slots.(j) <- None;
          let layout = { frame; slots; energy_change = last.energy_change +. impact.energy_change } in
          let event = { frame; impact; first; second; remnant } in
          build (layout :: layouts, event :: events, remnant.id :: ids) rest
        | _ -> None
  in
  build (track.layouts, [], []) impacts

let register track event =
  let first = Hashtbl.find track.occupants event.first.id in
  let second = Hashtbl.find track.occupants event.second.id in
  let successor = Some (event.frame, event.remnant.id) in
  first.successor <- successor;
  second.successor <- successor;
  let inventory = Materials.combine first.inventory second.inventory in
  Hashtbl.add track.occupants event.remnant.id
    { slot = event.impact.first_slot; first_frame = event.frame; parent = Some event.first.id
    ; inventory; successor = None
    }

let append track ~start ~impacts incoming =
  let length = Bigarray.Array1.dim incoming in
  let count = length / track.width in
  if start <> track.available + 1 || count = 0 || length mod track.width <> 0
     || count > track.intervals - track.available
  then false
  else
    match apply_impacts track ~start ~finish:(track.available + count) impacts with
    | None -> false
    | Some (layouts, events) ->
      Bigarray.Array1.blit incoming (Bigarray.Array1.sub track.data (start * track.width) length);
      List.iter (register track) (List.rev events);
      track.events <- events @ track.events;
      track.layouts <- layouts;
      track.available <- track.available + count;
      true

let available track = track.available
let intervals track = track.intervals
let complete track = track.available = track.intervals
let bytes track = 8 * Bigarray.Array1.dim track.data

let vector track offset = { x = track.data.{offset}; y = track.data.{offset + 1} }
let has_frame track frame = frame >= 0 && frame <= track.available

let body_vector offset track ~frame ~body =
  if not (has_frame track frame) then None
  else
    match Hashtbl.find_opt track.occupants body with
    | Some occupant when occupant.first_frame <= frame ->
      (match occupant.successor with
       | Some (last, _) when last <= frame -> None
       | _ -> Some (vector track ((frame * track.width) + 1 + (4 * occupant.slot) + offset)))
    | _ -> None

let position = body_vector 0
let velocity = body_vector 2

let layout track frame = List.find (fun (layout : layout) -> layout.frame <= frame) track.layouts

let events track = List.rev track.events
let energy_change track frame = (layout track frame).energy_change

let energy_drift track ~frame =
  let initial = track.initial.energy in
  if initial = 0. || not (has_frame track frame) then None
  else
    let current = track.data.{frame * track.width} in
    Some (100. *. (current -. initial -. energy_change track frame) /. abs_float initial)

let rec resolve track ~frame id =
  match Hashtbl.find_opt track.occupants id with
  | None -> None
  | Some occupant when frame < occupant.first_frame -> Option.bind occupant.parent (resolve track ~frame)
  | Some occupant ->
    match occupant.successor with
    | Some (retired, next) when retired <= frame -> resolve track ~frame next
    | _ -> Some id

let remnant_inventory track id =
  match Hashtbl.find_opt track.occupants id with
  | Some { parent = Some _; inventory; _ } -> Some inventory
  | _ -> None

let sample track index =
  if index = 0 then track.initial
  else
    let offset = index * track.width in
    let layout = layout track index in
    let active = ref [] in
    for i = Array.length layout.slots - 1 downto 0 do
      match layout.slots.(i) with
      | None -> ()
      | Some body ->
        let cursor = offset + 1 + (4 * i) in
        active := { body with position = vector track cursor; velocity = vector track (cursor + 2) } :: !active
    done;
    let bodies = Array.of_list !active in
    { time = track.duration *. float_of_int index /. float_of_int track.intervals
    ; energy = track.data.{offset}
    ; bodies
    }
