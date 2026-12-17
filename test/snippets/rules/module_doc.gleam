/// Gets the total of a cart.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}
