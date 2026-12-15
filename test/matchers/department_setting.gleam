//// A matcher that reads one department's setting out of a parsed config.

import dream_standards/internal/config.{type RuleSetting}
import dream_test/types.{
  type MatchResult, AssertionFailure, CustomMatcherFailure, MatchFailed, MatchOk,
}
import gleam/dict
import gleam/option.{Some}

/// Pass on the setting the config gives the named department. A department
/// with no setting fails the chain.
///
/// ## Example
///
/// ```gleam
/// source
/// |> should
/// |> parse_config()
/// |> department_setting("Lint")
/// |> be_equal(RuleSetting(severity: Some(severity.Error), exclude: []))
/// |> or_fail_with("Expected the Lint setting")
/// ```
pub fn department_setting(
  result: MatchResult(config.Config),
  name: String,
) -> MatchResult(RuleSetting) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(cfg) -> setting_of(cfg.departments, name)
  }
}

fn setting_of(
  settings: dict.Dict(String, RuleSetting),
  name: String,
) -> MatchResult(RuleSetting) {
  case dict.get(settings, name) {
    Ok(setting) -> MatchOk(setting)
    Error(Nil) ->
      MatchFailed(AssertionFailure(
        operator: "department_setting",
        message: "",
        payload: Some(CustomMatcherFailure(
          actual: "no setting for department " <> name,
          description: "expected the department to carry a setting",
        )),
      ))
  }
}
