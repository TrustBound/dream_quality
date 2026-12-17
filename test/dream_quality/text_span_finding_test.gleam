//// A finding at bytes of a text file: the report shows the line and the
//// column of its first byte, also after letters outside ASCII and on a
//// later line.

import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}
import snippets/doc/todo_text_rule.{no_todo_in_readme}

const message = "this is a TODO: make it an issue, and remove it"

pub fn tests() -> TestSuite {
  describe("a finding at bytes of a text", [
    it("reports each word at its own column on one line", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "README.md",
          source: "# Shop\n\nTODO prices, TODO tax\n",
        )

      // Act
      let problems = run_rule(sample, no_todo_in_readme())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(at: "TODO prices", message:),
        create_expected_problem(at: "TODO tax", message:),
      ])
      |> or_fail_with("Expected each TODO at its column")
    }),
    it("reports a word after letters outside ASCII at its column", fn() {
      // Arrange
      let sample = create_sample(path: "README.md", source: "é€ü 🛒 TODO\n")

      // Act
      let problems = run_rule(sample, no_todo_in_readme())

      // Assert
      problems
      |> should
      |> have_problems([create_expected_problem(at: "TODO", message:)])
      |> or_fail_with("Expected the TODO after the letters outside ASCII")
    }),
    it("reports a word at the end of a text with Windows line ends", fn() {
      // Arrange
      let sample = create_sample(path: "README.md", source: "a\r\nb\r\nc TODO")

      // Act
      let problems = run_rule(sample, no_todo_in_readme())

      // Assert
      problems
      |> should
      |> have_problems([create_expected_problem(at: "TODO", message:)])
      |> or_fail_with("Expected the TODO on the third line")
    }),
    it("reports nothing in a text with no word", fn() {
      // Arrange
      let sample = create_sample(path: "README.md", source: "TOD O\nTO\nDO\n")

      // Act
      let problems = run_rule(sample, no_todo_in_readme())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no problem")
    }),
  ])
}
