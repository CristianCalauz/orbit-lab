open Orbit

let require condition message = if not condition then failwith message
let near tolerance a b = abs_float (a -. b) <= tolerance

let test_geometry () =
  let covered = Transit.covered_fraction ~planet_ratio:0.1 in
  require (covered ~separation:1.1 = 0. && covered ~separation:2. = 0.
           && near 1e-14 (covered ~separation:0.9) 0.01
           && near 1e-14 (covered ~separation:0.) 0.01)
    "nonoverlapping discs should block no light and a fully interior disc should block its area";
  let partial = covered ~separation:1. in
  require (partial > 0. && partial < 0.01
           && covered ~separation:1.05 < partial
           && covered ~separation:(1.1 -. 1e-7) < 1e-8)
    "the overlap must decrease continuously to zero across partial contact";
  require (near 1e-14 (Transit.covered_fraction ~planet_ratio:1. ~separation:1.)
             ((2. /. 3.) -. (sqrt 3. /. (2. *. Float.pi)))
           && Transit.covered_fraction ~planet_ratio:1.2 ~separation:0.1 = 1.)
    "equal radii and complete stellar coverage should match the analytic areas"

let test_orbit () =
  let orbit = Transit.trajectory () in
  let observe radius tilt = Transit.observe orbit { radius; tilt; frame = None } in
  let full = observe Jupiter Edge_on in
  let radius = Transit.planet_radius Jupiter in
  let depth = (radius /. Transit.star_radius) ** 2. in
  let times = Option.get full.moments in
  let omega = sqrt (Physics.gravity *. 1.001 /. (0.05 ** 3.)) in
  let duration = 2. *. asin ((radius +. Transit.star_radius) /. 0.05) *. 8766. /. omega in
  require (Array.length full.samples = Transit.intervals + 1 && times.deepest = Transit.midpoint
           && full.kind = Full && near 1e-12 full.depth depth
           && near 0.003 times.duration_hours duration
           && times.ingress < times.deepest && times.egress > times.deepest)
    "the solved edge-on transit must match the analytic depth and duration";
  require (full.samples.(times.ingress - 1).flux = 1.
           && full.samples.(times.egress + 1).flux = 1.
           && full.samples.(times.ingress).flux < 1. && full.samples.(times.egress).flux < 1.)
    "jump targets must be the first and last dimmed samples";
  Array.iteri (fun frame (sample : Transit.reading) ->
    require (near 1e-7 sample.flux full.samples.(Transit.intervals - frame).flux)
      "the circular edge-on light curve must be symmetric") full.samples;
  let small = observe Small Edge_on and large = observe Large Edge_on and tilted = observe Jupiter Two in
  require (near 1e-12 small.depth (0.6 *. 0.6 *. depth) && near 1e-12 large.depth (1.4 *. 1.4 *. depth)
           && tilted.kind = Full && near 1e-12 tilted.depth depth
           && (Option.get tilted.moments).duration_hours < times.duration_hours)
    "depth scales with area and a shorter full chord keeps the same maximum dimming";
  List.iter (fun radius ->
    let grazing = observe radius Five_half and miss = observe radius Eight in
    require (grazing.kind = Grazing && grazing.depth > 0.
             && grazing.depth < (observe radius Edge_on).depth
             && (Option.get grazing.moments).duration_hours < times.duration_hours
             && miss.kind = Miss && miss.depth = 0. && miss.moments = None
             && Array.for_all (fun (sample : Transit.reading) -> sample.flux = 1.) miss.samples)
      "viewing angle must distinguish a grazing dip from a miss")
    [ Transit.Small; Jupiter; Large ]

let test_query () =
  List.iter (fun radius -> List.iter (fun tilt -> List.iter (fun frame ->
    let setup : Transit.setup = { radius; tilt; frame } in
    require (Transit.from_query (Transit.query setup) = Some setup)
      "shared observations must restore the exact geometry and frame")
    [ None; Some 0; Some Transit.midpoint; Some Transit.intervals ]) [ Transit.Edge_on; Two; Five_half; Eight ])
    [ Transit.Small; Jupiter; Large ];
  require (Transit.from_query "?transit=light-curve-v1&radius=unknown&tilt=NaN&frame=-1" = Some Transit.default
           && Transit.from_query "?transit=light-curve-v1&frame=481" = Some Transit.default
           && Transit.from_query "?transit=unknown" = None
           && Transit.from_query "?transfer=hohmann-v1" = None)
    "unknown settings should use valid defaults and unrelated query routes should stay independent"

let () =
  test_geometry ();
  test_orbit ();
  test_query ()
