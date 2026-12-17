//// The rule Tests.NoComparedBool: no matcher of `Bool` gets a comparison.

import dream_quality
import dream_quality/rules/tests.{no_compared_bool}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Tests.NoComparedBool", [
    it("reports a comparison that goes into be_true", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_true, should}",
            "",
            "pub fn adds() -> Outcome {",
            "  { 1 + 1 == 2 }",
            "  |> should",
            "  |> be_true",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_compared_bool(
            matchers: ["my_test/matchers.be_true", "my_test/matchers.be_false"],
            steps: ["my_test/matchers.should"],
          ),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "{ 1 + 1 == 2 }",
          message: "be_true gets a comparison, so a failure shows only True or False: give the values to a matcher that compares them, and that shows both",
        ),
      ])
      |> or_fail_with("Expected the comparison to be reported")
    }),
    it("reports comparisons joined in a block", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers",
            "",
            "pub fn trims() -> Outcome {",
            "  { trim(\" a \") == \"a\" && trim(\"\") == \"\" }",
            "  |> matchers.should",
            "  |> matchers.be_false",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_compared_bool(
            matchers: ["my_test/matchers.be_true", "my_test/matchers.be_false"],
            steps: ["my_test/matchers.should"],
          ),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "{ trim",
          message: "be_false gets a comparison, so a failure shows only True or False: give the values to a matcher that compares them, and that shows both",
        ),
      ])
      |> or_fail_with("Expected a block of comparisons to be reported")
    }),
    it("accepts a function that gives a Bool", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_true, should}",
            "",
            "pub fn opens() -> Outcome {",
            "  is_open(shop)",
            "  |> should",
            "  |> be_true",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_compared_bool(
            matchers: ["my_test/matchers.be_true", "my_test/matchers.be_false"],
            steps: ["my_test/matchers.should"],
          ),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a Bool from a function to pass")
    }),
    it("accepts a comparison that a step that is not listed changes", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_true, should}",
            "",
            "pub fn opens() -> Outcome {",
            "  { 1 == 2 }",
            "  |> bool.negate",
            "  |> should",
            "  |> be_true",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_compared_bool(
            matchers: ["my_test/matchers.be_true", "my_test/matchers.be_false"],
            steps: ["my_test/matchers.should"],
          ),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the rule to follow only the listed steps")
    }),
    it("accepts a comparison that goes into be_equal", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_equal, should}",
            "",
            "pub fn adds() -> Outcome {",
            "  { 1 + 1 == 2 }",
            "  |> should",
            "  |> be_equal(True)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_compared_bool(
            matchers: ["my_test/matchers.be_true", "my_test/matchers.be_false"],
            steps: ["my_test/matchers.should"],
          ),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the listed matchers to count")
    }),
    it(
      "accepts a comparison through a step that is imported and not listed",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop_test",
            kind: dream_quality.Test,
            lines: [
              "import gleam/bool",
              "import my_test/matchers.{be_true, should}",
              "",
              "pub fn opens() -> Outcome {",
              "  { 1 == 2 }",
              "  |> bool.negate",
              "  |> should",
              "  |> be_true",
              "}",
            ],
          )

        // Act
        let problems =
          run_rule(
            sample,
            no_compared_bool(
              matchers: [
                "my_test/matchers.be_true",
                "my_test/matchers.be_false",
              ],
              steps: ["my_test/matchers.should"],
            ),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a step that is not listed to stop the rule")
      },
    ),
  ])
}
