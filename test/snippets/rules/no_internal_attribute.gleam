import gleam/int

/// Flagged: it builds and reads no opaque type of shop/cart, and no other
/// code of shop/cart uses it.
@internal
pub fn format_price(cents: Int) -> String {
  int.to_string(cents)
}
