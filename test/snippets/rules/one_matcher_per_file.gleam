import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// The first item of a list.
pub fn extract_first(result: MatchResult(List(Int))) -> MatchResult(Int) {
  case result {
    MatchOk([first, ..]) -> MatchOk(first)
    MatchOk([]) -> MatchOk(0)
    MatchFailed(failure) -> MatchFailed(failure)
  }
}

/// Flagged: a second matcher in the file.
pub fn extract_second(result: MatchResult(List(Int))) -> MatchResult(Int) {
  case result {
    MatchOk([_, second, ..]) -> MatchOk(second)
    MatchOk(_) -> MatchOk(0)
    MatchFailed(failure) -> MatchFailed(failure)
  }
}
