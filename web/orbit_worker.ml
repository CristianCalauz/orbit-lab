open Js_of_ocaml

let () =
  Worker.set_onmessage (fun input ->
    let job = Solver_wire.decode input in
    while not (Solver_wire.complete job) do
      let start, data, impacts, elapsed = Solver_wire.pump ~budget_ms:infinity job in
      let values = Solver_wire.to_js data in
      let events = Solver_wire.encode_impacts impacts in
      let packet =
        object%js
          val start = start
          val values = values
          val events = events
          val solverMs = Js.number_of_float elapsed
        end
      in
      (* The buffer has one owner at a time. The client copies it into the replay. *)
      let post = Js.Unsafe.inject packet in
      let transfer = Js.Unsafe.inject (Js.array [| values##.buffer; events##.buffer |]) in
      ignore (Js.Unsafe.meth_call Js.Unsafe.global "postMessage" [| post; transfer |])
    done)
