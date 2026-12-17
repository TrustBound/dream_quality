//// A matcher that runs a rule set over a module snapshot, the way the engine
//// runs its rules over one file.

import dream_standards.{type ModuleSnapshot, type Offense, type Rule}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Run `rules` over the snapshot and pass the offenses on. The chain goes on
/// with the offenses the rules found.
///
/// ## Example
///
/// ```gleam
/// snapshots.create_snapshot(lines)
/// |> should
/// |> lint_with([dream_standards.no_nested_case(max_depth: 1)])
/// |> offense_messages()
/// |> be_equal(["case nested inside case, factor it into a helper"])
/// |> or_fail_with("Expected the nested case")
/// ```
pub fn lint_with(
  result: MatchResult(ModuleSnapshot),
  rules: List(Rule),
) -> MatchResult(List(Offense)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(snapshot) -> MatchOk(dream_standards.run_rules(rules, snapshot))
  }
}
