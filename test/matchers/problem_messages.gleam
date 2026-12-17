//// A matcher that reads the messages off a list of problems.

import dream_quality.{type Problem}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/list

/// Pass on the message of each problem, in order.
///
/// ## Example
///
/// ```gleam
/// problems
/// |> should
/// |> problem_messages()
/// |> be_equal(["case nested inside case, factor it into a helper"])
/// |> or_fail_with("Expected the standard message")
/// ```
pub fn problem_messages(
  result: MatchResult(List(Problem)),
) -> MatchResult(List(String)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(problems) ->
      MatchOk(list.map(problems, fn(problem) { problem.message }))
  }
}
