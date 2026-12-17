//// The prices of a cart.

/// Gets the total of a cart.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}

// Flagged: a plain comment is not a doc comment.
pub fn get_count(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [_, ..rest] -> 1 + get_count(rest)
  }
}
