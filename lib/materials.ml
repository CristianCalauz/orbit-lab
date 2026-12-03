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

type element = Fe | Ni | Si | C | Mg | O | S | Ca | Al | H | He

let elements = [ Fe; Ni; Si; C; Mg; O; S; Ca; Al; H; He ]

type elemental_reference = Earth_bulk | Solar_photosphere | Moon_silicate

let reference_key = function
  | Earth_bulk -> "earth-bulk"
  | Solar_photosphere -> "solar-photosphere"
  | Moon_silicate -> "moon-silicate"

let reference_of_key = function
  | "earth-bulk" -> Some Earth_bulk
  | "solar-photosphere" -> Some Solar_photosphere
  | "moon-silicate" -> Some Moon_silicate
  | _ -> None

type inventory =
  { known : (ingredient * float) list
  ; elemental : (element * float) list
  ; other : float
  ; unknown : float
  }

let reference_inventory ~mass reference =
  let fractions, other =
    match reference with
    | Earth_bulk ->
      (* McDonough (2003), Table 3. Smaller constituents are grouped. *)
      [ Fe, 0.32; O, 0.297; Si, 0.161; Mg, 0.154; Ni, 0.0182
      ; Ca, 0.0171; Al, 0.0159; S, 0.00635 ], 0.01045
    | Solar_photosphere ->
      (* Asplund, Amarsi & Grevesse (2021), present-day surface mass fractions. *)
      [ H, 0.7438; He, 0.2423 ], 0.0139
    | Moon_silicate ->
      (* O'Neill (1991) model in Charlier et al. (2018), Table 1. Convert
         the oxides to elemental mass and normalize by their 100.16 total. *)
      [ O, 0.434226; Mg, 0.211330; Si, 0.208144; Fe, 0.096232
      ; Ca, 0.023547; Al, 0.020608 ], 0.005913
  in
  { known = []; elemental = List.map (fun (element, share) -> element, mass *. share) fractions
  ; other = mass *. other; unknown = 0.
  }

let inventory ?reference ~mass = function
  | None when reference = Some Earth_bulk -> reference_inventory ~mass Earth_bulk
  | None -> { known = []; elemental = []; other = 0.; unknown = mass }
  | Some recipe ->
    { known = List.map (fun (ingredient, parts) -> ingredient, mass *. fraction parts) recipe.parts
    ; elemental = []; other = 0.; unknown = 0.
    }

let combine a b =
  let merge keys first second =
    let mass key parts = Option.value (List.assoc_opt key parts) ~default:0. in
    List.filter_map (fun key ->
      let total = mass key first +. mass key second in
      if total = 0. then None else Some (key, total)) keys
  in
  { known = merge catalog a.known b.known
  ; elemental = merge elements a.elemental b.elemental
  ; other = a.other +. b.other; unknown = a.unknown +. b.unknown
  }

let portion share inventory =
  let scale parts = List.map (fun (key, mass) -> key, mass *. share) parts in
  { known = scale inventory.known; elemental = scale inventory.elemental
  ; other = inventory.other *. share; unknown = inventory.unknown *. share
  }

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
    inventory.known @ inventory.elemental
  in
  List.map (fun element ->
    let mass = List.fold_left (fun total (source, mass) ->
      if source = element then total +. mass else total) 0. contributions
    in
    element, mass)
    elements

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
let au_of_kilometers km = km *. 1000. /. au_meters
let solar_masses_of_kilograms kg = kg /. solar_mass_kg
