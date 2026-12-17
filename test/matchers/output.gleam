//// A matcher that reads the output off a CLI outcome.

import dream_quality/internal/cli/command_line.{type CliOutcome}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Pass on the run's output: the text of its reporter, exactly as the process
/// would print it.
///
/// ## Example
///
/// ```gleam
/// args
/// |> should
/// |> run_cli()
/// |> output()
/// |> contain_string("unknown option: -x")
/// |> or_fail_with("Expected the unknown option to be named")
/// ```
pub fn output(result: MatchResult(CliOutcome)) -> MatchResult(String) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(outcome) -> MatchOk(outcome.output)
  }
}
