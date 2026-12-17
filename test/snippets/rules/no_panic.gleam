import gleam/int

/// Flagged: a text that is not a number stops the program.
pub fn parse_age(text: String) -> Int {
  case int.parse(text) {
    Ok(age) -> age
    Error(Nil) -> panic as "not a number"
  }
}

/// Passes: the caller gets the failure and decides what to do.
pub fn parse_age_or_fail(text: String) -> Result(Int, Nil) {
  int.parse(text)
}
