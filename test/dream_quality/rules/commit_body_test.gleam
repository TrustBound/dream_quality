//// The rules of the body of a commit: the empty line below the title, the
//// length of a line of the body, and the footers of Conventional Commits
//// 1.0.0, with the lines of the body that they read.

import dream_quality.{
  type LineBelowTitle, type Message, type MessageKind, type Rule, BodyLine,
  Commit, EmptyLineBelowTitle, Message, NothingBelowTitle, SourceMessage,
  TextBelowTitle, create_message, get_body_lines, no_comments,
  run_rules_on_messages,
}
import dream_quality/rules/git.{
  ExactCase, FooterNeeded, FooterOptional, blank_line_after_title,
  body_line_length, breaking_change_footer, required_footers, set_token_case,
}
import dream_quality/standards.{get_rules}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/message_rules.{get_message, get_place}
import fixtures/valid_rules.{create_valid_rules}
import gleam/int.{to_string}
import gleam/list.{map}
import gleam/option.{None}
import snippets/rules/body_rules.{get_body_standards}

pub fn tests() -> TestSuite {
  describe("the body and the footers of a commit", [
    group("a message made from its text", [
      it("reads nothing below a title with one line break", fn() {
        // Act
        let message = create_message(kind: Commit, text: "fix: x\n")

        // Assert
        #(message.body, message.below_title)
        |> should
        |> be_equal(#("", NothingBelowTitle))
        |> or_fail_with("Expected the body and the line below the title")
      }),
      it("reads nothing below a title with an empty line", fn() {
        // Act
        let message = create_message(kind: Commit, text: "fix: x\n\n")

        // Assert
        #(message.body, message.below_title)
        |> should
        |> be_equal(#("", NothingBelowTitle))
        |> or_fail_with("Expected the body and the line below the title")
      }),
      it("reads a body on the line below the title", fn() {
        // Act
        let message =
          create_message(kind: Commit, text: "fix: x\nThe sum.\nMore.")

        // Assert
        #(message.body, message.below_title)
        |> should
        |> be_equal(#("The sum.\nMore.", TextBelowTitle))
        |> or_fail_with("Expected the body and the line below the title")
      }),
      it("reads a body of one line on the line below the title", fn() {
        // Act
        let message = create_message(kind: Commit, text: "fix: x\nThe sum.")

        // Assert
        #(message.body, message.below_title)
        |> should
        |> be_equal(#("The sum.", TextBelowTitle))
        |> or_fail_with("Expected the body and the line below the title")
      }),
      it("reads a body after the empty line", fn() {
        // Act
        let message = create_message(kind: Commit, text: "fix: x\n\nThe sum.")

        // Assert
        #(message.body, message.below_title)
        |> should
        |> be_equal(#("The sum.", EmptyLineBelowTitle))
        |> or_fail_with("Expected the body and the line below the title")
      }),
    ]),
    group("the body rules of the guide", [
      it("reports each body rule of the snippet", fn() {
        // Act
        let problems =
          run_rules(
            "feat(api)!: drop the v1 routes\nThe v1 routes are gone, and each client of them must move to the v2 routes now.",
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "2: the line below the title is not empty: leave it empty",
          "2: the line has 79 characters, and the most is 72: break it",
          "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
          "1: the title has the mark ! and the message has no footer BREAKING CHANGE: write BREAKING CHANGE: and what breaks",
        ])
        |> or_fail_with("Expected a problem of each rule")
      }),
      it("passes a message of the snippet", fn() {
        // Act
        let problems =
          run_rules(
            "feat(api)!: drop the v1 routes\n\nThe v1 routes are gone.\n\nBREAKING CHANGE: v1 is gone\nRefs: #12",
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
    ]),
    group("the lines of the body", [
      it("numbers each line after the title and the empty line", fn() {
        // Act
        let lines = get_body_lines(built("a\n\nb", EmptyLineBelowTitle))

        // Assert
        lines
        |> should
        |> be_equal([
          BodyLine(line: 3, text: "a"),
          BodyLine(line: 4, text: ""),
          BodyLine(line: 5, text: "b"),
        ])
        |> or_fail_with("Expected lines 3 to 5")
      }),
      it("numbers the lines from 2 when the body starts below the title", fn() {
        // Act
        let lines = get_body_lines(built("a", TextBelowTitle))

        // Assert
        lines
        |> should
        |> be_equal([BodyLine(line: 2, text: "a")])
        |> or_fail_with("Expected line 2")
      }),
      it("gives no lines for a message with only a title", fn() {
        // Act
        let lines = get_body_lines(built("", NothingBelowTitle))

        // Assert
        lines
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no lines")
      }),
      it("keeps the spaces of each line", fn() {
        // Act
        let lines = get_body_lines(built("  a \t", EmptyLineBelowTitle))

        // Assert
        lines
        |> should
        |> be_equal([BodyLine(line: 3, text: "  a \t")])
        |> or_fail_with("Expected the line as it is")
      }),
    ]),
    group("Git.BlankLineAfterTitle", [
      it("passes a message with only a title", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep the total",
            "",
            blank_line_after_title(),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a body after an empty line", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep the total",
            "The sum was wrong.",
            blank_line_after_title(),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a body that starts on the line below the title", fn() {
        // Act
        let problems =
          check_text_below(
            "fix(cart): keep the total",
            "The sum was wrong.",
            blank_line_after_title(),
          )

        // Assert
        problems
        |> should
        |> be_equal(["2: the line below the title is not empty: leave it empty"])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
    group("Git.BodyLineLength", [
      it("passes a line of the most characters", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "12345 7890 234567890",
            body_line_length(max: 20),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a longer line with its line number", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "Short.\n\nThe sum of the cart was wrong.",
            body_line_length(max: 20),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "5: the line has 30 characters, and the most is 20: break it",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a long line with no space, as a link", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "https://example.com/a/very/long/link/to/a/page",
            body_line_length(max: 20),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a long line with spaces only at its start", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "    https://example.com/a/very/long/link",
            body_line_length(max: 20),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reads each line, not the title", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep the total of the cart right",
            "",
            body_line_length(max: 20),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
    group("Git.RequiredFooter", [
      it("reports a token in another case when the case is exact", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nrefs: 12",
            required_footers(tokens: ["Refs"]) |> set_token_case(ExactCase),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes the token in its own case when the case is exact", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nRefs: 12",
            required_footers(tokens: ["Refs"]) |> set_token_case(ExactCase),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it(
        "says that the footer is in a last paragraph that starts with prose",
        fn() {
          // Act
          let problems =
            check_message(
              Commit,
              "fix(cart): keep",
              "The sum.\n\nMore words.\nRefs: 12",
              required_footers(tokens: ["Refs"]),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "6: the footer Refs is in a last paragraph that does not start with a footer: put an empty line above the footers",
          ])
          |> or_fail_with("Expected the lines and problems of the message")
        },
      ),
      it(
        "says nothing of the space for a token with no value after the colon",
        fn() {
          // Act
          let problems =
            check_message(
              Commit,
              "fix(cart): keep",
              "The sum.\n\nRefs:",
              required_footers(tokens: ["Refs"]),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
          ])
          |> or_fail_with("Expected the lines and problems of the message")
        },
      ),
      it("reads a longer token as another token", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nRefsx:12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it(
        "says that a footer in another case has no space after the colon",
        fn() {
          // Act
          let problems =
            check_message(
              Commit,
              "fix(cart): keep",
              "The sum.\n\nrefs:12",
              required_footers(tokens: ["Refs"]),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "5: the footer Refs has no space after the colon: write Refs: and its value",
          ])
          |> or_fail_with("Expected the lines and problems of the message")
        },
      ),
      it("passes a footer with a colon", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nRefs: DRM-12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a footer with a hash", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nRefs #12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes the footer among other footers", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nReviewed-by: Kim\nRefs: DRM-12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a footer whose value runs over two lines", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nNote: one\n  two\nRefs: DRM-12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a message with only a title", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("says that a footer above the last paragraph is not in it", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "Refs: DRM-12\n\nThe sum.",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "3: the footer Refs is not in the last paragraph: move it to the last paragraph",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a token with no value", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nRefs:",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("says that the footer has no space after the colon", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nRefs:12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "5: the footer Refs has no space after the colon: write Refs: and its value",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a token in another case, as the spec reads tokens", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nrefs: 12",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a last paragraph of prose that starts like a footer", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "fix(cart): keep",
            "The sum.\n\nNote that: the sum",
            required_footers(tokens: ["Refs"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the message has no footer Refs: write Refs: and its value in the last paragraph",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
    group("Git.BreakingChangeFooter", [
      it("gives one problem for a footer in lower case after the mark", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart)!: drop v1",
            "Why.\n\nbreaking change: v1 is gone",
            breaking_change_footer(footer: FooterNeeded),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "5: the footer token breaking change must be BREAKING CHANGE or BREAKING-CHANGE: write it in capitals",
        ])
        |> or_fail_with("Expected only the problem of the capitals")
      }),
      it("passes a mark with the footer", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart)!: drop v1",
            "Why.\n\nBREAKING CHANGE: v1 is gone",
            breaking_change_footer(footer: FooterNeeded),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a mark with the footer of a dash", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart)!: drop v1",
            "Why.\n\nBREAKING-CHANGE: v1 is gone",
            breaking_change_footer(footer: FooterNeeded),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a mark with no footer", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart)!: drop v1",
            "Why.",
            breaking_change_footer(footer: FooterNeeded),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title has the mark ! and the message has no footer BREAKING CHANGE: write BREAKING CHANGE: and what breaks",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a mark with no footer when the footer is optional", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart)!: drop v1",
            "Why.",
            breaking_change_footer(footer: FooterOptional),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports the token in lower case", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart): drop v1",
            "Why.\n\nbreaking change: v1 is gone",
            breaking_change_footer(footer: FooterOptional),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "5: the footer token breaking change must be BREAKING CHANGE or BREAKING-CHANGE: write it in capitals",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes the words in the middle of the body", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "feat(cart): drop v1",
            "A breaking change: v1 is gone.\n\nRefs: 12",
            breaking_change_footer(footer: FooterOptional),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reads no mark in a title that is not Conventional", fn() {
        // Act
        let problems =
          check_message(
            Commit,
            "Drop v1!: now",
            "",
            breaking_change_footer(footer: FooterNeeded),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
  ])
}

/// A message as Git keeps it: an empty line between the title and a body.
fn check_message(
  kind: MessageKind,
  title title: String,
  body body: String,
  rule rule: Rule,
) -> List(String) {
  let below_title = case body {
    "" -> NothingBelowTitle
    _ -> EmptyLineBelowTitle
  }
  run_message(
    Message(
      kind:,
      title:,
      body:,
      author: "",
      labels: None,
      comments: no_comments,
      below_title:,
    ),
    rule,
  )
}

/// A message whose body starts on the line below the title.
fn check_text_below(
  title title: String,
  body body: String,
  rule rule: Rule,
) -> List(String) {
  run_message(
    Message(
      kind: Commit,
      title:,
      body:,
      author: "",
      labels: None,
      comments: no_comments,
      below_title: TextBelowTitle,
    ),
    rule,
  )
}

fn run_message(message: Message, rule: Rule) -> List(String) {
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules([rule]),
  )
  |> map(fn(problem) {
    to_string(get_place(problem).0) <> ": " <> get_message(problem)
  })
}

fn built(body: String, below_title: LineBelowTitle) -> Message {
  Message(
    kind: Commit,
    title: "fix(cart): keep",
    body:,
    author: "",
    labels: None,
    comments: no_comments,
    below_title:,
  )
}

fn run_rules(text: String) -> List(String) {
  let message = create_message(kind: Commit, text:)
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules(get_rules(get_body_standards())),
  )
  |> map(fn(problem) {
    to_string(get_place(problem).0) <> ": " <> get_message(problem)
  })
}
