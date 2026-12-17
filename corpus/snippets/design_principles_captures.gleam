//// Design principles: captures
////
//// A capture passed straight to another function is allowed. A capture that
//// a function returns hides the value that it holds, like any closure.

import gleam/list

pub type Order {
  Order(total: Int)
}

pub fn discount_orders(orders: List(Order), percent: Int) -> List(Order) {
  list.map(orders, discount_order(_, percent))
}

pub fn create_discount(percent: Int) -> fn(Order) -> Order {
  discount_order(_, percent)
}

fn discount_order(order: Order, percent: Int) -> Order {
  Order(total: order.total - order.total * percent / 100)
}
