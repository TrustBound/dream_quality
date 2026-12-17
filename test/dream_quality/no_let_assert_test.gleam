//// The rule Lint.NoLetAssert: the code has no `let assert`.

import dream_quality
import dream_quality/rules/code.{no_let_assert}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoLetAssert", [
    it("reports a value that must have one shape", fn() {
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
      let problems = run_rule(sample, no_let_assert())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "let assert",
          message: "let assert crashes when the value has another shape: use a case, and return a Result",
        ),
      ])
      |> or_fail_with("Expected the let assert to be reported")
    }),
    it("reports a let assert inside an anonymous function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_firsts(lists: List(List(Int))) -> List(Int) {",
            "  map(lists, fn(items) {",
            "    let assert [first, ..] = items",
            "    first",
            "  })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_let_assert())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "let assert",
          message: "let assert crashes when the value has another shape: use a case, and return a Result",
        ),
      ])
      |> or_fail_with(
        "Expected the let assert in the anonymous function to be reported",
      )
    }),
    it("leaves a plain assert to its own rule", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn check_size(size: Int) -> Nil {",
            "  assert size > 0",
            "  let doubled = size * 2",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_let_assert())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected assert and let to pass")
    }),
  ])
}
