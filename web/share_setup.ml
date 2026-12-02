open Js_of_ocaml
open Orbit
open Browser

let fragment = "#setup-v1="
let max_token = 8000
let window = Dom_html.window

let link_payload json =
  if String.length json > max_token * 3 / 4 then None
  else
    let encoded = Js.to_bytestring (window##btoa (Js.bytestring json)) in
    let padding = Option.value (String.index_opt encoded '=') ~default:(String.length encoded) in
    let encoded = String.sub encoded 0 padding |> String.map (function '+' -> '-' | '/' -> '_' | c -> c) in
    Some (Share_link.absolute (fragment ^ encoded))

let decode_payload encoded =
  let valid = function 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' -> true | _ -> false in
  if encoded = "" || String.length encoded > max_token || not (String.for_all valid encoded) then
    Error "This Orbit Lab link is invalid or too large."
  else
    let encoded = String.map (function '-' -> '+' | '_' -> '/' | c -> c) encoded in
    match (try Some (Js.to_bytestring (window##atob (Js.bytestring encoded))) with _ -> None) with
    | None -> Error "This Orbit Lab link is invalid."
    | Some json -> Shared_setup.decode json

let bind ~model ~tidal_telemetry ~restore_tidal_telemetry ~tidal_locking ~restore_tidal_locking dispatch =
  let captured : Shared_setup.t option ref = ref None in
  let download = ref None in
  let incoming = ref 0 in
  let snapshot model = Session.shared_setup ~magnetic_probe:(magnetic_probe_view ())
    ?tidal_telemetry:(tidal_telemetry model) ?tidal_locking:(tidal_locking model) model in
  let show_error message =
    set "setup-error" message;
    hide "setup-error" (message = "")
  in
  let panel visible =
    if not visible then captured := None;
    hide "setup-share-panel" (not visible);
    attribute (get "share-setup") "aria-expanded" (string_of_bool visible)
  in
  let load = function
    | Error message -> show_error message
    | Ok setup ->
      show_error "";
      panel false;
      restore_magnetic_probe setup.Shared_setup.magnetic_probe;
      restore_tidal_telemetry setup.tidal_telemetry;
      restore_tidal_locking setup;
      dispatch (Session.Load_shared setup);
      set "setup-import-status" "Setup opened."
  in
  let open_share () =
    let current : Session.t = model () in
    (match current.mode with
     | Replay replay when replay.playing -> dispatch (Session.Seek replay.index)
     | _ -> ());
    let current = model () in
    let setup = snapshot current in
    let caption =
      match setup.frame with
      | None -> "Initial conditions"
      | Some frame -> Printf.sprintf "Paused at %s · frame %d" (time current (Session.current current).time) frame
    in
    set "setup-share-time" caption;
    set "setup-share-status" "";
    let href = link_payload (Shared_setup.encode ~compact:true setup) in
    hide "setup-share-link" (Option.is_none href);
    hide "setup-share-limit" (Option.is_some href);
    set_input "setup-url" (Option.value href ~default:"");
    let json = Shared_setup.encode ~compact:false setup in
    let blob = File.blob_from_string ~contentType:"application/json;charset=utf-8" json in
    let urls = window##._URL in
    Option.iter (fun old -> urls##revokeObjectURL old) !download;
    let url = urls##createObjectURL blob in
    download := Some url;
    attribute (get "setup-download") "href" (Js.to_string url);
    captured := Some setup;
    panel true
  in
  let read_file file =
    incr incoming;
    let request = !incoming in
    set "setup-import-status" "";
    if file##.size > Shared_setup.max_bytes then show_error "Setup files must be 512 KiB or smaller."
    else (
      show_error "";
      let reader = new%js File.fileReader in
      reader##.onload := Dom.handler (fun _ ->
        if request = !incoming then (
          match Js.Opt.to_option (File.CoerceTo.string reader##.result) with
          | Some text -> load (Shared_setup.decode (Js.to_string text))
          | None -> show_error "Could not read this setup file.");
        Js._true);
      reader##.onerror := Dom.handler (fun _ ->
        if request = !incoming then show_error "Could not read this setup file.";
        Js._true);
      reader##readAsText file)
  in
  let read_hash () =
    let hash = Js.to_string window##.location##.hash in
    if String.starts_with ~prefix:fragment hash then (
      incr incoming;
      set "setup-import-status" "";
      load (decode_payload (String.sub hash (String.length fragment) (String.length hash - String.length fragment))))
  in
  click "share-setup" (fun () -> if Option.is_some !captured then panel false else open_share ());
  click "setup-copy" (Share_link.copy ~input_id:"setup-url" ~panel_id:"setup-share-panel" ~status_id:"setup-share-status");
  let file = input "setup-file" in
  click "open-setup" (fun () -> file##click);
  on file Dom_html.Event.change (fun _ ->
    let selected = Js.Opt.bind file##.files (fun files -> files##item 0) in
    file##.value := string "";
    Js.Opt.iter selected read_file);
  on window Dom_html.Event.hashchange (fun _ -> read_hash ());
  read_hash ();
  fun model ->
    Option.iter (fun (previous : Shared_setup.t) ->
      let current = snapshot model in
      if previous.preset <> current.preset || previous.system != current.system
         || previous.collision <> current.collision || previous.maneuvers <> current.maneuvers || previous.selected <> current.selected
         || previous.frame <> current.frame || previous.rotation <> current.rotation
         || previous.magnetic_probe <> current.magnetic_probe
         || previous.tidal_telemetry <> current.tidal_telemetry
         || previous.tidal_locking <> current.tidal_locking then panel false)
      !captured
