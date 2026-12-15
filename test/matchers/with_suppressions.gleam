//// A matcher that runs a rule set over a module snapshot and applies the
//// file's nolint suppressions, the way lint_file does for one file.

import dream_standards.{type ModuleSnapshot, type Offense, type Rule}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Run `rules` over the snapshot, then apply the file's nolint suppressions
/// against the same rule set: a suppression for a rule that ran is honest,
/// one for a rule that did not run is inert. The chain goes on with the
/// surviving offenses.
///
/// ## Example
///
/// ```gleam
/// snapshots.snapshot_from_lines(lines)
/// |> should
/// |> with_suppressions(dream_standards.default_rules())
/// |> offense_messages()
/// |> be_equal([])
/// |> or_fail_with("Expected the suppressions to hold")
/// ```
pub fn with_suppressions(
  result: MatchResult(ModuleSnapshot),
  rules: List(Rule),
) -> MatchResult(List(Offense)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(snapshot) ->
      MatchOk(dream_standards.apply_suppressions(
        snapshot.source,
        snapshot.path,
        dream_standards.run_rules(rules, snapshot),
        rules,
      ))
  }
}
