open Js_of_ocaml
open Orbit
open Browser

let window = Dom_html.window
let now = Solver_wire.now
let hidden () = Js.to_bool document##.hidden
let viewport () = window##.innerWidth, window##.innerHeight

let solver_metrics started =
  try
    let marks : Js.Unsafe.any Js.js_array Js.t =
      Js.Unsafe.meth_call Solver_wire.performance "getEntriesByName"
        [| Js.Unsafe.inject (string "orbit:solver-complete") |] in
    let mark = Js.Optdef.get (Js.array_get marks (marks##.length - 1)) (fun () -> raise Not_found) in
    let start_time = Js.float_of_number (Js.Unsafe.get mark "startTime") in
    let detail = Js.Unsafe.get mark "detail" in
    let path = Js.to_string (Js.Unsafe.get detail "path") in
    let solver_ms = Js.float_of_number (Js.Unsafe.get detail "solverMs") in
    if start_time >= started && Float.is_finite solver_ms then Some (path, solver_ms) else None
  with _ -> None

let quote value = "\"" ^ String.concat "\"\"" (String.split_on_char '"' value) ^ "\""

let bind ~model dispatch =
  let cancel_run = ref None and csv = ref None in
  hide "benchmark-panel" false;
  click "benchmark-run" (fun () ->
    if Option.is_none !cancel_run && not (hidden ()) then (
      csv := None;
      hide "benchmark-results" true;
      disable "benchmark-export" true;
      set "benchmark-status" "Preparing the large asteroid belt…";
      dispatch (Session.Load Scenario.Large_belt);
      dispatch (Session.Speed 1);
      if not (model ()).Session.trails then dispatch Session.Toggle_trails;
      let setup = model () and (width, height) = viewport () in
      let scale = Js.float_of_number window##.devicePixelRatio in
      let bodies = Array.length setup.initial.bodies in
      let started = now () in
      dispatch Session.Start;
      let click_ms = now () -. started in
      match (model ()).mode with
      | Session.Setup -> set "benchmark-status" "The replay could not start. Try again."
      | Session.Replay replay ->
        let track = replay.track in
        let pending = ref None in
        let stop ~abort message =
          Option.iter (fun request -> window##cancelAnimationFrame request) !pending;
          pending := None;
          cancel_run := None;
          disable "benchmark-run" false;
          hide "benchmark-cancel" true;
          set "benchmark-status" message;
          match (model ()).mode with
          | Session.Replay run when run.track == track ->
            if abort && not (Replay.complete track) then dispatch Session.Edit
            else if run.playing then dispatch Session.Toggle_play
          | _ -> () in
        let cancel message = stop ~abort:true message in
        cancel_run := Some cancel;
        disable "benchmark-run" true;
        hide "benchmark-cancel" false;
        let schedule inspect =
          pending := Some (window##requestAnimationFrame (Js.wrap_callback (fun stamp ->
            pending := None;
            let current = model () in
            match current.mode with
            | _ when fst (viewport ()) <> width ->
              cancel "The viewport width changed during measurement. Run the benchmark again."
            | Session.Replay run when run.track == track && run.playing && current.speed = 1
                && current.trails && current.zoom = setup.zoom && current.selected = setup.selected
                && current.followed = setup.followed && current.rotation = setup.rotation ->
              inspect (Js.float_of_number stamp) run
            | _ -> cancel "The replay changed during measurement. Run the benchmark again."))) in
        let finish first ready intervals elapsed advanced =
          let sorted = Array.of_list intervals in
          Array.sort Float.compare sorted;
          let p95 = sorted.((95 * Array.length sorted + 99) / 100 - 1) in
          let rate = float_of_int advanced *. 1000. /. elapsed in
          let path, solver_ms = match solver_metrics started with
            | Some (path, ms) -> path, Printf.sprintf "%.3f" ms
            | None -> "", "" in
          csv := Some (Printf.sprintf
            "preset,bodies,viewport_width_css_px,viewport_height_css_px,device_pixel_ratio,browser,start_click_ms,first_playback_frame_ms,replay_ready_ms,playback_frame_p95_ms,saved_frames_per_second,solver_path,solver_ms,replay_bytes\r\nlarge-belt,%d,%d,%d,%.3f,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%s,%s,%d\r\n"
            bodies width height scale (quote (Js.to_string window##.navigator##.userAgent))
            click_ms first ready p95 rate path solver_ms (Replay.bytes track));
          set "benchmark-first" (Printf.sprintf "%.1f ms" first);
          set "benchmark-ready" (Printf.sprintf "%.1f ms" ready);
          set "benchmark-p95" (Printf.sprintf "%.1f ms" p95);
          set "benchmark-rate" (Printf.sprintf "%.1f frames/s" rate);
          set "benchmark-context" (Printf.sprintf "%d bodies · %d × %d CSS px" bodies width height);
          hide "benchmark-results" false;
          disable "benchmark-export" false;
          stop ~abort:false "Benchmark complete." in
        let rec collect first ready began initial_index last_stamp intervals stamp (run : Session.replay) =
          let intervals = (stamp -. last_stamp) :: intervals in
          let elapsed = stamp -. began in
          if elapsed >= 3000. then finish first ready intervals elapsed (run.index - initial_index)
          else schedule (collect first ready began initial_index stamp intervals) in
        let rec wait first ready stamp (run : Session.replay) =
          let elapsed = now () -. started in
          let first = if Option.is_none first && run.index > 0 then Some elapsed else first in
          let ready = if Option.is_none ready && Replay.complete track then Some elapsed else ready in
          match first, ready with
          | Some first, Some ready ->
            set "benchmark-status" "Measuring three seconds of playback…";
            schedule (collect first ready stamp run.index stamp [])
          | _ when elapsed >= 60_000. -> cancel "The replay took too long to prepare. Try again."
          | _ -> schedule (wait first ready) in
        schedule (wait None None)));
  click "benchmark-cancel" (fun () ->
    Option.iter (fun cancel -> cancel "Benchmark cancelled.") !cancel_run);
  on document (Dom_html.Event.make "visibilitychange") (fun _ ->
    if hidden () then Option.iter (fun cancel ->
      cancel "The tab went into the background. Run the benchmark again with this tab visible.") !cancel_run);
  click "benchmark-export" (fun () ->
    Option.iter (download_csv ~link_id:"benchmark-download" ~filename:"orbit-lab-browser-benchmark.csv") !csv)
