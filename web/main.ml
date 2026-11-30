open Js_of_ocaml
open Orbit

let () =
  let model = ref (Session.make Scenario.Solar) in
  let dispatch action =
    let next = Session.update !model action in
    if next != !model then (
      model := next;
      Browser.render next)
  in
  Browser.bind ~model:(fun () -> !model) dispatch;
  Browser.render !model;
  ignore (Dom_html.window##setInterval (Js.wrap_callback (fun () -> dispatch Session.Tick)) (Js.number_of_float 33.))
