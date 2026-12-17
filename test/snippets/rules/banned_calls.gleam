import gleam/int
import gleam/io
import gleam/string

/// Flagged: both calls are on the list.
pub fn print_total(total: Int) -> Nil {
  io.println(string.inspect(total))
}

/// Passes: the caller gets the text, and decides where it goes.
pub fn format_total(total: Int) -> String {
  int.to_string(total)
}
