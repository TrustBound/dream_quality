import gleam/string

/// Flagged: an empty name crashes the program.
pub fn get_initial(name: String) -> String {
  let assert Ok(#(initial, _)) = string.pop_grapheme(name)
  initial
}

/// Passes: the caller gets the failure.
pub fn get_initial_or_fail(name: String) -> Result(String, Nil) {
  case string.pop_grapheme(name) {
    Ok(#(initial, _)) -> Ok(initial)
    Error(Nil) -> Error(Nil)
  }
}
