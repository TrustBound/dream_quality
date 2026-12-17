//// The rule Functions.NoFixedOption: no `Option` parameter gets the same kind of value from each call.

import dream_quality
import dream_quality/rules/code.{no_fixed_option}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Functions.NoFixedOption", [
    it("reports a parameter that each call gives None", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, None)",
            "}",
            "",
            "pub fn send_reset(to: String) -> Nil {",
            "  to |> send_mail(None)",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn send_mail",
          message: "each call of send_mail gives None for copy_to: remove the parameter",
        ),
      ])
      |> or_fail_with("Expected copy_to to be reported")
    }),
    it("reports a parameter that each call gives Some", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, copy_to: Some(\"team\"))",
            "}",
            "",
            "fn send_mail(to: String, copy_to copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn send_mail",
          message: "each call of send_mail gives Some for copy_to: take the value without Option",
        ),
      ])
      |> or_fail_with("Expected a labelled Some to be reported")
    }),
    it("accepts calls that give both", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, None)",
            "}",
            "",
            "pub fn send_team(to: String) -> Nil {",
            "  send_mail(to, Some(\"team\"))",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an optional value to pass")
    }),
    it("accepts a call that gives a variable", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String, copy: Option(String)) -> Nil {",
            "  send_mail(to, copy)",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an unknown value to pass")
    }),
    it("accepts a public function, which other modules call", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
            "",
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, None)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a public function to pass")
    }),
    it("accepts a function that the module passes as a value", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_all(to: List(String)) -> Nil {",
            "  each(to, send_mail(_, None))",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a capture to stop the rule")
    }),
    it("accepts a private function that nothing calls", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a function with no call to pass")
    }),
    it("reports a call through a pipe into a capture", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  to |> send_mail(_, None)",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn send_mail",
          message: "each call of send_mail gives None for copy_to: remove the parameter",
        ),
      ])
      |> or_fail_with(
        "Expected the value of the pipe to fill the hole of the capture",
      )
    }),
    it("reports a shorthand label that gives None", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  let copy_to = None",
            "  send_mail(to, copy_to:)",
            "}",
            "",
            "fn send_mail(to: String, copy_to copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected a shorthand label to give a variable, which is unknown",
      )
    }),
    it("accepts a pipe into an anonymous function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  to |> fn(name) { send_mail(name, None) }",
            "}",
            "",
            "pub fn send_team(to: String) -> Nil {",
            "  send_mail(to, Some(\"team\"))",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_option())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the call in the anonymous function to count")
    }),
  ])
}
