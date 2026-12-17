pub fn get_order_total(price: Int, tax: Int) -> Int {
  price + price * tax / 100
}

/// Flagged: only the names of the parameters are different.
pub fn get_cart_total(cost: Int, rate: Int) -> Int {
  cost + cost * rate / 100
}

/// Passes: the body is different.
pub fn get_net_total(price: Int, tax: Int) -> Int {
  price - price * tax / 100
}
