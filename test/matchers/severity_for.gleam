//// A matcher that resolves a rule's severity through the config's settings:
//// the rule's own setting wins, then the department's, then the default.

import dream_standards/internal/config
import dream_standards/severity.{type Severity}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Resolve the severity the config gives the named rule, with `default` as
/// the rule's own fallback when nothing in the config overrides it.
///
/// ## Example
///
/// ```gleam
/// "[standards.Lint]\nseverity = \"error\"\n"
/// |> should
/// |> parse_config()
/// |> severity_for("Lint.NoNestedCase", severity.Warn)
/// |> be_equal(severity.Error)
/// |> or_fail_with("Expected the department severity to apply")
/// ```
pub fn severity_for(
  result: MatchResult(config.Config),
  rule: String,
  default: Severity,
) -> MatchResult(Severity) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(cfg) -> MatchOk(config.severity_for(cfg, rule, default))
  }
}
