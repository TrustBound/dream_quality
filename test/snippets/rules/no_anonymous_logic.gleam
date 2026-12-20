import gleam/int
import gleam/list

/// Flagged: the step has no name, and no test can call it.
pub fn format_ids(ids: List(Int)) -> List(String) {
  list.map(ids, fn(id) { "#" <> int.to_string(id) })
}

/// Flagged: the body makes two calls, one inside the other.
pub fn format_sizes(ids: List(Int)) -> List(String) {
  list.map(ids, fn(id) { format_id(int.absolute_value(id)) })
}

/// Passes: the step has a name.
pub fn format_ids_named(ids: List(Int)) -> List(String) {
  list.map(ids, format_id)
}

/// Passes: the body is one call, as for a process that starts later.
pub fn format_later(id: Int) -> fn() -> String {
  fn() { format_id(id) }
}

fn format_id(id: Int) -> String {
  "#" <> int.to_string(id)
}
