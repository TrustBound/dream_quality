//// A matcher step: runs the command in a new BEAM with the core rules of
//// the tests.

import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/commands.{type Printed, CoreStandards, run_in_vm}

/// Run the command in a new BEAM over the arguments with the core rules.
/// The chain goes on with what it printed and its exit code.
///
/// ## Example
///
/// ```gleam
/// ["--help"]
/// |> should
/// |> run_cli()
/// |> exit_code()
/// |> be_equal(0)
/// |> or_fail_with("Expected the help to end the run with 0")
/// ```
pub fn run_cli(result: MatchResult(List(String))) -> MatchResult(Printed) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(arguments) ->
      MatchOk(run_in_vm(arguments:, standards: CoreStandards))
  }
}
