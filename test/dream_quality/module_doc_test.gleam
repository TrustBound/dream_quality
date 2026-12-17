//// The rule Docs.ModuleDoc: each module in `src` has a `////` comment.

import dream_quality
import dream_quality/rules/docs.{module_doc}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Docs.ModuleDoc", [
    it("reports a module with no module comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["/// The total.", "pub fn get_total() -> Int {", "  0", "}"],
        )

      // Act
      let problems = run_rule(sample, module_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "/// The total.",
          message: "this module has no //// comment: add one that says what the module is for",
        ),
      ])
      |> or_fail_with("Expected the module to be reported")
    }),
    it("accepts a module with a module comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "//// Sums the prices of a cart.",
            "",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, module_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a module comment to pass")
    }),
    it("checks a hidden module too", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop/internal/codec/price",
          kind: dream_quality.Source,
          lines: ["pub fn get_total() -> Int {", "  0", "}"],
        )

      // Act
      let problems = run_rule(sample, module_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_total",
          message: "this module has no //// comment: add one that says what the module is for",
        ),
      ])
      |> or_fail_with("Expected a hidden module to need a module comment")
    }),
    it("accepts a test file", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: ["pub fn tests() -> Int {", "  0", "}"],
        )

      // Act
      let problems = run_rule(sample, module_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a test file to pass")
    }),
  ])
}
