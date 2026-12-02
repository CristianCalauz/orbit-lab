open Physics

type buffer = (float, Bigarray.float64_elt, Bigarray.c_layout) Bigarray.Array1.t

type event =
  { frame : int
  ; impact : impact
  ; first : body
  ; second : body
  }

let remnant event =
  match event.impact.outcome with
  | Merger body | Breakup { remnant = body; _ } -> Some body
  | Elastic_rebound _ -> None

let products event =
  match event.impact.outcome with
  | Merger body -> [ body ]
  | Breakup { remnant; debris } -> [ remnant; debris ]
  | Elastic_rebound _ -> []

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
  ; mutable remaining_maneuvers : int list
  ; maneuver_events : (int, Physics.maneuver_event) Hashtbl.t
  ; maneuver_energy : float array option
  ; mutable layouts : layout list
  ; mutable events : event list
  ; mutable event_count : int
  ; mutable available : int
  }

let buffer length = Bigarray.Array1.create Bigarray.float64 Bigarray.c_layout length
let width bodies = 1 + (4 * bodies)

let create ?(maneuvers = []) ~duration ~intervals ~recipes (initial : sample) =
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
  let remaining_maneuvers = List.map (fun (plan : Physics.maneuver) -> plan.frame) maneuvers in
  let maneuver_energy = if maneuvers = [] then None else Some (Array.make (intervals + 1) 0.) in
  { initial; data; duration; intervals; width; occupants; remaining_maneuvers; maneuver_energy
  ; maneuver_events = Hashtbl.create (List.length maneuvers)
  ; layouts = [ layout ]; events = []
  ; event_count = 0; available = 0
  }

let apply_impacts track ~start ~finish impacts =
  let rec build layouts events ids previous_frame number = function
    | [] -> Some (layouts, events)
    | (frame, (impact : impact)) :: rest ->
      let last = List.hd layouts in
      let i = impact.first_slot and j = impact.second_slot in
      let slots = last.slots in
      if frame < previous_frame || frame > finish || i < 0 || j <= i || j >= Array.length slots
      then None
      else
        match slots.(i), slots.(j) with
        | Some first, Some second ->
          let next layouts ids impact =
            let event = { frame; impact; first; second } in
            build layouts (event :: events) ids frame (number + 1) rest
          in
          let unused body = not (Hashtbl.mem track.occupants body.id || List.mem body.id ids) in
          let replace remnant debris outcome ids =
            let slots = Array.copy slots in
            slots.(i) <- Some remnant;
            slots.(j) <- debris;
            let layout = { frame; slots; energy_change = last.energy_change +. impact.energy_change } in
            next (layout :: layouts) ids { impact with outcome }
          in
          (match impact.outcome with
           | Elastic_rebound { normal_speed } ->
             if not (Float.is_finite normal_speed) || normal_speed <= 0.
                || impact.energy_change <> 0. || impact.kinetic_loss <> 0.
             then None else next layouts ids impact
           | Merger remnant ->
             if not (unused remnant) then None
             else
               let remnant = { remnant with name = Printf.sprintf "Remnant %d" number } in
               replace remnant None (Merger remnant) (remnant.id :: ids)
           | Breakup { remnant; debris } ->
             let total = first.mass +. second.mass in
             if not (unused remnant && unused debris) || remnant.id = debris.id
                || not (debris.mass > 0. && debris.mass <= remnant.mass
                        && abs_float (remnant.mass +. debris.mass -. total) <= total *. 1e-12)
                || not (Float.is_finite impact.energy_change && Float.is_finite impact.kinetic_loss)
                || impact.kinetic_loss < 0.
             then None
             else
               let remnant = { remnant with name = Printf.sprintf "Remnant %d" number } in
               let debris = { debris with name = Printf.sprintf "Debris %d" number } in
               replace remnant (Some debris) (Breakup { remnant; debris }) (remnant.id :: debris.id :: ids))
        | _ -> None
  in
  build track.layouts [] [] start (track.event_count + 1) impacts

let register track event =
  let predecessors () =
    let first = Hashtbl.find track.occupants event.first.id in
    let second = Hashtbl.find track.occupants event.second.id in
    first, second, Materials.combine first.inventory second.inventory
  in
  let occupy ~parent ~slot inventory product =
    Hashtbl.add track.occupants product.id
      { slot; first_frame = event.frame; parent = Some parent; inventory; successor = None }
  in
  match event.impact.outcome with
  | Elastic_rebound _ -> ()
  | Merger remnant ->
    let first, second, inventory = predecessors () in
    let successor = Some (event.frame, remnant.id) in
    first.successor <- successor;
    second.successor <- successor;
    occupy ~parent:event.first.id ~slot:event.impact.first_slot inventory remnant
  | Breakup { remnant; debris } ->
    let first, second, inventory = predecessors () in
    let debris_share = debris.mass /. (remnant.mass +. debris.mass) in
    let portion share : Materials.inventory =
      { known = List.map (fun (ingredient, mass) -> ingredient, mass *. share) inventory.known
      ; unknown = inventory.unknown *. share }
    in
    first.successor <- Some (event.frame, remnant.id);
    second.successor <- Some (event.frame, debris.id);
    occupy ~parent:event.first.id ~slot:event.impact.first_slot (portion (1. -. debris_share)) remnant;
    occupy ~parent:event.second.id ~slot:event.impact.second_slot (portion debris_share) debris

let check_maneuvers ~start ~finish =
  let rec check expected = function
    | [] ->
      (match expected with frame :: _ when frame <= finish -> None | _ -> Some expected)
    | (event : Physics.maneuver_event) :: rest ->
      match expected with
      | frame :: remaining when frame >= start && frame <= finish && frame = event.frame ->
        (match event.outcome with
         | Applied energy when not (Float.is_finite energy) -> None
         | _ -> check remaining rest)
      | _ -> None
  in
  check

let append_maneuvers track ~start ~finish events =
  List.iter (fun (event : Physics.maneuver_event) -> Hashtbl.add track.maneuver_events event.frame event) events;
  Option.iter (fun energy ->
    let rec fill first total = function
      | [] -> Array.fill energy first (finish - first + 1) total
      | (event : Physics.maneuver_event) :: rest ->
        Array.fill energy first (event.frame - first) total;
        let total = match event.outcome with Applied value -> total +. value | _ -> total in
        fill event.frame total rest
    in
    fill start energy.(start - 1) events) track.maneuver_energy

let append ?(maneuvers = []) track ~start ~impacts incoming =
  let length = Bigarray.Array1.dim incoming in
  let count = length / track.width in
  let finish = track.available + count in
  if start <> track.available + 1 || count = 0 || length mod track.width <> 0
     || count > track.intervals - track.available
  then false
  else
    match check_maneuvers ~start ~finish track.remaining_maneuvers maneuvers, apply_impacts track ~start ~finish impacts with
    | Some remaining, Some (layouts, events) ->
      Bigarray.Array1.blit incoming (Bigarray.Array1.sub track.data (start * track.width) length);
      List.iter (register track) (List.rev events);
      track.events <- events @ track.events;
      track.event_count <- track.event_count + List.length events;
      track.layouts <- layouts;
      append_maneuvers track ~start ~finish maneuvers;
      track.remaining_maneuvers <- remaining;
      track.available <- finish;
      true
    | _ -> false

let available track = track.available
let intervals track = track.intervals
let time_at track frame =
  if frame = 0 then track.initial.time else track.duration *. float_of_int frame /. float_of_int track.intervals
let complete track = track.available = track.intervals
let bytes track = 8 * Bigarray.Array1.dim track.data

let vector track offset = { x = track.data.{offset}; y = track.data.{offset + 1} }
let has_frame track frame = frame >= 0 && frame <= track.available
let last_occupied_frame track occupant =
  match occupant.successor with Some (frame, _) -> frame - 1 | None -> track.available

let occupant_at track ~frame body =
  if not (has_frame track frame) then None
  else
    match Hashtbl.find_opt track.occupants body with
    | Some occupant as present when occupant.first_frame <= frame && frame <= last_occupied_frame track occupant ->
      present
    | _ -> None

let body_vector offset track ~frame ~body =
  Option.map (fun occupant ->
    vector track ((frame * track.width) + 1 + (4 * occupant.slot) + offset))
    (occupant_at track ~frame body)

let position = body_vector 0
let velocity = body_vector 2

let iter_positions track ~body ~first ~last visit =
  Option.iter (fun occupant ->
    let first = max first occupant.first_frame in
    let last = min last (last_occupied_frame track occupant) in
    let offset = 1 + (4 * occupant.slot) in
    for frame = first to last do
      visit frame (vector track ((frame * track.width) + offset))
    done)
    (Hashtbl.find_opt track.occupants body)

let layout track frame = List.find (fun (layout : layout) -> layout.frame <= frame) track.layouts
let topology_frame track frame = (layout track frame).frame

let read_body track offset slot body =
  let cursor = offset + 1 + (4 * slot) in
  { body with position = vector track cursor; velocity = vector track (cursor + 2) }

let body track ~frame id =
  Option.bind (occupant_at track ~frame id) (fun occupant ->
    Option.map (read_body track (frame * track.width) occupant.slot) (layout track frame).slots.(occupant.slot))

let events track = List.rev track.events
let event_count track = track.event_count
let recent_events track count =
  let rec collect remaining chronological = function
    | event :: older when remaining > 0 -> collect (remaining - 1) (event :: chronological) older
    | _ -> chronological
  in
  collect count [] track.events
let maneuver_event track ~frame = Hashtbl.find_opt track.maneuver_events frame

let energy_change track frame =
  let collisions = (layout track frame).energy_change in
  match track.maneuver_energy with
  | Some energy -> collisions +. energy.(min frame track.available)
  | None -> collisions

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
      | Some body -> active := read_body track offset i body :: !active
    done;
    let bodies = Array.of_list !active in
    { time = time_at track index
    ; energy = track.data.{offset}
    ; bodies
    }
