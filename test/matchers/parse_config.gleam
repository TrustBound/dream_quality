//// A matcher that parses a config source string with the strict validator.

import dream_standards/internal/config
import dream_test/types.{
  type MatchResult, AssertionFailure, CustomMatcherFailure, MatchFailed, MatchOk,
}
import gleam/option.{Some}

/// Parse the TOML source with the strict validator and pass the config on. A
/// parse error fails the chain with the error's own path and message.
///
/// ## Example
///
/// ```gleam
/// "[standards]\npaths = [\"src\"]\n"
/// |> should
/// |> parse_config()
/// |> rule_setting("Lint")
/// |> be_equal(RuleSetting(severity: Some(severity.Error), exclude: []))
/// |> or_fail_with("Expected the Lint setting")
/// ```
pub fn parse_config(result: MatchResult(String)) -> MatchResult(config.Config) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(source) -> parse(source)
  }
}

/// The parse step on its own: the config on success, the failure as a
/// failed chain step with the error's own path and message.
fn parse(source: String) -> MatchResult(config.Config) {
  case config.parse(source) {
    Ok(cfg) -> MatchOk(cfg)
    Error(cause) -> {
      let #(path, message) = config.describe(cause)
      MatchFailed(AssertionFailure(
        operator: "parse_config",
        message: "",
        payload: Some(CustomMatcherFailure(
          actual: path <> ": " <> message,
          description: "expected the config to parse",
        )),
      ))
    }
  }
}
