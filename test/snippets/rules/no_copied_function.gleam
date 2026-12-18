import gleam/int
import gleam/list
import gleam/option.{type Option, None}
import gleam/string

pub type Item {
  Item(price: Int, count: Int)
}

pub type Bill {
  Bill(subtotal: Int, tax: Int, paid: Int)
}

pub type Receipt {
  Receipt(total: Int, paid: Bool)
}

pub type NameError {
  BadName
}

pub type User {
  User(name: String)
}

pub type Cart {
  Cart(items: List(Item), coupon: Option(String))
}

pub type Order {
  Order(name: String, street: String, city: String, zip: String)
}

pub fn get_line_total(item: Item) -> Int {
  item.price * item.count
}

/// Reported: the same sum with tax, in two places.
pub fn get_cart_total(items: List(Item), tax: Int) -> Int {
  let subtotal = int.sum(list.map(items, get_line_total))
  subtotal + subtotal * tax / 100
}

pub fn get_order_total(lines: List(Item), rate: Int) -> Int {
  let subtotal = int.sum(list.map(lines, get_line_total))
  subtotal + subtotal * rate / 100
}

/// Reported: the same check of a name, in two places.
pub fn check_user_name(name: String) -> Result(String, NameError) {
  case string.length(name) > 0 && string.length(name) <= 64 {
    True -> Ok(name)
    False -> Error(BadName)
  }
}

pub fn check_shop_name(title: String) -> Result(String, NameError) {
  case string.length(title) > 0 && string.length(title) <= 64 {
    True -> Ok(title)
    False -> Error(BadName)
  }
}

/// Reported: the same receipt, in two places.
pub fn create_receipt(bill: Bill) -> Receipt {
  let total = bill.subtotal + bill.tax
  Receipt(total:, paid: bill.paid >= total)
}

pub fn create_store_receipt(sale: Bill) -> Receipt {
  let total = sale.subtotal + sale.tax
  Receipt(total:, paid: sale.paid >= total)
}

/// Left: two limits that are 10 today, and can change apart.
pub fn get_default_timeout() -> Int {
  10
}

pub fn get_default_retries() -> Int {
  10
}

/// Left: the name to show and the key to sort by are the same today.
pub fn get_display_name(user: User) -> String {
  user.name
}

pub fn get_sort_key(user: User) -> String {
  user.name
}

/// Left: an empty cart, written in two places.
pub fn create_cart() -> Cart {
  Cart(items: [], coupon: None)
}

pub fn create_empty_cart() -> Cart {
  Cart(items: [], coupon: None)
}

/// Reported, but two facts: the label of a parcel and the heading of an
/// invoice are the same today, and the rule cannot know that they can
/// change apart.
pub fn get_shipping_label(order: Order) -> String {
  string.join([order.name, order.street, order.city, order.zip], ", ")
}

pub fn get_invoice_heading(order: Order) -> String {
  string.join([order.name, order.street, order.city, order.zip], ", ")
}
