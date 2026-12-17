import gleam/list

/// Flagged: the caller gets a closure that holds the percent.
pub fn create_discount(percent: Int) -> fn(Int) -> Int {
  discount(_, percent)
}

/// Passes: the capture goes straight to a function.
pub fn discount_all(prices: List(Int), percent: Int) -> List(Int) {
  list.map(prices, discount(_, percent))
}

fn discount(price: Int, percent: Int) -> Int {
  price - price * percent / 100
}
