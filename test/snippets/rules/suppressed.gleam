/// A nolint comment on its own line covers the next line of code.
pub fn format_reply(status: Int, body: String) -> String {
  case status {
    200 ->
      // nolint:Lint.NoNestedCase -- the two cases read as one table here
      case body {
        "" -> "empty"
        _ -> body
      }
    _ -> "failed"
  }
}

/// gleam format moves a comment that follows code onto its own line above
/// that code, where it still covers the code.
pub fn get_count(result: Result(Int, String)) -> Int {
  case result {
    Ok(value) -> value
    // nolint:Lint.NoErrorReasonDiscard -- an example of a recovered default
    Error(_) -> 0
  }
}
