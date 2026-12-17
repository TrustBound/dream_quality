//// A matcher that reads the exit code off a CLI outcome.

import dream_quality/internal/cli/command_line.{type CliOutcome}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Pass on the run's process exit code.
///
/// ## Example
///
/// ```gleam
/// args
/// |> should
/// |> run_cli()
/// |> exit_code()
/// |> be_equal(2)
/// |> or_fail_with("Expected a diagnostic to exit 2")
/// ```
pub fn exit_code(result: MatchResult(CliOutcome)) -> MatchResult(Int) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(outcome) -> MatchOk(outcome.exit_code)
  }
}
