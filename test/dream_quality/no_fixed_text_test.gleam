//// The rule Functions.NoFixedText: no parameter that a `case` reads gets a fixed text from each call.

import dream_quality
import dream_quality/rules/code.{no_fixed_text}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Functions.NoFixedText", [
    it("reports a text that each call fixes and a case reads", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_text())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn get_level",
          message: "each call of get_level gives a fixed text for name, and get_level has a case on it: make name a custom type",
        ),
      ])
      |> or_fail_with("Expected the fixed text to be reported")
    }),
    it("accepts a fixed text that no case reads", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn greet() -> String {",
            "  add_greeting(\"Ada\")",
            "}",
            "",
            "fn add_greeting(name: String) -> String {",
            "  \"Hello \" <> name",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_text())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a text that the function only joins to pass")
    }),
    it("accepts a call that gives a variable", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn log(level: String) -> Int {",
            "  get_level(level)",
            "}",
            "",
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_text())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a text from outside to pass")
    }),
    it("accepts a public function, which other modules call", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
            "",
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_text())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a public function to pass")
    }),
    it("reports a text that a pipe gives", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn log_start() -> Int {",
            "  \"info\" |> get_level",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_fixed_text())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn get_level",
          message: "each call of get_level gives a fixed text for name, and get_level has a case on it: make name a custom type",
        ),
      ])
      |> or_fail_with("Expected a text through a pipe to count")
    }),
  ])
}
