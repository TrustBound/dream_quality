//// A matcher that reads the rule names off a list of problems.

import dream_quality.{type Problem}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/list

/// Pass on the rule of each problem, in order.
///
/// ## Example
///
/// ```gleam
/// problems
/// |> should
/// |> problem_rules()
/// |> be_equal(["Lint.NoNestedCase"])
/// |> or_fail_with("Expected the nested case rule")
/// ```
pub fn problem_rules(
  result: MatchResult(List(Problem)),
) -> MatchResult(List(String)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(problems) ->
      MatchOk(list.map(problems, fn(problem) { problem.rule }))
  }
}
