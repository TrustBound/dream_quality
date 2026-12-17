//// A matcher step: runs the command with the standards that a test gives
//// it.

import dream_quality/internal/cli/command_line.{type CliOutcome, run_with}
import dream_quality/standards.{type Standards}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// Run the command over the arguments with `standards`. The chain goes on
/// with the outcome.
///
/// ## Example
///
/// ```gleam
/// [root]
/// |> should
/// |> run_cli_with_standards(
///   create_standards_with(get_core_rules()) |> set_warn_fails(True),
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
    MatchOk(arguments) -> MatchOk(run_with(arguments, standards))
  }
}
