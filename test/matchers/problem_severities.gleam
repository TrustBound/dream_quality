//// A matcher that reads the severities off a list of problems.

import dream_quality.{type Problem}
import dream_quality/severity.{type Severity}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/list.{map}

/// Pass on the severity of each problem, in order.
///
/// ## Example
///
/// ```gleam
/// problems
/// |> should
/// |> problem_severities()
/// |> be_equal([Warn])
/// |> or_fail_with("Expected a warning")
/// ```
pub fn problem_severities(
  result: MatchResult(List(Problem)),
) -> MatchResult(List(Severity)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(problems) -> MatchOk(map(problems, get_severity))
  }
}

fn get_severity(problem: Problem) -> Severity {
  problem.severity
}
