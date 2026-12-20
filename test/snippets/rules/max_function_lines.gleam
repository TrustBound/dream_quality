/// Flagged with `max_function_lines(max_lines: 5)`: it has 6 lines.
pub fn get_total(price: Int, count: Int) -> Int {
  let subtotal = price * count
  let tax = subtotal / 5
  let shipping = 4
  subtotal + tax + shipping
}

/// Passes: one step has a function of its own.
pub fn get_total_in_steps(price: Int, count: Int) -> Int {
  let subtotal = price * count
  subtotal + get_extras(subtotal)
}

fn get_extras(subtotal: Int) -> Int {
  subtotal / 5 + 4
}
