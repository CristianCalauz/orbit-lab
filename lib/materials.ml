type element = Iron | Nickel | Silicon | Carbon

type material =
  { symbol : string
  ; name : string
  ; density : float
  }

type recipe = (element * int) list
type error = Invalid_percentage | Repeated_element | Total of int

let elements = [ Iron; Nickel; Silicon; Carbon ]

(* Reference densities from NIST X-Ray Mass Attenuation Coefficients, Table 1. *)
let describe = function
  | Iron -> { symbol = "Fe"; name = "Iron"; density = 7.874 }
  | Nickel -> { symbol = "Ni"; name = "Nickel"; density = 8.902 }
  | Silicon -> { symbol = "Si"; name = "Silicon"; density = 2.330 }
  | Carbon -> { symbol = "C"; name = "Carbon (graphite)"; density = 1.700 }

let recipe_total = 10_000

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
      if total = recipe_total then Ok (List.filter (fun (_, amount) -> amount > 0) parts)
      else Error (Total total)
    | (_, amount) :: _ when amount < 0 || amount > recipe_total -> Error Invalid_percentage
    | (element, _) :: _ when List.mem element seen -> Error Repeated_element
    | (element, amount) :: remaining -> count (element :: seen) (total + amount) remaining
  in
  count [] 0 parts

let ingredients recipe = recipe

type inventory = { known : (element * float) list; unknown : float }

let inventory ~mass = function
  | None -> { known = []; unknown = mass }
  | Some recipe ->
    { known = List.map (fun (element, parts) -> element, mass *. float_of_int parts /. float_of_int recipe_total) recipe
    ; unknown = 0.
    }

let combine a b =
  let mass element inventory = Option.value (List.assoc_opt element inventory.known) ~default:0. in
  { known = List.filter_map
      (fun element ->
        let total = mass element a +. mass element b in
        if total = 0. then None else Some (element, total))
      elements
  ; unknown = a.unknown +. b.unknown
  }

let density recipe =
  let volume_per_gram =
    List.fold_left
      (fun volume (element, parts) ->
        let fraction = float_of_int parts /. float_of_int recipe_total in
        volume +. (fraction /. (describe element).density))
      0. recipe
  in
  1. /. volume_per_gram

let au_meters = 149_597_870_700.
let solar_mass_kg = 1.9884e30
let sphere_factor = 4. *. Float.pi /. 3.

let radius_au ~mass recipe =
  let volume_m3 = mass *. solar_mass_kg /. (1000. *. density recipe) in
  Float.cbrt (volume_m3 /. sphere_factor) /. au_meters

let bulk_density ~mass ~radius =
  let radius_m = radius *. au_meters in
  let volume_m3 = sphere_factor *. radius_m *. radius_m *. radius_m in
  mass *. solar_mass_kg /. volume_m3 /. 1000.

let kilometers au = au *. au_meters /. 1000.
