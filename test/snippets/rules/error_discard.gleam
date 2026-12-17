import gleam/io

/// Flagged: the failure is dropped, and nobody learns why.
pub fn handle_save_result(result: Result(Nil, String)) -> Nil {
  case result {
    Ok(Nil) -> Nil
    Error(_) -> Nil
  }
}

/// Passes: the reason is bound and reported.
pub fn handle_save_result_and_report(result: Result(Nil, String)) -> Nil {
  case result {
    Ok(Nil) -> Nil
    Error(reason) -> io.println_error(reason)
  }
}
