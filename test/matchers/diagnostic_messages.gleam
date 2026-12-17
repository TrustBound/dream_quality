//// A matcher that reads the messages off a list of diagnostics.

import dream_quality/result.{type Diagnostic}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/list.{map}

/// Pass on the message of each diagnostic, in order.
///
/// ## Example
///
/// ```gleam
/// get_diagnostics(run)
/// |> should
/// |> diagnostic_messages()
/// |> be_equal(["the root of set_root holds no gleam.toml"])
/// |> or_fail_with("Expected the diagnostic of the root")
/// ```
pub fn diagnostic_messages(
  result: MatchResult(List(Diagnostic)),
) -> MatchResult(List(String)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(diagnostics) -> MatchOk(map(diagnostics, get_message))
  }
}

fn get_message(diagnostic: Diagnostic) -> String {
  diagnostic.message
}
