//// A matcher step: runs the standards with `run_standards`, and gives the
//// text of the terminal reporter and the exit code.

import dream_quality/standards.{type Standards}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/commands.{type Printed}
import fixtures/standards_runs.{run_with_terminal}

/// Run the standards. The chain goes on with the text of the terminal
/// reporter and the exit code.
///
/// ## Example
///
/// ```gleam
/// create_standards_with([no_nested_case(max_depth: 1)])
/// |> set_root(root)
/// |> should
/// |> run_terminal()
/// |> output()
/// |> be_equal("No problems.")
/// |> or_fail_with("Expected no problem")
/// ```
pub fn run_terminal(result: MatchResult(Standards)) -> MatchResult(Printed) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(standards) -> MatchOk(run_with_terminal(standards))
  }
}
