/// Flagged: a case inside a case clause.
pub fn format_reply(status: Int, body: String) -> String {
  case status {
    200 ->
      case body {
        "" -> "empty"
        _ -> body
      }
    _ -> "failed"
  }
}

/// Passes: the inner case is a helper with a name.
pub fn format_reply_with_helper(status: Int, body: String) -> String {
  case status {
    200 -> format_body(body)
    _ -> "failed"
  }
}

fn format_body(body: String) -> String {
  case body {
    "" -> "empty"
    _ -> body
  }
}
