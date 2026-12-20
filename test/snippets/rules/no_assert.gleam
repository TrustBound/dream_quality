/// Flagged: a negative amount crashes the program.
pub fn add_stock(stock: Int, amount: Int) -> Int {
  assert amount >= 0
  stock + amount
}

/// Passes: the caller gets the failure.
pub fn add_stock_or_fail(stock: Int, amount: Int) -> Result(Int, Nil) {
  case amount >= 0 {
    True -> Ok(stock + amount)
    False -> Error(Nil)
  }
}
