//// The rule Docs.FunctionExample: the doc comment of each public function in `src` has a block of Gleam code.

import dream_quality
import dream_quality/rules/docs.{function_example}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Docs.FunctionExample", [
    it("reports a doc comment with no Gleam block", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["/// Gets one.", "pub fn get_one() -> Int {", "  1", "}"],
        )

      // Act
      let problems = run_rule(sample, function_example())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_one",
          message: "the doc comment of get_one has no Gleam example: add one with its imports",
        ),
      ])
      |> or_fail_with("Expected the missing example to be reported")
    }),
    it("reports a function with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_one() -> Int {", "  1", "}"],
        )

      // Act
      let problems = run_rule(sample, function_example())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_one",
          message: "the doc comment of get_one has no Gleam example: add one with its imports",
        ),
      ])
      |> or_fail_with("Expected no comment to mean no example")
    }),
    it("does not count a block of another language", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Gets one.",
            "///",
            "/// ```sh",
            "/// gleam run",
            "/// ```",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_example())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_one",
          message: "the doc comment of get_one has no Gleam example: add one with its imports",
        ),
      ])
      |> or_fail_with("Expected only a Gleam block to count")
    }),
    it("accepts a doc comment with a Gleam block", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Gets one.",
            "///",
            "/// ```gleam",
            "/// get_one()",
            "/// ```",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_example())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a Gleam block to pass")
    }),
    it("accepts an internal public function with no example", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Empties the cache.",
            "@internal",
            "pub fn reset_cache() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_example())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an internal function to pass")
    }),
    it(
      "accepts one example for a function with a definition for each target",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "/// The time in the zone.",
              "///",
              "/// ```gleam",
              "/// read_clock(\"UTC\")",
              "/// ```",
              "@target(erlang)",
              "pub fn read_clock(zone: String) -> String {",
              "  zone",
              "}",
              "",
              "@target(javascript)",
              "pub fn read_clock(_zone: String) -> String {",
              "  \"now\"",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, function_example())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected one example for both targets to pass")
      },
    ),
  ])
}
