//// The rule Modules.InternalFolders: a hidden module is in the folder of its job.

import dream_quality
import dream_quality/rules/modules.{internal_folders}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Modules.InternalFolders", [
    it("reports a module directly in internal", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop/internal/codec",
          kind: dream_quality.Source,
          lines: ["pub fn encode() -> Int {", "  0", "}"],
        )

      // Act
      let problems = run_rule(sample, internal_folders())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn encode",
          message: "shop/internal/codec is directly in internal/: move it into the folder of its job, as shop/internal/<job>/codec",
        ),
      ])
      |> or_fail_with("Expected the module to be reported")
    }),
    it("accepts a module in a folder of its job", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop/internal/codec/price",
          kind: dream_quality.Source,
          lines: ["pub fn encode() -> Int {", "  0", "}"],
        )

      // Act
      let problems = run_rule(sample, internal_folders())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a folder of a job to pass")
    }),
    it("accepts a folder named internal deeper in the package", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop/web/internal/codec",
          kind: dream_quality.Source,
          lines: ["pub fn encode() -> Int {", "  0", "}"],
        )

      // Act
      let problems = run_rule(sample, internal_folders())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected only the internal folder of the package to count",
      )
    }),
  ])
}
