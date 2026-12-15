//// A matcher that reads the spans off a list of offenses.

import dream_standards.{type Offense}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import glance
import gleam/list

/// Pass on the span of each offense, in order.
///
/// ## Example
///
/// ```gleam
/// offenses
/// |> should
/// |> offense_spans()
/// |> be_equal([glance.Span(start: 61, end: 96)])
/// |> or_fail_with("Expected the inner case's span")
/// ```
pub fn offense_spans(
  result: MatchResult(List(Offense)),
) -> MatchResult(List(glance.Span)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(offenses) ->
      MatchOk(list.map(offenses, fn(offense) { offense.span }))
  }
}
