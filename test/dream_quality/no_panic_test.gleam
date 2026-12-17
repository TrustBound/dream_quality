//// The rule Lint.NoPanic: the code has no `panic`.

import dream_quality
import dream_quality/rules/code.{no_panic}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoPanic", [
    it("reports a panic in a branch of a case", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_price(size: Int) -> Int {",
            "  case size {",
            "    1 -> 10",
            "    _ -> panic",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_panic())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "panic",
          message: "panic stops the program: return a Result",
        ),
      ])
      |> or_fail_with("Expected the panic to be reported")
    }),
    it("reports a panic with a message", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_price() -> Int {", "  panic as \"no price\"", "}"],
        )

      // Act
      let problems = run_rule(sample, no_panic())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "panic as",
          message: "panic stops the program: return a Result",
        ),
      ])
      |> or_fail_with("Expected a panic with a message to be reported")
    }),
    it("reports a panic inside an anonymous function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_prices(sizes: List(Int)) -> List(Int) {",
            "  map(sizes, fn(size) { panic })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_panic())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "panic }",
          message: "panic stops the program: return a Result",
        ),
      ])
      |> or_fail_with(
        "Expected the panic in the anonymous function to be reported",
      )
    }),
    it("accepts the word panic in a name and in a text", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn handle_panic(panic_count: Int) -> String {",
            "  \"panic\"",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_panic())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the keyword to count")
    }),
  ])
}
