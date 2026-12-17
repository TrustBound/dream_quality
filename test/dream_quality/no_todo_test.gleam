//// The rule Lint.NoTodo: the code has no `todo`.

import dream_quality
import dream_quality/rules/code.{no_todo}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.NoTodo", [
    it("reports a function that is not written yet", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_price() -> Int {", "  todo", "}"],
        )

      // Act
      let problems = run_rule(sample, no_todo())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "todo",
          message: "todo crashes when the code runs: write the code, or leave the function out",
        ),
      ])
      |> or_fail_with("Expected the todo to be reported")
    }),
    it("reports a todo with a message", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_price() -> Int {", "  todo as \"later\"", "}"],
        )

      // Act
      let problems = run_rule(sample, no_todo())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "todo as",
          message: "todo crashes when the code runs: write the code, or leave the function out",
        ),
      ])
      |> or_fail_with("Expected a todo with a message to be reported")
    }),
    it("accepts the word todo in a name and in a text", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn count_todos(todo_list: List(String)) -> String {",
            "  \"todo\"",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_todo())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the keyword to count")
    }),
  ])
}
