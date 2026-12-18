import gleam/result.{unwrap}

/// The cases of a price that cannot be read.
pub type PriceError {
  EmptyPrice
}

/// Reads a price from its text.
pub fn read_price(text: String) -> Result(Int, PriceError) {
  case text {
    "" -> Error(EmptyPrice)
    _ -> Ok(1)
  }
}

/// Flagged: an empty price and a price of 0 look the same.
pub fn get_price_or_zero(text: String) -> Int {
  read_price(text) |> unwrap(0)
}

/// Passes: the reason goes up to the caller.
pub fn get_price(text: String) -> Result(Int, PriceError) {
  read_price(text)
}
