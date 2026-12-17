import gleam/option.{type Option, None, Some}

/// Flagged: each place sets both fields, or neither.
pub opaque type Order {
  Order(id: Int, paid_on: Option(String), receipt: Option(String))
}

pub fn create_open(id: Int) -> Order {
  Order(id: id, paid_on: None, receipt: None)
}

pub fn create_paid(id: Int, day: String, receipt: String) -> Order {
  Order(id: id, paid_on: Some(day), receipt: Some(receipt))
}

/// Passes: one `Option` holds both values.
pub opaque type Sale {
  Sale(id: Int, payment: Option(Payment))
}

pub type Payment {
  Payment(day: String, receipt: String)
}

pub fn create_sale(id: Int, payment: Option(Payment)) -> Sale {
  Sale(id: id, payment: payment)
}
