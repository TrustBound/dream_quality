/// Flagged: the caller gets a function, and calls it again for the price.
pub fn add_tax(rate: Int) -> fn(Int) -> Int {
  fn(price) { price + price * rate / 100 }
}

/// Passes: the function takes what it needs, and gives the price.
pub fn get_taxed_price(price: Int, rate rate: Int) -> Int {
  price + price * rate / 100
}
