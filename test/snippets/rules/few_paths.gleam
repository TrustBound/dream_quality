/// Flagged with `few_paths(max_paths: 3)`: it works out the days, then it
/// chooses between four texts.
pub fn format_delivery(hours: Int) -> String {
  let days = hours / 24
  case days {
    0 -> "Today"
    1 -> "Tomorrow"
    2 -> "In two days"
    _ -> "Later"
  }
}

/// Passes: it only routes, so its branches are easy to read.
pub fn format_days(days: Int) -> String {
  case days {
    0 -> "Today"
    1 -> "Tomorrow"
    2 -> "In two days"
    _ -> "Later"
  }
}

/// Passes: the work and the choice are apart.
pub fn format_delivery_in_steps(hours: Int) -> String {
  format_days(hours / 24)
}
