//// A matcher that runs the CLI over the command line's arguments.

import dream_standards/cli.{type CliOutcome}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Run the CLI over the arguments and pass the outcome on: the exit code and
/// the output, exactly as the process would produce them.
///
/// ## Example
///
/// ```gleam
/// ["fixtures/cli/clean.gleam"]
/// |> should
/// |> run_cli()
/// |> exit_code()
/// |> be_equal(0)
/// |> or_fail_with("Expected a clean run to exit 0")
/// ```
pub fn run_cli(result: MatchResult(List(String))) -> MatchResult(CliOutcome) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(args) -> MatchOk(cli.run(args))
  }
}
