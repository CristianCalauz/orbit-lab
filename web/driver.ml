open Js_of_ocaml
open Orbit

let record_metrics ~path ~solver_ms (timeline : Scenario.timeline) track =
  let simulated_days_per_second =
    if solver_ms > 0. then timeline.duration *. 365.25 *. 1000. /. solver_ms else 0.
  in
  let detail =
    object%js
      val path = Js.string path
      val solverMs = Js.number_of_float solver_ms
      val simulatedDaysPerSecond = Js.number_of_float simulated_days_per_second
      val replayBytes = Replay.bytes track
    end
  in
  let options = object%js val detail = detail end in
  ignore (Js.Unsafe.meth_call Solver_wire.performance "mark"
    [| Js.Unsafe.inject (Js.string "orbit:solver-complete"); Js.Unsafe.inject options |])

let start ~collision ~timeline ~initial ~track ~receive ~failed =
  let cancelled = ref false in
  let stop_work = ref (fun () -> ()) in
  let stop () =
    cancelled := true;
    !stop_work ()
  in
  let deliver path (start, chunk, impacts, elapsed) =
    if not !cancelled then (
      let previous = Replay.available track in
      receive start chunk impacts;
      if Replay.available track = previous then (stop (); failed ())
      else if Replay.complete track then (
        (try record_metrics ~path ~solver_ms:elapsed timeline track with _ -> ());
        stop ()))
  in
  let fallback () =
    let job = lazy (Solver_wire.create ~collision timeline initial) in
    let pending = ref None in
    let rec tick () =
      pending := None;
      if not !cancelled then
        try
          let job = Lazy.force job in
          deliver "cooperative" (Solver_wire.pump ~budget_ms:8. job);
          if not (Solver_wire.complete job) then schedule ()
        with _ -> stop (); failed ()
    and schedule () =
      pending := Some (Dom_html.window##setTimeout (Js.wrap_callback tick) (Js.number_of_float 0.))
    in
    stop_work := (fun () -> Option.iter (fun id -> Dom_html.window##clearTimeout id) !pending);
    schedule ()
  in
  if Js.to_string Dom_html.window##.location##.protocol = "file:" then fallback ()
  else (
    try
      let worker = Worker.create "orbit-worker.js" in
      let active = ref true in
      let terminate () = active := false; worker##terminate in
      stop_work := terminate;
      worker##.onmessage := Dom.handler (fun event ->
        (if !active then try
           let packet = event##.data in
           let values = Solver_wire.from_js packet##.values in
           let impacts = Solver_wire.decode_impacts packet##.events in
           deliver "worker" (packet##.start, values, impacts, Js.float_of_number packet##.solverMs)
         with _ -> stop (); failed ());
        Js._true);
      worker##.onerror := Dom.handler (fun _ ->
        if !active && not !cancelled then (
          terminate ();
          if Replay.available track = 0 then fallback ()
          else (stop (); failed ()));
        Js._false);
      worker##postMessage (Solver_wire.encode ~collision timeline initial)
    with _ -> !stop_work (); fallback ());
  stop
