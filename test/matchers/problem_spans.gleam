//// A matcher that reads the spans off a list of problems.

import dream_quality.{type Problem}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import glance
import gleam/list

/// Pass on the span of each problem, in order.
///
/// ## Example
///
/// ```gleam
/// problems
/// |> should
/// |> problem_spans()
/// |> be_equal([glance.Span(start: 61, end: 96)])
/// |> or_fail_with("Expected the inner case's span")
/// ```
pub fn problem_spans(
  result: MatchResult(List(Problem)),
) -> MatchResult(List(glance.Span)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(problems) ->
      MatchOk(list.map(problems, fn(problem) { problem.span }))
  }
}
