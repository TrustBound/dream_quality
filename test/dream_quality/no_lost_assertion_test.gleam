//// The rule Tests.NoLostAssertion: no test throws the result of an assertion away.

import dream_quality
import dream_quality/rules/tests.{no_lost_assertion}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Tests.NoLostAssertion", [
    it("reports an assertion that a line follows", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  1 |> should |> be_equal(1) |> or_fail_with(\"one\")",
            "  2 |> should |> be_equal(2) |> or_fail_with(\"two\")",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "1 |> should",
          message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
        ),
      ])
      |> or_fail_with("Expected the first assertion to be reported")
    }),
    it("reports an assertion that let _ takes", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Nil {",
            "  let _ = 1 |> should |> be_equal(1) |> or_fail_with(\"one\")",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "1 |> should",
          message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
        ),
      ])
      |> or_fail_with("Expected let _ to lose the assertion")
    }),
    it("reports an assertion through the name of the module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  matchers.or_fail_with(1, \"one\")",
            "  matchers.or_fail_with(2, \"two\")",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "matchers.or_fail_with(1",
          message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
        ),
      ])
      |> or_fail_with("Expected a qualified call to be reported")
    }),
    it("accepts one assertion as the last line", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  let total = 1 + 1",
            "  total |> should |> be_equal(2) |> or_fail_with(\"two\")",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the last assertion to pass")
    }),
    it("accepts an assertion that a let keeps", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{be_equal, or_fail_with, should}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  let first = 1 |> should |> be_equal(1) |> or_fail_with(\"one\")",
            "  first",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a kept result to pass")
    }),
    it("accepts a sample test inside a list of tests", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{or_fail_with}",
            "",
            "pub fn samples() -> List(fn() -> Result(Nil, String)) {",
            "  [fn() { or_fail_with(1, \"one\") }, fn() { or_fail_with(2, \"two\") }]",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected an assertion that each function returns to pass",
      )
    }),
    it("reports a lost assertion in a block", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{or_fail_with}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  {",
            "    or_fail_with(1, \"one\")",
            "    or_fail_with(2, \"two\")",
            "  }",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "or_fail_with(1",
          message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
        ),
      ])
      |> or_fail_with("Expected an assertion in a block to be reported")
    }),
    it("reports a pipe into a capture and into a name", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import my_test/matchers.{or_fail_with}",
            "",
            "pub fn adds() -> Result(Nil, String) {",
            "  1 |> or_fail_with(_, \"one\")",
            "  2 |> or_fail_with",
            "  3 |> or_fail_with(\"three\")",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "1 |> or_fail_with",
          message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
        ),
        create_expected_problem(
          at: "2 |> or_fail_with",
          message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
        ),
      ])
      |> or_fail_with("Expected both pipes to be reported")
    }),
    it("accepts a lost call that is no assertion", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "import gleam/io",
            "",
            "pub fn adds() -> Int {",
            "  io.println(\"start\")",
            "  1 + 1",
            "  2",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_lost_assertion(assertions: ["my_test/matchers.or_fail_with"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only a listed function to count")
    }),
  ])
}
