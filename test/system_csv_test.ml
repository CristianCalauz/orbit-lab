open Orbit
open Physics

let require condition message = if not condition then failwith message

let () =
  let world id name =
    { id; name; mass = 0.5; radius = 0.03125
    ; position = { x = 0.125; y = -0.25 }; velocity = { x = 1.5; y = -1.75 }
    ; spin = 0.; phase = 0.
    }
  in
  let rows =
    [ "planet", world 2 "Glacé, \"🌑\""
    ; "planet", world 3 " =1+1"
    ; "planet", world 4 "\tWorld"
    ] in
  let csv = System_csv.snapshot ~preset:Scenario.Large_belt ~frame:600 ~time:5. rows in
  let expected =
    "scenario,frame,time_years,body_id,body_name,body_type,mass_solar,radius_au,x_au,y_au,vx_au_per_year,vy_au_per_year\r\n"
    ^ "large-belt,600,5,2,\"Glacé, \"\"🌑\"\"\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75\r\n"
    ^ "large-belt,600,5,3,\"' =1+1\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75\r\n"
    ^ "large-belt,600,5,4,\"'\tWorld\",planet,0.5,0.03125,0.125,-0.25,1.5,-1.75\r\n" in
  require (csv.filename = "orbit-lab-large-belt-frame-600-bodies.csv") "the filename identifies the preset and frame";
  require (csv.contents = expected) "the snapshot preserves numeric fields, order, and quoted names"
