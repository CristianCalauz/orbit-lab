open Orbit
open Browser

let id side field = "flyby-" ^ Flyby.key side ^ "-" ^ field
let km_s value = Maneuver.speed_km_s { x = value; y = 0. }
let speed = Printf.sprintf "%.3f"

let render_pass side (pass : Flyby.pass option) =
  let show field value = set (id side field) (Option.fold ~none:"—" ~some:Fun.id value) in
  let row prefix measure =
    let reading format pick = Option.map (fun (pass : Flyby.pass) -> format (pick pass)) pass in
    let incoming (pass : Flyby.pass) = km_s (measure pass.approach) in
    let outgoing (pass : Flyby.pass) = km_s (measure pass.departure) in
    show (prefix ^ "-in") (reading speed incoming);
    show (prefix ^ "-out") (reading speed outgoing);
    show (prefix ^ "-delta") (reading (Printf.sprintf "%+.3f") (fun pass -> outgoing pass -. incoming pass))
  in
  row "sun" (fun (reading : Flyby.reading) -> reading.sun_speed);
  row "giant" (fun (reading : Flyby.reading) -> reading.giant_speed);
  show "closest-distance" (Option.map (fun (pass : Flyby.pass) -> Printf.sprintf "%.5f AU" pass.closest.distance) pass);
  List.iter (fun field -> disable (id side field) (Option.is_none pass)) [ "closest"; "departure" ]

let bind ~model dispatch =
  let cache = ref None in
  let pass side = Option.bind !cache (fun (_, passes) -> List.assoc_opt side passes |> Option.join) in
  List.iter (fun side ->
    let jump (point : Flyby.pass -> Flyby.reading) =
      Option.iter (fun pass ->
        dispatch (Session.Jump ((point pass).frame, Flyby.probe_id side))) (pass side)
    in
    click (id side "closest") (fun () -> jump (fun pass -> pass.closest));
    click (id side "departure") (fun () -> jump (fun pass -> pass.departure))) Flyby.sides;
  click "flyby-approach" (fun () -> dispatch (Session.Seek 0));
  fun () ->
    let state = model () in
    let active = Session.experiment state = Session.Flyby in
    hide "flyby-panel" (not active);
    match active, state.mode with
    | true, Replay run ->
      (match !cache with
       | Some (track, _) when run.track == track -> ()
       | _ when Replay.complete run.track ->
         cache := Some (run.track, List.map (fun side -> side, Flyby.analyze run.track side) Flyby.sides)
       | _ -> cache := None);
      hide "flyby-start-hint" true;
      hide "flyby-results" (Option.is_none !cache);
      disable "flyby-approach" false;
      List.iter (fun side ->
        render_pass side (pass side);
        let current = Flyby.read run.track side ~frame:run.index in
        let value get = Option.fold ~none:"—" ~some:(fun reading -> speed (km_s (get reading))) current in
        set (id side "live-sun") (value (fun reading -> reading.sun_speed));
        set (id side "live-giant") (value (fun reading -> reading.giant_speed))) Flyby.sides
    | _ ->
      cache := None;
      hide "flyby-start-hint" false;
      hide "flyby-results" true;
      disable "flyby-approach" true
