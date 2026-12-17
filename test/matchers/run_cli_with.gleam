//// Matchers that run the command with the rules or the standards that a
//// test gives them.

import dream_standards.{type Rule}
import dream_standards/cli.{type CliOutcome}
import dream_standards/standards.{type Standards}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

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
/// |> be_equal("0 offense(s)")
/// |> or_fail_with("Expected every module to have a test")
/// ```
pub fn run_cli_with(
  result: MatchResult(List(String)),
  rules: List(Rule),
) -> MatchResult(CliOutcome) {
  run_cli_with_standards(result, standards.create_standards(rules))
}

/// Run the command over the arguments with `standards`. The chain goes on
/// with the outcome.
///
/// ## Example
///
/// ```gleam
/// [root]
/// |> should
/// |> run_cli_with_standards(
///   create_standards(default_rules()) |> set_warn_fails(True),
/// )
/// |> exit_code()
/// |> be_equal(1)
/// |> or_fail_with("Expected a warning to fail the run")
/// ```
pub fn run_cli_with_standards(
  result: MatchResult(List(String)),
  standards: Standards,
) -> MatchResult(CliOutcome) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(arguments) -> MatchOk(cli.run_with(arguments, standards))
  }
}
