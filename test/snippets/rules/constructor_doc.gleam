//// The states of an order.

/// Where an order is.
pub type State {
  /// The shop has the order, and nobody paid yet.
  Open
  Paid(on: String)
}
