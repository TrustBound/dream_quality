import gleam/int

/// Flagged: a type after a function.
pub fn format_total(cart: Cart) -> String {
  int.to_string(cart.total)
}

pub type Cart {
  Cart(total: Int)
}
