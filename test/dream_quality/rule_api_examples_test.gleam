//// The examples of the API for rules of messages, in the doc comments
//// of `dream_quality`, run and give what their doc comments say.

import dream_quality.{BodyLine}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import gleam/option.{Some}
import snippets/doc/finding_parts.{get_ending_parts, get_ending_suggestions}
import snippets/doc/message_comments.{get_removed_comments, is_removal_checked}
import snippets/doc/message_text.{get_commit_body}
import snippets/doc/rule_guidance.{get_first_word_guidance}

pub fn tests() -> TestSuite {
  describe("the examples of the API for rules of messages", [
    group("the body of a message", [
      it("numbers the body from line 3 after an empty line", fn() {
        // Act
        let result = get_commit_body("fix: a\n\nline one\nline two")

        // Assert
        result
        |> should
        |> be_equal([
          BodyLine(line: 3, text: "line one"),
          BodyLine(line: 4, text: "line two"),
        ])
        |> or_fail_with("Expected lines 3 and 4")
      }),
      it("numbers the body from line 2 with no empty line", fn() {
        // Act
        let result = get_commit_body("fix: a\nline one")

        // Assert
        result
        |> should
        |> be_equal([BodyLine(line: 2, text: "line one")])
        |> or_fail_with("Expected line 2")
      }),
      it("gives no line for a message with only a title", fn() {
        // Act
        let result = get_commit_body("fix: a")

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no line")
      }),
      it("gives no line for a title and one empty line", fn() {
        // Act
        let result = get_commit_body("fix: a\n")

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no line")
      }),
    ]),
    group("the comments of a message", [
      it("gives the lines of comments that Git removes", fn() {
        // Act
        let result = get_removed_comments()

        // Assert
        result
        |> should
        |> be_equal(#(["# Please enter the commit message."], True))
        |> or_fail_with("Expected the line, removed")
      }),
      it("asks the check of comments, which says removed", fn() {
        // Act
        let result = is_removal_checked(True)

        // Assert
        result
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected removed")
      }),
      it("asks the check of comments, which says kept", fn() {
        // Act
        let result = is_removal_checked(False)

        // Assert
        result
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected kept")
      }),
    ]),
    group("the guidance of a rule", [
      it("holds the parts, the guidance and the guidance of a part", fn() {
        // Act
        let result = get_first_word_guidance()

        // Assert
        result
        |> should
        |> be_equal(
          #(
            ["Add", "Fix", "Remove"],
            Some("Say what the commit does for the user."),
            [#("Fix", "Name the bug, not the code.")],
          ),
        )
        |> or_fail_with("Expected the three words and both guidances")
      }),
    ]),
    group("the part and the better text of a problem", [
      it("names the ending as the part of the problem", fn() {
        // Act
        let result = get_ending_parts("fix: add a cart.")

        // Assert
        result
        |> should
        |> be_equal([Some(".")])
        |> or_fail_with("Expected the part .")
      }),
      it("gives the title without its ending", fn() {
        // Act
        let result = get_ending_suggestions("fix: add a cart.")

        // Assert
        result
        |> should
        |> be_equal([Some("fix: add a cart")])
        |> or_fail_with("Expected the title without the full stop")
      }),
      it("gives no problem for a title with no ending", fn() {
        // Act
        let result = get_ending_parts("fix: add a cart")

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("gives no problem for a full stop inside the title", fn() {
        // Act
        let result = get_ending_suggestions("fix: add v1.2 support")

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
    ]),
  ])
}
