/// Flagged with `max_file_lines(max_lines: 12)`: the file has 20 lines.
pub fn get_price(cents: Int) -> Int {
  cents / 100
}

pub fn get_tax(cents: Int) -> Int {
  cents / 5
}

/// This part has its own job: it could be a module of its own.
pub fn format_receipt(total: Int) -> String {
  "Total: " <> format_cents(total)
}

fn format_cents(cents: Int) -> String {
  case cents {
    0 -> "free"
    _ -> "some"
  }
}
