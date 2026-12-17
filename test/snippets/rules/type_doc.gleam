//// The carts of a shop.

/// A cart and its prices.
pub type Cart {
  /// A cart that is not paid yet.
  Cart(prices: List(Int))
}

pub type Price =
  Int
