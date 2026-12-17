//// A matcher step: runs the command with the rules that a test gives it.

import dream_quality.{type Rule}
import dream_quality/internal/cli/command_line.{type CliOutcome, run_with}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/rule_sets.{create_standards_with}

/// Run the command over the arguments with `rules` in place of the default
/// rules, and the default run settings. The chain goes on with the outcome.
///
/// ## Example
///
/// ```gleam
/// [root]
/// |> should
/// |> run_cli_with([tested_module()])
/// |> output()
/// |> be_equal("No problems.")
/// |> or_fail_with("Expected every module to have a test")
/// ```
pub fn run_cli_with(
  result: MatchResult(List(String)),
  rules: List(Rule),
) -> MatchResult(CliOutcome) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(arguments) ->
      MatchOk(run_with(arguments, create_standards_with(rules)))
  }
}
