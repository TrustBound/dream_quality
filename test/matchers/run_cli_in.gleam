//// A matcher step: runs the command in a new BEAM with the standards that
//// a test names.

import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/commands.{type Printed, type TestStandards, run_in_vm}

/// Run the command in a new BEAM over the arguments with `standards`. The
/// chain goes on with what it printed and its exit code.
///
/// ## Example
///
/// ```gleam
/// ["explain", "Lint.NoNestedCase"]
/// |> should
/// |> run_cli_in(RulesStandards(rules: [NoNestedCase(max_depth: 3)]))
/// |> output()
/// |> contain_string("max_depth = 3")
/// |> or_fail_with("Expected the setting of the run")
/// ```
pub fn run_cli_in(
  result: MatchResult(List(String)),
  standards: TestStandards,
) -> MatchResult(Printed) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(arguments) -> MatchOk(run_in_vm(arguments:, standards:))
  }
}
