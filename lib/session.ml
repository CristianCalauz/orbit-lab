open Physics

type field = Name | Mass | Radius | Parent | Distance | Angle

type draft =
  { name : string
  ; mass : string
  ; radius : string
  ; parent : int
  ; distance : string
  ; angle : string
  }

type replay = { frames : sample array; index : int; playing : bool }
type mode = Setup | Replay of replay

type t =
  { preset : Scenario.preset
  ; initial : sample
  ; selected : int
  ; mode : mode
  ; draft : draft
  ; form_open : bool
  ; error : string option
  ; speed : int
  ; trails : bool
  ; zoom : float
  }

type action =
  | Load of Scenario.preset
  | Select of int
  | Toggle_form
  | Change of field * string
  | Add
  | Remove of int
  | Start
  | Toggle_play
  | Tick
  | Seek of int
  | Step
  | Restart
  | Edit
  | Speed of int
  | Toggle_trails
  | Zoom of float
  | Fit

let years = 8
let initial_sample bodies = { time = 0.; bodies; energy = energy bodies }

let default_draft bodies =
  { name = ""
  ; mass = "0.001"
  ; radius = "0.0005"
  ; parent = bodies.(0).id
  ; distance = "1.6"
  ; angle = "140"
  }

let make preset =
  let bodies = Scenario.initial preset in
  { preset
  ; initial = initial_sample bodies
  ; selected = bodies.(min 1 (Array.length bodies - 1)).id
  ; mode = Setup
  ; draft = default_draft bodies
  ; form_open = false
  ; error = None
  ; speed = 1
  ; trails = true
  ; zoom = 1.
  }

let current model =
  match model.mode with Setup -> model.initial | Replay replay -> replay.frames.(replay.index)

let edit_draft draft field value =
  match field with
  | Name -> { draft with name = value }
  | Mass -> { draft with mass = value }
  | Radius -> { draft with radius = value }
  | Parent -> { draft with parent = Option.value (int_of_string_opt value) ~default:draft.parent }
  | Distance -> { draft with distance = value }
  | Angle -> { draft with angle = value }

let submit model =
  let draft = model.draft in
  let bodies = model.initial.bodies in
  let name = String.trim draft.name in
  let name = if name = "" then Printf.sprintf "Planet %d" (Array.length bodies + 1) else name in
  match List.map (fun value -> float_of_string_opt (String.trim value))
          [ draft.mass; draft.radius; draft.distance; draft.angle ] with
  | [ Some mass; Some radius; Some distance; Some phase ] ->
    let planet : Scenario.planet = { name; mass; radius; parent = draft.parent; distance; phase } in
    (match Scenario.add bodies planet with
     | Error message -> { model with error = Some message }
     | Ok updated ->
       { model with
         initial = initial_sample updated
       ; selected = updated.(Array.length updated - 1).id
       ; draft = { draft with name = ""; angle = Printf.sprintf "%.0f" (mod_float (phase +. 57.) 360.) }
       ; form_open = false
       ; error = None
       })
  | _ -> { model with error = Some "Enter a number for each of the four numeric fields." }

let last replay = Array.length replay.frames - 1
let replay model value = { model with mode = Replay value }
let seek value index = { value with index = max 0 (min (last value) index); playing = false }

let update model action =
  match action, model.mode with
  | Load preset, _ -> { (make preset) with speed = model.speed; trails = model.trails }
  | Select id, _ -> if id = model.selected then model else { model with selected = id }
  | Toggle_form, Setup -> { model with form_open = not model.form_open; error = None }
  | Change (field, value), Setup -> { model with draft = edit_draft model.draft field value; error = None }
  | Add, Setup -> submit model
  | Remove id, Setup ->
    let bodies = Scenario.remove model.initial.bodies ~id in
    let fallback value = if value = id then bodies.(0).id else value in
    { model with
      initial = initial_sample bodies
    ; selected = fallback model.selected
    ; draft = { model.draft with parent = fallback model.draft.parent }
    ; error = None
    }
  | Start, Setup when Array.length model.initial.bodies >= 2 ->
    let frames = trajectory ~years model.initial.bodies in
    replay { model with form_open = false; error = None } { frames; index = 0; playing = true }
  | Toggle_play, Replay value ->
    let index = if value.index = last value then 0 else value.index in
    replay model { value with playing = not value.playing; index }
  | Tick, Replay value when value.playing ->
    let index = min (last value) (value.index + model.speed) in
    replay model { value with index; playing = index < last value }
  | Seek index, Replay value -> replay model (seek value index)
  | Step, Replay value -> replay model (seek value (value.index + 1))
  | Restart, Replay value -> replay model (seek value 0)
  | Edit, Replay _ -> { model with mode = Setup }
  | Speed speed, _ when List.mem speed [ 1; 2; 4 ] -> { model with speed }
  | Toggle_trails, _ -> { model with trails = not model.trails }
  | Zoom amount, _ -> { model with zoom = max 0.15 (min 12. (model.zoom *. amount)) }
  | Fit, _ -> { model with zoom = 1. }
  | _ -> model

let radial_extent model =
  Array.fold_left (fun bound body -> max bound (norm body.position)) 0.65 model.initial.bodies

let energy_drift model sample =
  let original = model.initial.energy in
  if original = 0. then None else Some (100. *. (sample.energy -. original) /. abs_float original)
