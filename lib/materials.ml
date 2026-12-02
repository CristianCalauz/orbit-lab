type ingredient = Iron | Nickel | Silicon | Carbon | Quartz | Forsterite

type material =
  { symbol : string
  ; name : string
  ; density : float
  }

type layers = { core : ingredient; mantle : ingredient; core_share : int }
type recipe = { parts : (ingredient * int) list; layers : layers option }
type error = Invalid_percentage | Repeated_element | Total of int

let catalog = [ Iron; Nickel; Silicon; Carbon; Quartz; Forsterite ]

(* Solid reference densities from NIST and the Handbook of Mineralogy. *)
let describe = function
  | Iron -> { symbol = "Fe"; name = "Iron"; density = 7.874 }
  | Nickel -> { symbol = "Ni"; name = "Nickel"; density = 8.902 }
  | Silicon -> { symbol = "Si"; name = "Silicon"; density = 2.330 }
  | Carbon -> { symbol = "C"; name = "Carbon (graphite)"; density = 1.700 }
  | Quartz -> { symbol = "SiO₂"; name = "Quartz"; density = 2.65 }
  | Forsterite -> { symbol = "Mg₂SiO₄"; name = "Forsterite"; density = 3.275 }

let key = function
  | Iron -> "fe"
  | Nickel -> "ni"
  | Silicon -> "si"
  | Carbon -> "c"
  | Quartz -> "quartz"
  | Forsterite -> "forsterite"

let find value = List.find_opt (fun ingredient -> key ingredient = value) catalog

let recipe_total = 10_000
let fraction parts = float_of_int parts /. float_of_int recipe_total
let specific_volume ingredient parts = fraction parts /. (describe ingredient).density

let parse_percentage input =
  match String.trim input with
  | "" -> Some 0
  | value ->
    match float_of_string_opt value with
    | Some percent when Float.is_finite percent && percent >= 0. && percent <= 100. ->
      let scaled = percent *. 100. in
      let rounded = Float.round scaled in
      if abs_float (scaled -. rounded) < 1e-8 then Some (int_of_float rounded) else None
    | _ -> None

let make_recipe parts =
  let rec count seen total = function
    | [] ->
      if total = recipe_total then
        Ok { parts = List.filter (fun (_, amount) -> amount > 0) parts; layers = None }
      else Error (Total total)
    | (_, amount) :: _ when amount < 0 || amount > recipe_total -> Error Invalid_percentage
    | (element, _) :: _ when List.mem element seen -> Error Repeated_element
    | (element, amount) :: remaining -> count (element :: seen) (total + amount) remaining
  in
  count [] 0 parts

let make_layers ~core ~mantle ~core_share =
  if core_share <= 0 || core_share >= recipe_total then Error Invalid_percentage
  else
    let parts =
      if core = mantle then [ core, recipe_total ]
      else [ core, core_share; mantle, recipe_total - core_share ]
    in
    Ok { parts; layers = Some { core; mantle; core_share } }

let ingredients recipe = recipe.parts
let layers recipe = recipe.layers

let core_radius_fraction { core; mantle; core_share } =
  let core_volume = specific_volume core core_share in
  let mantle_volume = specific_volume mantle (recipe_total - core_share) in
  Float.cbrt (core_volume /. (core_volume +. mantle_volume))

type inventory = { known : (ingredient * float) list; unknown : float }

let inventory ~mass = function
  | None -> { known = []; unknown = mass }
  | Some recipe ->
    { known = List.map (fun (ingredient, parts) -> ingredient, mass *. fraction parts) recipe.parts
    ; unknown = 0.
    }

let combine a b =
  let mass element inventory = Option.value (List.assoc_opt element inventory.known) ~default:0. in
  { known = List.filter_map
      (fun element ->
        let total = mass element a +. mass element b in
        if total = 0. then None else Some (element, total))
      catalog
  ; unknown = a.unknown +. b.unknown
  }

type element = Fe | Ni | Si | C | Mg | O

let elemental_masses inventory =
  let mineral mass formula =
    let formula_mass = List.fold_left (fun total (_, weight) -> total +. weight) 0. formula in
    List.map (fun (element, weight) -> element, mass *. (weight /. formula_mass)) formula
  in
  (* The ideal formulas use the CIAAW 2024 abridged atomic weights. *)
  let contributions = List.concat_map (fun (ingredient, mass) ->
    match ingredient with
    | Iron -> [ Fe, mass ]
    | Nickel -> [ Ni, mass ]
    | Silicon -> [ Si, mass ]
    | Carbon -> [ C, mass ]
    | Quartz -> mineral mass [ Si, 28.085; O, 2. *. 15.999 ]
    | Forsterite -> mineral mass [ Mg, 2. *. 24.305; Si, 28.085; O, 4. *. 15.999 ])
    inventory.known
  in
  List.map (fun element ->
    let mass = List.fold_left (fun total (source, mass) ->
      if source = element then total +. mass else total) 0. contributions
    in
    element, mass)
    [ Fe; Ni; Si; C; Mg; O ]

let density recipe =
  let volume_per_gram =
    List.fold_left
      (fun volume (ingredient, parts) -> volume +. specific_volume ingredient parts)
      0. recipe.parts
  in
  1. /. volume_per_gram

let au_meters = 149_597_870_700.
let solar_mass_kg = 1.9884e30
let kilograms mass = mass *. solar_mass_kg
let sphere_factor = 4. *. Float.pi /. 3.

let radius_au ~mass recipe =
  let volume_m3 = kilograms mass /. (1000. *. density recipe) in
  Float.cbrt (volume_m3 /. sphere_factor) /. au_meters

let bulk_density ~mass ~radius =
  let radius_m = radius *. au_meters in
  let volume_m3 = sphere_factor *. radius_m *. radius_m *. radius_m in
  kilograms mass /. volume_m3 /. 1000.

let kilometers au = au *. au_meters /. 1000.
