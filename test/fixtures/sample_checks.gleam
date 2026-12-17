//// Expected problems and the text of a mismatch, for the tests of the
//// test kit.

import dream_quality.{type Problem}

import dream_quality/sample.{
  type ExpectedProblem, type SampleError, type SampleRun,
  create_expected_problem, format_mismatch, validate_problems,
}
import dream_test/types.{AssertionFailure, MatchFailed, MatchOk}
import gleam/list.{map}
import gleam/result.{map_error}

/// The message of `Naming.NoModulePrefix` for the module `cart`.
pub const cart_message =
  "the function name starts with the module name cart: remove it, or name the module after its subject"

/// The problem of `Naming.NoModulePrefix` for `cart_` at the text `at`.
pub fn expect_cart(at: String) -> ExpectedProblem {
  create_expected_problem(at:, message: cart_message)
}

/// The text of the mismatch between the run and the expected problems, or Nil
/// when they match.
pub fn get_mismatch_text(
  run: Result(SampleRun, SampleError),
  expected: List(ExpectedProblem),
) -> Result(Nil, String) {
  validate_problems(run, expected) |> map_error(format_mismatch)
}

/// The name of the rule of each problem.
pub fn get_rules(problems: List(Problem)) -> List(String) {
  map(problems, get_rule)
}

/// The name of the rule of the problem.
pub fn get_rule(problem: Problem) -> String {
  problem.rule
}

/// The payload of a failed match, or Nil for a match that passed.
pub fn get_failure_payload(matched) {
  case matched {
    MatchFailed(AssertionFailure(payload:, ..)) -> Ok(payload)
    MatchOk(_) -> Error(Nil)
  }
}
