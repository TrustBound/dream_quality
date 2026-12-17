/// Flagged: no file test/shop/cart_test.gleam.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}
