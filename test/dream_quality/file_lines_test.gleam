//// The rule Files.MaxLines: a file has few lines.

import dream_quality
import dream_quality/rules/code.{file_lines}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Files.MaxLines", [
    it("reports a file with more lines than the most", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "pub fn get_two() -> Int {",
            "  2",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, file_lines(max_lines: 3))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_two",
          message: "this file has 6 lines, the most is 3: move a part with its own job into a module of its own",
        ),
      ])
      |> or_fail_with(
        "Expected six lines to be reported on the first line over the limit",
      )
    }),
    it("accepts a file with exactly the most lines", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_one() -> Int {", "  1", "}"],
        )

      // Act
      let problems = run_rule(sample, file_lines(max_lines: 3))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected three lines to pass")
    }),
    it("does not count the empty lines at the end", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_one() -> Int {", "  1", "}", "", ""],
        )

      // Act
      let problems = run_rule(sample, file_lines(max_lines: 3))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the end of the file not to count")
    }),
  ])
}
