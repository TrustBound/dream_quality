//// The two rules of the checklist in a pull request: a box for each
//// item, and a tick in each box.

import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/message_rules.{get_rule_and_line}
import gleam/list.{map}
import gleam/result
import snippets/doc/checklist_rules.{check_boxes}

pub fn tests() -> TestSuite {
  describe("the rules of the checklist boxes", [
    it("passes a text whose box has a tick", fn() {
      // Arrange
      let body = "- [x] **Comments say what the code does**"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> should
      |> be_ok
      |> be_equal([])
      |> or_fail_with("Expected no problem")
    }),
    it("passes a box with spaces before it, among other lines", fn() {
      // Arrange
      let body = "Why\n\n  - [x] **Comments say what the code does**\nmore"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> should
      |> be_ok
      |> be_equal([])
      |> or_fail_with("Expected no problem")
    }),
    it("passes a box with a star and a capital X", fn() {
      // Arrange
      let body = "* [X] **Comments say what the code does** (10.1)"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> should
      |> be_ok
      |> be_equal([])
      |> or_fail_with("Expected no problem")
    }),
    it("names the line of an open box", fn() {
      // Arrange
      let body = "Why\n\n- [ ] **Comments say what the code does**"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> result.map(map(_, get_rule_and_line))
      |> should
      |> be_ok
      |> be_equal([#("Checklist.OpenBox", 5)])
      |> or_fail_with("Expected [#(\"Checklist.OpenBox\", 5)]")
    }),
    it("names the first line for a missing box", fn() {
      // Arrange
      let body = "Our own text."

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> result.map(map(_, get_rule_and_line))
      |> should
      |> be_ok
      |> be_equal([#("Checklist.MissingBox", 1)])
      |> or_fail_with("Expected [#(\"Checklist.MissingBox\", 1)]")
    }),
    it("reads no box inside a fenced code block", fn() {
      // Arrange
      let body = "```\n- [x] **Comments say what the code does**\n```"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> result.map(map(_, get_rule_and_line))
      |> should
      |> be_ok
      |> be_equal([#("Checklist.MissingBox", 1)])
      |> or_fail_with("Expected [#(\"Checklist.MissingBox\", 1)]")
    }),
    it("reads a box after a code block closes", fn() {
      // Arrange
      let body = "~~~\ncode\n~~~\n- [ ] **Comments say what the code does**"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> result.map(map(_, get_rule_and_line))
      |> should
      |> be_ok
      |> be_equal([#("Checklist.OpenBox", 6)])
      |> or_fail_with("Expected [#(\"Checklist.OpenBox\", 6)]")
    }),
    it("lets an open box of no item pass", fn() {
      // Arrange
      let body =
        "- [x] **Comments say what the code does**\n- [ ] **Our own step**"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> result.map(map(_, get_rule_and_line))
      |> should
      |> be_ok
      |> be_equal([])
      |> or_fail_with("Expected []")
    }),
    it("reads no box whose title has no closing stars", fn() {
      // Arrange
      let body = "- [x] **Comments say what the code does"

      // Act
      let problems = check_boxes(body)

      // Assert
      problems
      |> result.map(map(_, get_rule_and_line))
      |> should
      |> be_ok
      |> be_equal([#("Checklist.MissingBox", 1)])
      |> or_fail_with("Expected [#(\"Checklist.MissingBox\", 1)]")
    }),
  ])
}
