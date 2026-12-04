open Physics

let epoch = "1 Jan 2026 TDB"
let sun_id = 0
let earth_id = 3

(* JPL Horizons DE441 geometric states at JD 2461041.5 TDB, centred on
   the Solar System barycentre in the J2000 ecliptic. Position is in AU
   and velocity in AU/day. GM is in km³/s² from JPL's DE440 mass table.
   Where available, each planet uses its system barycentre and system GM.
   Mean radii and representative rotation periods describe the planets. *)
let sources =
  [ ("Sun", 132_712_440_041.27942, 695_700., (609.12 /. 24.),
      (-3.067316167378726E-03, -5.533329071575707E-03, 1.316841939795200E-04),
      (7.176071432730415E-06, 1.778134123198417E-07, -1.358857619127603E-07))
  ; ("Mercury", 22_031.868551, 2439.4, 58.6462,
      (-2.182686205450464E-01, -4.147409447718479E-01, -1.357158539794414E-02),
      (1.923902835424443E-02, -1.173744846416334E-02, -2.723291810929642E-03))
  ; ("Venus", 324_858.592, 6051.8, (-243.018),
      (8.580993344897782E-02, -7.272957113886563E-01, -1.491237238108241E-02),
      (1.994573625940069E-02, 2.400543706150917E-03, -1.117607682227194E-03))
  ; ("Earth", (398_600.435507 +. 4902.800118), 6371.0084, 0.99726968,
      (-1.773370747156838E-01, 9.622523452526156E-01, 7.481811261711240E-05),
      (-1.720441912161837E-02, -3.113475766614930E-03, 1.404870141466829E-07))
  ; ("Mars", 42_828.375816, 3389.50, 1.02595676,
      (3.375123606947087E-01, -1.392535345017499E+00, -3.728554259370234E-02),
      (1.412658804156271E-02, 4.540381003546958E-03, -2.512212534152572E-04))
  ; ("Jupiter", 126_712_764.1, 69_911., 0.41354,
      (-1.697070346353225E+00, 4.923349385564657E+00, 1.755792409730332E-02),
      (-7.223439827890030E-03, -2.101362046966160E-03, 1.703650410958014E-04))
  ; ("Saturn", 37_940_584.8418, 58_232., 0.44401,
      (9.504276049054493E+00, 2.522051287305764E-01, -3.828038443137736E-01),
      (-4.559084781779595E-04, 5.564849965275845E-03, -7.862514484979138E-05))
  ; ("Uranus", 5_794_556.4, 25_362., (-0.71833),
      (9.877250659026895E+00, 1.679448208074637E+01, -6.558811494333421E-02),
      (-3.419224980854433E-03, 1.810555427714117E-03, 5.101817757255198E-05))
  ; ("Neptune", 6_836_527.100580, 24_622., 0.67125,
      (2.986905272472160E+01, 5.134061341695503E-01, -6.989354910096494E-01),
      (-7.462115765231789E-05, 3.157285164825036E-03, -6.329921433600240E-05))
  ]

let subtract3 (a, b, c) (x, y, z) = a -. x, b -. y, c -. z
let dot3 (a, b, c) (x, y, z) = a *. x +. b *. y +. c *. z
let cross3 (a, b, c) (x, y, z) =
  b *. z -. c *. y, c *. x -. a *. z, a *. y -. b *. x

let flatten position velocity =
  let hx, hy, hz = cross3 position velocity in
  let horizontal = Float.hypot hx hy in
  if horizontal = 0. then (
    let xy (x, y, _) = { x; y } in
    xy position, xy velocity)
  else
    (* Rotate around the line of nodes to remove inclination while keeping
       orbital phase, radius, radial speed and angular momentum magnitude. *)
    let nx = -.hy /. horizontal and ny = hx /. horizontal in
    let h = Float.hypot horizontal hz in
    let normal = hx /. h, hy /. h, hz /. h in
    let node = nx, ny, 0. in
    let in_plane = cross3 normal node in
    let planar vector =
      let along = dot3 vector node and across = dot3 vector in_plane in
      { x = along *. nx -. across *. ny; y = along *. ny +. across *. nx }
    in
    planar position, planar velocity

let model_mass gm =
  let seconds_per_year = 365.25 *. 86_400. in
  let au = Materials.kilometers 1. in
  gm *. seconds_per_year *. seconds_per_year /. (Physics.gravity *. au *. au *. au)

let initial_bodies () =
  let (_, _, _, _, sun_position, sun_velocity) = List.hd sources in
  List.mapi (fun id (name, gm, radius_km, spin_days, position, velocity) ->
    let position, velocity = flatten (subtract3 position sun_position) (subtract3 velocity sun_velocity) in
    { id; name; mass = model_mass gm; radius = Materials.au_of_kilometers radius_km
    ; position; velocity = scale 365.25 velocity
    ; spin = spin_from_hours (24. *. spin_days); phase = 0.
    }) sources |> Array.of_list
