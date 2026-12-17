import gleam/list

pub fn get_total(price: Int) -> Int {
  add_tax(price, 20)
}

pub fn count_items(items: List(String)) -> Int {
  list.fold(items, 0, add_one)
}

/// Flagged: each use of add_tax is a call, so no call needs `_rate`.
fn add_tax(price: Int, _rate: Int) -> Int {
  price + price / 5
}

/// Passes: `list.fold` needs a function with two parameters.
fn add_one(count: Int, _item: String) -> Int {
  count + 1
}
