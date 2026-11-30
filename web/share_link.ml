open Js_of_ocaml
open Browser

let absolute suffix =
  let href = Js.to_string Dom_html.window##.location##.href in
  let base = String.split_on_char '#' href |> List.hd |> String.split_on_char '?' |> List.hd in
  base ^ suffix

let copy ~input_id ~panel_id ~status_id () =
  let field = input input_id in
  let value = field##.value in
  let current () =
    Js.to_string field##.value = Js.to_string value
    && not (Js.Opt.test ((get panel_id)##getAttribute (string "hidden")))
  in
  let manual () =
    if current () then (
      field##focus;
      field##select;
      set status_id "The link is selected. Use your device’s copy command.")
  in
  try
    let navigator = Js.Unsafe.get Dom_html.window "navigator" in
    let clipboard = Js.Unsafe.get navigator "clipboard" in
    let promise = Js.Unsafe.meth_call clipboard "writeText" [| Js.Unsafe.inject value |] in
    ignore (Js.Unsafe.meth_call promise "then"
      [| Js.Unsafe.inject (Js.wrap_callback (fun () -> if current () then set status_id "Link copied."))
       ; Js.Unsafe.inject (Js.wrap_callback (fun _ -> manual ())) |])
  with _ -> manual ()
