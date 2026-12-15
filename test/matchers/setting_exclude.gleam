//// A matcher that reads a rule's exclude globs out of a parsed config: the
//// rule's own excludes first, then the department's, and none when neither
//// carries any.

import dream_standards/internal/config
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Pass on the exclude globs the config gives the named rule: its own
/// excludes, or the department's when it carries none, or an empty list.
///
/// ## Example
///
/// ```gleam
/// source
/// |> should
/// |> parse_config()
/// |> setting_exclude("Lint.NoErrorDiscard")
/// |> be_equal(["src/rule/**"])
/// |> or_fail_with("Expected the rule exclude")
/// ```
pub fn setting_exclude(
  result: MatchResult(config.Config),
  name: String,
) -> MatchResult(List(String)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(cfg) -> MatchOk(config.setting_exclude(cfg, name))
  }
}
