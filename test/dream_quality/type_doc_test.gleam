//// The rule Docs.TypeDoc: each public type in `src` has a doc comment.

import dream_quality
import dream_quality/rules/docs.{type_doc}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Docs.TypeDoc", [
    it("reports a public type with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub type Cart {", "  /// A cart.", "  Cart(total: Int)", "}"],
        )

      // Act
      let problems = run_rule(sample, type_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Cart",
          message: "the public type Cart has no doc comment: add one that says what it holds",
        ),
      ])
      |> or_fail_with("Expected Cart to be reported")
    }),
    it("reports a public type alias with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub type Total =", "  Int"],
        )

      // Act
      let problems = run_rule(sample, type_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Total",
          message: "the public type Total has no doc comment: add one that says what it holds",
        ),
      ])
      |> or_fail_with("Expected the alias to be reported")
    }),
    it("accepts an opaque type with a doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// A cart.",
            "pub opaque type Cart {",
            "  Cart(total: Int)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, type_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a doc comment to pass")
    }),
    it("accepts a private type", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["type Cart {", "  Cart(total: Int)", "}"],
        )

      // Act
      let problems = run_rule(sample, type_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a private type to pass")
    }),
    it("accepts an internal public type with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "@internal",
            "pub type Cache {",
            "  Cache(size: Int)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, type_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an internal type to pass")
    }),
  ])
}
