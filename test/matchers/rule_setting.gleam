//// A matcher that reads one rule's setting out of a parsed config.

import dream_standards/internal/config.{type RuleSetting}
import dream_test/types.{
  type MatchResult, AssertionFailure, CustomMatcherFailure, MatchFailed, MatchOk,
}
import gleam/dict
import gleam/option.{Some}

/// Pass on the setting the config gives the named rule. A rule with no
/// setting fails the chain.
///
/// ## Example
///
/// ```gleam
/// source
/// |> should
/// |> parse_config()
/// |> rule_setting("Lint.NoNestedCase")
/// |> be_equal(RuleSetting(severity: Some(severity.Warn), exclude: []))
/// |> or_fail_with("Expected the rule to be a warning")
/// ```
pub fn rule_setting(
  result: MatchResult(config.Config),
  name: String,
) -> MatchResult(RuleSetting) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(cfg) -> setting_of(cfg.rules, name, "rule")
  }
}

fn setting_of(
  settings: dict.Dict(String, RuleSetting),
  name: String,
  kind: String,
) -> MatchResult(RuleSetting) {
  case dict.get(settings, name) {
    Ok(setting) -> MatchOk(setting)
    Error(Nil) ->
      MatchFailed(AssertionFailure(
        operator: "rule_setting",
        message: "",
        payload: Some(CustomMatcherFailure(
          actual: "no setting for " <> kind <> " " <> name,
          description: "expected the " <> kind <> " to carry a setting",
        )),
      ))
  }
}
