open Orbit
open Physics

let require condition message = if not condition then failwith message

(* Independent Horizons DE441 checkpoints at JD 2461132.8125, 2461406.75,
   2461954.625 and 2462867.75 TDB. The reference XY positions are taken
   directly from the J2000 ecliptic vectors after subtracting the Sun. *)
let checkpoints =
  [ 48, [| (-0.1477075455618, -0.4414734744069); (0.3364515243619, 0.6382382862613)
           ; (-0.9768961082749, -0.2113420457242); (1.302297129834, -0.4595127214428)
           ; (-2.337691235493, 4.694879335946); (9.451443629185, 0.7652125555045)
           ; (9.565821441655, 16.96247027754); (29.86327803072, 0.8071545397641) |]
  ; 192, [| (0.07417783421593, -0.4498560066557); (-0.5645134118440, 0.4428607816393)
           ; (-0.1741632764788, 0.9677853216081); (-1.026981094687, 1.286336536219)
           ; (-3.992624726523, 3.539025559149); (9.120306350583, 2.267984603052)
           ; (8.603740036997, 17.41508076709); (29.82038150943, 1.670811007620) |]
  ; 480, [| (0.3602154973005, -0.07113346847300); (0.3600953656599, -0.6321545917928)
           ; (0.1830288732986, -1.000080259657); (0.7256262296859, 1.310127726218)
           ; (-5.444494106652, -0.06187107689590); (7.740449405325, 5.049667788985)
           ; (6.605673846271, 18.15887247047); (29.66160075489, 3.391920601775) |]
  ; 960, [| (-0.3723000730086, 0.04833435564197); (0.5753900321248, -0.4444632438970)
           ; (-0.1737147716600, 0.9678427648385); (-1.618752768649, 0.3784211982916)
           ; (-1.780411297735, -5.027477105960); (3.643250984618, 8.293352677957)
           ; (3.112374540471, 18.89698259891); (29.18257289457, 6.233063377181) |]
  ]

let current_orbit reference body = Option.get (Orbit_estimate.estimate ~reference body)

let () =
  let preset = Scenario.Solar_system in
  let world = Scenario.initial preset in
  let ids = Array.map (fun body -> body.name) world.bodies |> Array.to_list in
  require (ids = [ "Sun"; "Mercury"; "Venus"; "Earth"; "Mars"; "Jupiter"; "Saturn"; "Uranus"; "Neptune" ])
    "Solar System includes the Sun and all eight planets in order";
  require (norm (center_of_mass world.bodies) < 1e-14 && norm (momentum world.bodies) < 1e-14)
    "Initial positions and velocities use the system barycentre";
  let sun = world.bodies.(Planetary_ephemeris.sun_id) in
  Array.iteri (fun id expected ->
    let body = world.bodies.(id + 1) in
    let actual = Option.get (current_orbit sun body).eccentricity in
    let tolerance = min 0.007 (0.5 *. expected) in
    require (abs_float (actual -. expected) < tolerance)
      (body.name ^ " has the expected eccentricity"))
    [| 0.2056; 0.0068; 0.0167; 0.0934; 0.0484; 0.0542; 0.0472; 0.0086 |];
  let Scenario.{ duration; intervals; max_step } = Scenario.timeline preset world in
  require (duration = 5. && intervals = 960) "The preset covers five Julian years";
  let replay = trajectory ~duration ~intervals ~max_step world.bodies in
  let maxima = Array.make 8 0. in
  List.iter (fun (frame, expected) ->
    let sample = replay.(frame) in
    require (Array.length sample.bodies = 9) "All bodies remain on stable trajectories";
    let sun = sample.bodies.(0).position in
    Array.iteri (fun i (x, y) ->
      let body = sample.bodies.(i + 1) in
      let value = subtract body.position sun in
      let relative_error = distance value { x; y } /. Float.hypot x y in
      require (relative_error < 0.008)
        (Printf.sprintf "%s at %.2f years differs from Horizons by %.4g%%"
           body.name sample.time (relative_error *. 100.));
      maxima.(i) <- max maxima.(i) relative_error)
      expected)
    checkpoints;
  require (maxima.(2) < 2e-5) "The Earth–Moon barycentre stays within 0.002% of the measured projection";
  Array.iteri (fun i relative_error ->
    Printf.printf "%s %.5f%%\n" world.bodies.(i + 1).name (100. *. relative_error))
    maxima
