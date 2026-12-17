//// The rule Lint.NoEcho: the code has no `echo`.

import dream_quality
import dream_quality/rules/code.{no_echo}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoEcho", [
    it("reports an echo of a value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_price(size: Int) -> Int {", "  echo size", "}"],
        )

      // Act
      let problems = run_rule(sample, no_echo())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "echo size",
          message: "echo prints the file and the line into the program: remove it, or use io.println for real output",
        ),
      ])
      |> or_fail_with("Expected the echo to be reported")
    }),
    it("reports an echo as a step of a pipe", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_price(size: Int) -> Int {",
            "  size",
            "  |> echo",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_echo())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "echo",
          message: "echo prints the file and the line into the program: remove it, or use io.println for real output",
        ),
      ])
      |> or_fail_with("Expected an echo in a pipe to be reported")
    }),
    it("accepts output that a program means to show", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/io",
            "",
            "pub fn show_price(price: String) -> Nil {",
            "  io.println(price)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_echo())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected io.println to pass")
    }),
  ])
}
