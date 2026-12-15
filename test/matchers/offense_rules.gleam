//// A matcher that reads the rule names off a list of offenses.

import dream_standards.{type Offense}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/list

/// Pass on the rule of each offense, in order.
///
/// ## Example
///
/// ```gleam
/// offenses
/// |> should
/// |> offense_rules()
/// |> be_equal(["Lint.NoNestedCase"])
/// |> or_fail_with("Expected the nested case rule")
/// ```
pub fn offense_rules(
  result: MatchResult(List(Offense)),
) -> MatchResult(List(String)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(offenses) ->
      MatchOk(list.map(offenses, fn(offense) { offense.rule }))
  }
}
