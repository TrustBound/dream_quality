//// A matcher that checks the exit code of a CLI outcome, and shows what
//// the run printed when the code is another.

import dream_test/types.{
  type MatchResult, AssertionFailure, EqualityFailure, MatchFailed, MatchOk,
}
import fixtures/commands.{type Printed}
import gleam/int.{to_string}
import gleam/option.{Some}

/// Pass when the run ended with the exit code. Otherwise the failure shows
/// the exit code, the output and the errors of the run, so that a stop
/// names its cause.
///
/// ## Example
///
/// ```gleam
/// ["check", "--base=origin/main", "--branch=fix/cart"]
/// |> should
/// |> run_cli_in(OurStandards)
/// |> exit_with_code(0)
/// |> or_fail_with("Expected the tool's own code and commits to pass")
/// ```
pub fn exit_with_code(
  result: MatchResult(Printed),
  expected: Int,
) -> MatchResult(Printed) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(printed) -> compare_exit_code(printed, expected)
  }
}

fn compare_exit_code(printed: Printed, expected: Int) -> MatchResult(Printed) {
  case printed.exit_code == expected {
    True -> MatchOk(printed)
    False ->
      MatchFailed(AssertionFailure(
        operator: "exit_with_code",
        message: "",
        payload: Some(EqualityFailure(
          actual: format_printed(printed),
          expected: "exit code " <> to_string(expected),
        )),
      ))
  }
}

fn format_printed(printed: Printed) -> String {
  "exit code "
  <> to_string(printed.exit_code)
  <> "\noutput:\n"
  <> printed.output
  <> "\nerrors:\n"
  <> printed.errors
}
