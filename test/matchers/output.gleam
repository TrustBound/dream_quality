//// A matcher that reads the output off a CLI outcome.

import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/commands.{type Printed}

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
pub fn output(result: MatchResult(Printed)) -> MatchResult(String) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(outcome) -> MatchOk(outcome.output)
  }
}
