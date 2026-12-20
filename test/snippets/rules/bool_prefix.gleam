/// Flagged: the name starts with is_, and the type is an Int.
pub fn is_open(hour: Int) -> Int {
  hour
}

/// Flagged: the name starts with has_, and it writes no return type.
pub fn has_items(count: Int) {
  count > 0
}

/// Passes: the name starts with is_, and the type is Bool.
pub fn is_late(hour: Int) -> Bool {
  hour > 22
}
