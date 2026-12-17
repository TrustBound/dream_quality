//// The rule Functions.NoFixedText: no parameter that only picks a branch of a `case` gets a fixed text from each call.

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
    it("reports a text that each call fixes and that only picks a branch", fn() {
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
          message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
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
          message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
        ),
      ])
      |> or_fail_with("Expected a text through a pipe to count")
    }),
    it("accepts a label for people that the function also writes", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn show_total(total: String) -> String {",
            "  render_line(\"Total\", total)",
            "}",
            "",
            "pub fn show_note(note: String) -> String {",
            "  render_line(\"\", note)",
            "}",
            "",
            "fn render_line(label: String, value: String) -> String {",
            "  case label {",
            "    \"\" -> value",
            "    _ -> label <> \": \" <> value",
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
      |> or_fail_with("Expected a label for people to pass")
    }),
    it("accepts a text that a pattern binds", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn show_total(total: String) -> String {",
            "  render_line(\"Total\", total)",
            "}",
            "",
            "pub fn show_note(note: String) -> String {",
            "  render_line(\"\", note)",
            "}",
            "",
            "fn render_line(label: String, value: String) -> String {",
            "  case label {",
            "    \"\" -> value",
            "    text -> text <> \": \" <> value",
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
      |> or_fail_with("Expected a text that a pattern binds to pass")
    }),
    it("accepts a text that a pattern splits", fn() {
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
            "fn get_level(name: String) -> String {",
            "  case name {",
            "    \"info\" -> \"1\"",
            "    \"e\" <> rest -> rest",
            "    _ -> \"2\"",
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
      |> or_fail_with("Expected a text that a pattern splits to pass")
    }),
    it("accepts a text that a guard reads", fn() {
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
            "    _ if name == \"error\" -> 2",
            "    _ -> 3",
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
      |> or_fail_with("Expected a text that a guard reads to pass")
    }),
    it("accepts a text that a shorthand argument passes on", fn() {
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
            "    _ -> count_level(name:)",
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
      |> or_fail_with("Expected a text in a shorthand argument to pass")
    }),
    it("accepts a function with a definition for each target", fn() {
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
            "@target(erlang)",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
            "",
            "@target(javascript)",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 3",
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
      |> or_fail_with("Expected a function for each target to pass")
    }),
    it("reports a text that one of two subjects only compares", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\", True)",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\", False)",
            "}",
            "",
            "fn get_level(name: String, loud: Bool) -> Int {",
            "  case name, loud {",
            "    \"info\", True -> 1",
            "    \"info\", False -> 2",
            "    _, _ -> 3",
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
          message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
        ),
      ])
      |> or_fail_with(
        "Expected the text of a case with two subjects to be reported",
      )
    }),
    it("reports a text that alternatives compare", fn() {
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
            "    \"info\" | \"debug\" -> 1",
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
          message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
        ),
      ])
      |> or_fail_with(
        "Expected a text that alternatives compare to be reported",
      )
    }),
    it("accepts a text that a shorthand argument of a capture passes on", fn() {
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
            "fn get_level(name: String) -> List(Int) {",
            "  case name {",
            "    \"info\" -> [1]",
            "    _ -> map([1], count_level(name:, _))",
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
      |> or_fail_with("Expected a text in a capture to pass")
    }),
    it("accepts a text that a record update passes on", fn() {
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
            "fn get_level(name: String) -> Level {",
            "  case name {",
            "    \"info\" -> base",
            "    _ -> Level(..base, name:)",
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
      |> or_fail_with("Expected a text in a record update to pass")
    }),
    it("reports a text when other arguments of the function have labels", fn() {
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
            "fn get_level(name: String) -> Level {",
            "  case name {",
            "    \"info\" -> count_level(level: 1)",
            "    _ -> Level(..base, size: 2)",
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
          message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
        ),
      ])
      |> or_fail_with("Expected other labelled arguments not to hide the text")
    }),
  ])
}
