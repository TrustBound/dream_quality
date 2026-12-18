import gleam/int.{to_string}
import gleam/string.{inspect}

/// The cases of a price that cannot be read.
pub type PriceError {
  EmptyPrice
  NegativePrice
}

/// Reads a price from its text.
pub fn read_price(text: String) -> Result(Int, PriceError) {
  case text {
    "" -> Error(EmptyPrice)
    "-" <> _ -> Error(NegativePrice)
    _ -> Ok(1)
  }
}

/// Flagged: the user reads the Gleam value EmptyPrice.
pub fn describe_price(text: String) -> String {
  case read_price(text) {
    Ok(price) -> "The price is " <> to_string(price)
    Error(reason) -> "No price: " <> inspect(reason)
  }
}

/// Passes: each case has its own words.
pub fn tell_price(text: String) -> String {
  case read_price(text) {
    Ok(price) -> "The price is " <> to_string(price)
    Error(EmptyPrice) -> "No price: the text is empty"
    Error(NegativePrice) -> "No price: it is below zero"
  }
}
