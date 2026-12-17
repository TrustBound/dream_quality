//// The rule Docs.ConstantDoc: each public constant in `src` has a doc comment.

import dream_quality
import dream_quality/rules/docs.{constant_doc}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Docs.ConstantDoc", [
    it("reports a public constant with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub const tax_rate = 20"],
        )

      // Act
      let problems = run_rule(sample, constant_doc())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub const tax_rate",
          message: "the public constant tax_rate has no doc comment: add one that says what it is",
        ),
      ])
      |> or_fail_with("Expected the constant to be reported")
    }),
    it("accepts a constant with a doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["/// The tax in percent.", "pub const tax_rate = 20"],
        )

      // Act
      let problems = run_rule(sample, constant_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a doc comment to pass")
    }),
    it("accepts a private constant", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["const tax_rate = 20"],
        )

      // Act
      let problems = run_rule(sample, constant_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a private constant to pass")
    }),
    it("accepts an internal public constant with no doc comment", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "@internal",
            "pub const limit = 10",
          ],
        )

      // Act
      let problems = run_rule(sample, constant_doc())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an internal constant to pass")
    }),
    it(
      "accepts one doc comment for a constant with a definition for each target",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "/// The most items.",
              "@target(erlang)",
              "pub const limit = 10",
              "",
              "@target(javascript)",
              "pub const limit = 20",
            ],
          )

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected one doc comment for both targets to pass")
      },
    ),
    it(
      "reports a constant with a definition for each target and no doc comment once",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "@target(erlang)",
              "pub const limit = 10",
              "",
              "@target(javascript)",
              "pub const limit = 20",
            ],
          )

        // Act
        let problems = run_rule(sample, constant_doc())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub const limit = 10",
            message: "the public constant limit has no doc comment: add one that says what it is",
          ),
        ])
        |> or_fail_with("Expected one problem for both definitions")
      },
    ),
  ])
}
