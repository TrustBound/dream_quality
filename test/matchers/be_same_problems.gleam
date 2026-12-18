//// A matcher that compares the problems of the test kit with the problems
//// of the command, and fails when there is nothing to compare.

import dream_quality.{type Problem}
import dream_quality/sample.{type SampleError, format_problems}
import dream_test/types.{
  type MatchResult, AssertionFailure, CustomMatcherFailure, EqualityFailure,
  MatchFailed, MatchOk,
}
import gleam/option.{Some}
import gleam/string.{inspect}

/// Pass when the kit gave the same problems as `expected`, and at least
/// one. A case with no problem proves nothing about the two paths.
///
/// ## Example
///
/// ```gleam
/// run_kit_problems(files, rule:)
/// |> should
/// |> be_same_problems(run_command_problems("parity-x", files:, rule:))
/// |> or_fail_with("Expected the problems of the command")
/// ```
pub fn be_same_problems(
  result: MatchResult(Result(List(Problem), SampleError)),
  expected: List(Problem),
) -> MatchResult(List(Problem)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(Ok([])) -> fail_with("the kit gave no problem to compare")
    MatchOk(Ok(problems)) -> compare_problems(problems, expected)
    MatchOk(Error(error)) ->
      fail_with("the kit did not run: " <> inspect(error))
  }
}

fn compare_problems(
  problems: List(Problem),
  expected: List(Problem),
) -> MatchResult(List(Problem)) {
  case problems == expected {
    True -> MatchOk(problems)
    False ->
      MatchFailed(AssertionFailure(
        operator: "be_same_problems",
        message: "",
        payload: Some(EqualityFailure(
          actual: format_problems(problems),
          expected: format_problems(expected),
        )),
      ))
  }
}

fn fail_with(description: String) -> MatchResult(List(Problem)) {
  MatchFailed(AssertionFailure(
    operator: "be_same_problems",
    message: "",
    payload: Some(CustomMatcherFailure(actual: "nothing", description:)),
  ))
}
