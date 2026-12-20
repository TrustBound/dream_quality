import dream_test/matchers.{be_equal, be_true, or_fail_with, should}
import dream_test/types.{type AssertionResult}

/// Flagged: on failure, the test shows only False.
pub fn adds() -> Result(AssertionResult, String) {
  { 1 + 1 == 2 }
  |> should
  |> be_true
  |> or_fail_with("Expected 2")
}

/// Passes: on failure, the test shows the value.
pub fn adds_with_values() -> Result(AssertionResult, String) {
  1 + 1
  |> should
  |> be_equal(2)
  |> or_fail_with("Expected 2")
}
