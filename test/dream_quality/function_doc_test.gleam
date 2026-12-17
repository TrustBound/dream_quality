//// The rule Docs.FunctionDoc: each public function in `src` has a doc comment.

import dream_quality
import dream_quality/rules/docs.{function_doc}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Docs.FunctionDoc", [
    it("reports a public function with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Gets one.",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "",
            "pub fn get_two() -> Int {",
            "  2",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_two",
          message: "the public function get_two has no doc comment: add one that says what it does and what it returns",
        ),
      ])
      |> or_fail_with("Expected get_two to be reported")
    }),
    it("does not take the comment of the function before for its own", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Gets one.",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "pub fn get_two() -> Int {",
            "  2",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_two",
          message: "the public function get_two has no doc comment: add one that says what it does and what it returns",
        ),
      ])
      |> or_fail_with(
        "Expected the comment above get_one to count only for get_one",
      )
    }),
    it("does not count a plain comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["// Gets one.", "pub fn get_one() -> Int {", "  1", "}"],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_one",
          message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
        ),
      ])
      |> or_fail_with("Expected // to be no doc comment")
    }),
    it("accepts a doc comment above an attribute", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Gets one.",
            "@deprecated(\"Use get_two\")",
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the doc comment above the attribute to count")
    }),
    it("accepts a private function with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["fn get_one() -> Int {", "  1", "}"],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a private function to pass")
    }),
    it("accepts a hidden module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop/internal/codec/price",
          kind: dream_quality.Source,
          lines: ["pub fn get_one() -> Int {", "  1", "}"],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a hidden module to pass")
    }),
    it("finds the end of a type alias before the function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// A total.",
            "pub type Total =",
            "  Int",
            "",
            "pub fn get_one() -> Total {",
            "  1",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_one",
          message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
        ),
      ])
      |> or_fail_with(
        "Expected the comment of the alias not to count for the function",
      )
    }),
    it("finds the end of an import before the function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// Sums.",
            "import gleam/int",
            "",
            "pub fn get_one() -> Int {",
            "  int.add(1, 0)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, function_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_one",
          message: "the public function get_one has no doc comment: add one that says what it does and what it returns",
        ),
      ])
      |> or_fail_with(
        "Expected a comment before the import not to count for the function",
      )
    }),
  ])
}
