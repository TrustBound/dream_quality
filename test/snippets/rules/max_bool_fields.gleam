/// Flagged with `max_bool_fields(max_fields: 2)`: an order can be sent and not
/// paid.
pub type Order {
  Order(id: Int, is_paid: Bool, is_sent: Bool, is_returned: Bool)
}

/// Passes: each state has a name, and no wrong mix can exist.
pub type Shipment {
  Shipment(id: Int, state: State)
}

pub type State {
  Open
  Paid
  Sent
  Returned
}
