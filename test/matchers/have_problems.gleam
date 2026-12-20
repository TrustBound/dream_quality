//// The Dream Test matcher of the test kit. All the logic is in
//// `dream_quality/sample`; this file only turns a mismatch into a failure
//// that Dream Test can show.

import dream_quality/sample.{
  type ExpectedProblem, type SampleError, type SampleRun, OtherProblems,
  format_mismatch, format_problems, validate_problems,
}
import dream_test/types.{
  type MatchResult, AssertionFailure, CustomMatcherFailure, EqualityFailure,
  MatchFailed, MatchOk,
}
import gleam/option.{Some}

/// Pass when the rule ran and reported exactly the expected problems. An
/// empty list expects no problem.
///
/// ## Example
///
/// ```gleam
/// sample
/// |> run_rule(no_module_prefix())
/// |> should
/// |> have_problems([create_expected_problem(at: "pub fn cart_total", message:)])
/// |> or_fail_with("Expected a problem on cart_total")
/// ```
pub fn have_problems(
  result: MatchResult(Result(SampleRun, SampleError)),
  expected: List(ExpectedProblem),
) -> MatchResult(Result(SampleRun, SampleError)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(run) -> compare_problems(run, expected)
  }
}

fn compare_problems(
  run: Result(SampleRun, SampleError),
  expected: List(ExpectedProblem),
) -> MatchResult(Result(SampleRun, SampleError)) {
  case validate_problems(run, expected) {
    Ok(Nil) -> MatchOk(run)
    Error(OtherProblems(expected:, reported:)) ->
      MatchFailed(AssertionFailure(
        operator: "have_problems",
        message: "",
        payload: Some(EqualityFailure(
          actual: format_problems(reported),
          expected: format_problems(expected),
        )),
      ))
    Error(mismatch) ->
      MatchFailed(AssertionFailure(
        operator: "have_problems",
        message: "",
        payload: Some(CustomMatcherFailure(
          actual: "nothing was compared",
          description: format_mismatch(mismatch),
        )),
      ))
  }
}
