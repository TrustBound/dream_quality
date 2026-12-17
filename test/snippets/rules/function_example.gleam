//// The prices of a cart.

/// Gets the total of a cart. The comment has no Gleam block.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}
