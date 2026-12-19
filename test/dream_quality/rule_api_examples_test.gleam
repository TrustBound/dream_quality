//// The examples of the API for rules of messages, and of the rules of
//// Git, run and give what their doc comments say.

import dream_quality.{
  BodyLine, Commit, SourceMessage, create_message, run_rules_on_messages,
}
import dream_quality/rules/git.{
  AnyCase, MarkForbidden, OptionalScope, UpperLetter,
}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{length}
import gleam/option.{Some}
import snippets/doc/finding_parts.{get_ending_parts, get_ending_suggestions}
import snippets/doc/footer_token_case.{create_references_rule}
import snippets/doc/forbidden_paths_parts.{get_key_path_parts}
import snippets/doc/message_comments.{get_removed_comments, is_removal_checked}
import snippets/doc/message_text.{get_commit_body}
import snippets/doc/rule_guidance.{get_first_word_guidance}
import snippets/doc/template_parts.{get_team_template_parts}
import snippets/doc/title_form_parts.{
  get_team_marks, get_team_scopes, get_team_types,
}

pub fn tests() -> TestSuite {
  describe("the examples of the API for rules of messages and of Git", [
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
        |> be_ok
        |> be_equal([Some(".")])
        |> or_fail_with("Expected the part .")
      }),
      it("gives the title without its ending", fn() {
        // Act
        let result = get_ending_suggestions("fix: add a cart.")

        // Assert
        result
        |> should
        |> be_ok
        |> be_equal([Some("fix: add a cart")])
        |> or_fail_with("Expected the title without the full stop")
      }),
      it("gives no problem for a title with no ending", fn() {
        // Act
        let result = get_ending_parts("fix: add a cart")

        // Assert
        result
        |> should
        |> be_ok
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("gives no problem for a full stop inside the title", fn() {
        // Act
        let result = get_ending_suggestions("fix: add v1.2 support")

        // Assert
        result
        |> should
        |> be_ok
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
    ]),
    group("the form of a title", [
      it("holds the types and their case", fn() {
        // Act
        let result = get_team_types()

        // Assert
        result
        |> should
        |> be_equal(#(["feat", "fix"], AnyCase))
        |> or_fail_with("Expected the two types in any case")
      }),
      it("holds the scope, its list and its patterns", fn() {
        // Act
        let result = get_team_scopes()

        // Assert
        result
        |> should
        |> be_equal(#(OptionalScope, ["cart", "pay"], ["issue-{digits}"]))
        |> or_fail_with("Expected the scope parts")
      }),
      it("holds the mark and the first letter", fn() {
        // Act
        let result = get_team_marks()

        // Assert
        result
        |> should
        |> be_equal(#(MarkForbidden, UpperLetter))
        |> or_fail_with("Expected no mark and a capital")
      }),
    ]),
    group("the case of a footer token", [
      it("passes the footer in lower case", fn() {
        // Act
        let result = run_footer_rule("fix: a\n\nrefs: 12")

        // Assert
        result
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected no problem")
      }),
      it("passes the footer as written", fn() {
        // Act
        let result = run_footer_rule("fix: a\n\nRefs: 12")

        // Assert
        result
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected no problem")
      }),
      it("reports a message with no footer", fn() {
        // Act
        let result = run_footer_rule("fix: a\n\nThe text.")

        // Assert
        result
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected one problem")
      }),
    ]),
    group("the parts of a template", [
      it("holds the headings, the free types and the case of the form", fn() {
        // Act
        let result = get_team_template_parts()

        // Assert
        result
        |> should
        |> be_equal(#(["## Why", "## What"], ["docs"], AnyCase))
        |> or_fail_with("Expected the parts of the template")
      }),
    ]),
    group("the parts of forbidden paths", [
      it("holds the patterns, the allowed patterns and their case", fn() {
        // Act
        let result = get_key_path_parts()

        // Assert
        result
        |> should
        |> be_equal(#(["**/*.pem"], ["test/**/*.pem"], AnyCase))
        |> or_fail_with("Expected the parts of the paths")
      }),
    ]),
  ])
}

fn run_footer_rule(text: String) -> Int {
  run_rules_on_messages(
    [
      SourceMessage(
        place: "commit",
        message: create_message(kind: Commit, text:),
      ),
    ],
    create_valid_rules([create_references_rule()]),
  )
  |> length
}
