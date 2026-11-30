open Js_of_ocaml

let () =
  Worker.set_onmessage (fun input ->
    let job = Solver_wire.decode input in
    while not (Solver_wire.complete job) do
      let batch = Solver_wire.pump ~budget_ms:infinity job in
      let values = Solver_wire.to_js batch.data in
      let events = Solver_wire.encode_impacts batch.impacts in
      let packet =
        object%js
          val start = batch.start
          val values = values
          val events = events
          val maneuverEvents = Solver_wire.encode_maneuver_events batch.maneuver_events
          val solverMs = Js.number_of_float batch.elapsed
        end
      in
      (* The buffer has one owner at a time. The client copies it into the replay. *)
      let post = Js.Unsafe.inject packet in
      let transfer = Js.Unsafe.inject (Js.array [| values##.buffer; events##.buffer |]) in
      ignore (Js.Unsafe.meth_call Js.Unsafe.global "postMessage" [| post; transfer |])
    done)
