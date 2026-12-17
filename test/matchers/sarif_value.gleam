//// A matcher that reads a SARIF log as a value, so that two logs with the
//// same content are equal however their text is laid out.

import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/golden_files.{parse_sarif}
import gleam/dynamic.{type Dynamic}

/// Pass on the log as a value, with each time of a rule as 0, because a
/// time is not the same in two runs.
///
/// ## Example
///
/// ```gleam
/// ["--reporter=sarif", "fixtures/cli/clean.gleam"]
/// |> should
/// |> run_cli()
/// |> output()
/// |> sarif_value()
/// |> be_equal(read_golden_sarif("clean"))
/// |> or_fail_with("Expected the log in test/golden/clean.sarif")
/// ```
pub fn sarif_value(result: MatchResult(String)) -> MatchResult(Dynamic) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(text) -> MatchOk(parse_sarif(text))
  }
}
