let parse search =
  let start = if String.starts_with ~prefix:"?" search then 1 else 0 in
  let query = String.sub search start (String.length search - start) in
  String.split_on_char '&' query
  |> List.filter_map (fun entry ->
    match String.split_on_char '=' entry with [ key; value ] -> Some (key, value) | _ -> None)
