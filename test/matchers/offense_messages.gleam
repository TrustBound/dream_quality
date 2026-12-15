//// A matcher that reads the messages off a list of offenses.

import dream_standards.{type Offense}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/list

/// Pass on the message of each offense, in order.
///
/// ## Example
///
/// ```gleam
/// offenses
/// |> should
/// |> offense_messages()
/// |> be_equal(["case nested inside case, factor it into a helper"])
/// |> or_fail_with("Expected the standard message")
/// ```
pub fn offense_messages(
  result: MatchResult(List(Offense)),
) -> MatchResult(List(String)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(offenses) ->
      MatchOk(list.map(offenses, fn(offense) { offense.message }))
  }
}
