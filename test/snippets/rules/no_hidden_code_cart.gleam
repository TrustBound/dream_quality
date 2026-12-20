/// The total of the prices, for the page of the cart.
pub fn get_total(prices: List(Int)) -> Int {
  to_hidden(prices)
}

/// Each step of the total, hidden from the docs.
@internal
pub fn to_hidden(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + to_hidden(rest)
  }
}
