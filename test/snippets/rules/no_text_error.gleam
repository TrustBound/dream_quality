/// Flagged: the caller can show the text, but cannot tell the cases apart.
pub fn parse_amount(text: String) -> Result(Int, String) {
  case text {
    "" -> Error("the amount is empty")
    _ -> Ok(1)
  }
}

/// The cases of an amount that cannot be read.
pub type AmountError {
  EmptyAmount
}

/// Passes: the error has a type with one constructor for each case.
pub fn read_amount(text: String) -> Result(Int, AmountError) {
  case text {
    "" -> Error(EmptyAmount)
    _ -> Ok(1)
  }
}
