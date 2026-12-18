import gleam/option.{type Option, None, Some}

/// Flagged: `Error(Nil)` does not say what went wrong.
pub fn find_price(name: String) -> Result(Int, Nil) {
  case name {
    "tea" -> Ok(3)
    _ -> Error(Nil)
  }
}

/// Passes: a price that is not there is not an error, so it is an Option.
pub fn get_price(name: String) -> Option(Int) {
  case name {
    "tea" -> Some(3)
    _ -> None
  }
}
