//// The rule Docs.ConstructorDoc: each constructor of a public type in `src` has a doc comment.

import dream_quality
import dream_quality/rules/docs.{constructor_doc}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Docs.ConstructorDoc", [
    it("reports each constructor with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// A state of an order.",
            "pub type State {",
            "  /// Not paid yet.",
            "  Open",
            "  Paid(on: String)",
            "  Sent",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, constructor_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type State",
          message: "the constructor Paid has no doc comment: add one that says when it is used",
        ),
        create_expected_problem(
          at: "pub type State",
          message: "the constructor Sent has no doc comment: add one that says when it is used",
        ),
      ])
      |> or_fail_with("Expected Paid and Sent to be reported")
    }),
    it("does not count the doc comment of a field for its constructor", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// A cart.",
            "pub type Cart {",
            "  Cart(",
            "    /// The total in cents.",
            "    total: Int,",
            "  )",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, constructor_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Cart",
          message: "the constructor Cart has no doc comment: add one that says when it is used",
        ),
      ])
      |> or_fail_with(
        "Expected a comment inside the constructor to count for the field",
      )
    }),
    it("does not count a constructor in the type of a field", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// A cart.",
            "pub type Cart {",
            "  /// A cart.",
            "  Cart(items: List(Item), state: Option(State))",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, constructor_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the types of fields not to be constructors")
    }),
    it("accepts an opaque type", fn() {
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
      let problems = run_rule(sample, constructor_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected an opaque type to pass, as nobody sees its constructors",
      )
    }),
    it("accepts a type with no constructors", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["/// A handle of the system.", "pub type Handle"],
        )

      // Act
      let problems = run_rule(sample, constructor_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a type with no constructors to pass")
    }),
    it("accepts the constructors of an internal public type", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "/// The cache.",
            "@internal",
            "pub type Cache {",
            "  Cache(size: Int)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, constructor_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the constructors of an internal type to pass")
    }),
  ])
}
