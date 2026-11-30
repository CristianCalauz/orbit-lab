open Physics

type sizing = Manual | Recipe
type field = Name | Mass | Radius | Parent | Distance | Angle | Percentage of Materials.element

type draft =
  { name : string
  ; mass : string
  ; radius : string
  ; sizing : sizing
  ; percentages : (Materials.element * string) list
  ; parent : int
  ; distance : string
  ; angle : string
  }

type replay = { frames : sample array; index : int; playing : bool }
type mode = Setup | Replay of replay

type t =
  { preset : Scenario.preset
  ; system : Scenario.system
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
  | Set_sizing of sizing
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
  ; sizing = Manual
  ; percentages =
      [ Materials.Iron, "70"; Materials.Nickel, "10"; Materials.Silicon, "20"; Materials.Carbon, "0" ]
  ; parent = bodies.(0).id
  ; distance = "1.6"
  ; angle = "140"
  }

let make preset =
  let system = Scenario.initial preset in
  let bodies = system.bodies in
  { preset
  ; system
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
  | Percentage element ->
    let percentages =
      List.map (fun (key, old) -> key, (if key = element then value else old)) draft.percentages
    in
    { draft with percentages }

let ( let* ) = Result.bind

let draft_recipe draft =
  let rec parse amounts = function
    | [] -> Materials.make_recipe (List.rev amounts)
    | (element, value) :: remaining ->
      match Materials.parse_percentage value with
      | None -> Error Materials.Invalid_percentage
      | Some parts -> parse ((element, parts) :: amounts) remaining
  in
  parse [] draft.percentages

let parse_number name value =
  match float_of_string_opt (String.trim value) with
  | Some number -> Ok number
  | None -> Error ("Enter a number for " ^ name ^ ".")

let draft_size draft =
  match draft.sizing with
  | Manual ->
    let* radius = parse_number "body radius" draft.radius in
    Ok (Scenario.Radius radius)
  | Recipe ->
    match draft_recipe draft with
    | Ok recipe -> Ok (Scenario.Composition recipe)
    | Error (Materials.Total _) -> Error "Composition must total 100% by mass."
    | Error Materials.Invalid_percentage ->
      Error "Enter 0–100% for each element, with up to two decimal places."
    | Error Materials.Repeated_element -> Error "Each element can appear once in the recipe."

let set_system model (system : Scenario.system) =
  { model with system; initial = initial_sample system.bodies }

let submit model =
  let draft = model.draft in
  let bodies = model.initial.bodies in
  let name = String.trim draft.name in
  let name = if name = "" then Printf.sprintf "Planet %d" (Array.length bodies + 1) else name in
  let result =
    let* mass = parse_number "mass" draft.mass in
    let* size = draft_size draft in
    let* distance = parse_number "orbit radius" draft.distance in
    let* phase = parse_number "starting angle" draft.angle in
    let planet : Scenario.planet = { name; mass; size; parent = draft.parent; distance; phase } in
    let* system = Scenario.add model.system planet in
    Ok (system, phase)
  in
  match result with
  | Error message -> { model with error = Some message }
  | Ok (system, phase) ->
    { (set_system model system) with
      selected = system.bodies.(Array.length system.bodies - 1).id
    ; draft = { draft with name = ""; angle = Printf.sprintf "%.0f" (mod_float (phase +. 57.) 360.) }
    ; form_open = false
    ; error = None
    }

let last replay = Array.length replay.frames - 1
let replay model value = { model with mode = Replay value }
let seek value index = { value with index = max 0 (min (last value) index); playing = false }

let update model action =
  match action, model.mode with
  | Load preset, _ -> { (make preset) with speed = model.speed; trails = model.trails }
  | Select id, _ -> if id = model.selected then model else { model with selected = id }
  | Toggle_form, Setup -> { model with form_open = not model.form_open; error = None }
  | Set_sizing sizing, Setup -> { model with draft = { model.draft with sizing }; error = None }
  | Change (field, value), Setup -> { model with draft = edit_draft model.draft field value; error = None }
  | Add, Setup -> submit model
  | Remove id, Setup ->
    let system = Scenario.remove model.system ~id in
    let fallback value = if value = id then system.bodies.(0).id else value in
    { (set_system model system) with
      selected = fallback model.selected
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
