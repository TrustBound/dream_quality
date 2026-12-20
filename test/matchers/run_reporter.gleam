//// A matcher step: runs the standards with `run_standards`, and gives the
//// text of a reporter and the exit code.

import dream_quality/reporter.{type Reporter}
import dream_quality/standards.{type Standards}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/commands.{type Printed}
import fixtures/standards_runs.{run_with_reporter}

/// Run the standards. The chain goes on with the text of `reporter` and
/// the exit code.
///
/// ## Example
///
/// ```gleam
/// create_standards_with([no_nested_case(max_depth: 1)])
/// |> set_root(root)
/// |> should
/// |> run_reporter(create_agent_reporter())
/// |> output()
/// |> be_equal("Result: no problems, exit code 0.")
/// |> or_fail_with("Expected the agent report")
/// ```
pub fn run_reporter(
  result: MatchResult(Standards),
  reporter: Reporter,
) -> MatchResult(Printed) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(standards) -> MatchOk(run_with_reporter(standards, reporter))
  }
}
