//// The rule Lint.NoAssert: the code has no `assert`.

import dream_quality
import dream_quality/rules/code.{no_assert}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoAssert", [
    it("reports a condition that must be true", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn check_size(size: Int) -> Nil {",
            "  assert size > 0",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_assert())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "assert size",
          message: "assert crashes when the condition is false: return a Result",
        ),
      ])
      |> or_fail_with("Expected the assert to be reported")
    }),
    it("reports an assert with a message", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn check_size(size: Int) -> Nil {",
            "  assert size > 0 as \"size\"",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_assert())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "assert size",
          message: "assert crashes when the condition is false: return a Result",
        ),
      ])
      |> or_fail_with("Expected an assert with a message to be reported")
    }),
    it("leaves a let assert to its own rule", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_first(items: List(Int)) -> Int {",
            "  let assert [first, ..] = items",
            "  first",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_assert())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected let assert to pass")
    }),
  ])
}
