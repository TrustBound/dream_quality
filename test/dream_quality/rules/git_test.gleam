//// The rules of Git messages: the title and the sections of a commit, the
//// name of a branch and the labels of a pull request. The lists come from
//// the team, so these tests use the lists of a shop.

import dream_quality.{
  BranchName, Commit, FixupCommit, MergeCommit, Message, PullRequest,
  SourceMessage, no_comments, run_rules_on_messages,
}
import dream_quality/rules/git.{
  NeedsScope, OptionalScope, branch_prefixes, commit_sections, commit_title,
  pull_request_labels,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  GitRulesStandards, PullRequestLabels, RootedStandards, run_in_vm,
}
import fixtures/git_branches.{run_git, start_repository}
import fixtures/init_folders.{save_nested}
import fixtures/message_rules.{get_message}
import fixtures/packages.{create_package_with}
import fixtures/rule_examples.{get_shown_report}
import gleam/list.{map}
import gleam/option.{None, Some}
import gleam/string.{contains}

pub fn tests() -> TestSuite {
  describe("the rules of Git messages", [
    group("the title of a commit", [
      it("passes the correct example of a commit in the standards", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(DRM-123): keep the folder's excludes when a rule sets only severity",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(
              types: [
                "feat",
                "fix",
                "docs",
                "refactor",
                "test",
                "perf",
                "build",
                "ci",
                "chore",
              ],
              scope: NeedsScope,
            ),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a title with a type, a scope and a text", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(DRM-12): keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a breaking change with the mark after the scope", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "feat(cart)!: drop the old total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a breaking change with the mark before the scope", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "feat!(cart): drop the old total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a scope with a slash", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(web/cart): keep the total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a scope with a space", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(the cart): keep the total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a scope with parentheses inside", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(cart(v2)): keep the total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a scope with a colon and a space inside", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(a: b): keep the total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a text with two spaces after the colon", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(cart):  keep the total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a title that Git wrote for a revert", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "Revert \"feat(x): y\"",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a title that Git wrote for a revert of a revert", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "Reapply \"feat(x): y\"",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a type that starts with another type of the list", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "feature(cart): keep it",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "feature"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a title with no scope when the scope is optional", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix: keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: OptionalScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it(
        "passes a breaking change with no scope when the scope is optional",
        fn() {
          // Arrange
          let message =
            Message(
              kind: Commit,
              title: "feat!: drop the old total",
              body: "",
              author: "",
              labels: None,
              comments: no_comments,
            )

          // Act
          let problems =
            run_rules_on_messages([SourceMessage(place: "message", message:)], [
              commit_title(types: ["feat", "fix", "docs"], scope: OptionalScope),
            ])

          // Assert
          map(problems, get_message)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected the problems of the message")
        },
      ),
      it("reports a title with no scope when the scope is needed", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix: keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a type that is not on the list", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "chore(cart): tidy",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a type with a capital", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "Fix(cart): keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a title that is only the type", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: OptionalScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type: text or type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a title with no text after the colon", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(DRM-1):",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a title with only spaces after the colon", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(DRM-1):   ",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a tab in place of the space after the colon", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(cart):\tkeep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports an empty scope", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(): keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a scope that does not close", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(cart: keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a sign before the type", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "✨ feat(cart): add it",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a space between the type and the scope", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix (cart): keep the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a revert that a person wrote with no quote", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "Revert the cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a merge commit, which has a kind of its own", fn() {
        // Arrange
        let message =
          Message(
            kind: MergeCommit,
            title: "Merge branch 'feature/cart'",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a fixup commit, which has a kind of its own", fn() {
        // Arrange
        let message =
          Message(
            kind: FixupCommit,
            title: "fixup! fix(cart): keep it",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
    ]),
    group("the sections of a commit", [
      it("passes the correct example of a commit in the standards", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(DRM-123): keep the folder's excludes when a rule sets only severity",
            body: "## Why This Change Was Made
- A user who set one severity got offenses in files that they had excluded.

## What Was Changed
- setting_exclude uses the folder's list when the rule has none of its own.

## Note to Future Engineer
- An empty list on a rule means \"not set\".",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
              "## Note to Future Engineer",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a text with each heading", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: "## Why This Change Was Made\n- a\n\n## What Was Changed\n- b",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a heading with spaces at its end", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: "## Why This Change Was Made  \n## What Was Changed\t",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes headings in another order", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: "## What Was Changed\n## Why This Change Was Made",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a revert that Git wrote", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "Revert \"fix(x): y\"",
            body: "This reverts commit 1a2b3c.",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports each heading that the text does not have", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the text has no line \"## Why This Change Was Made\": add the section with that heading",
          "the text has no line \"## What Was Changed\": add the section with that heading",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a heading of another level", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: "### Why This Change Was Made\n## What Was Changed",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the text has no line \"## Why This Change Was Made\": add the section with that heading",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a heading with spaces before it", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: " ## Why This Change Was Made\n## What Was Changed",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the text has no line \"## Why This Change Was Made\": add the section with that heading",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a heading that is only inside a line", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(x): y",
            body: "See ## Why This Change Was Made\n## What Was Changed",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the text has no line \"## Why This Change Was Made\": add the section with that heading",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a heading that is only in the title", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "## Why This Change Was Made",
            body: "## What Was Changed",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            commit_sections([
              "## Why This Change Was Made",
              "## What Was Changed",
            ]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the text has no line \"## Why This Change Was Made\": add the section with that heading",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
    ]),
    group("the name of a branch", [
      it("passes a name with a prefix and a name", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "feature/cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a base branch", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "main",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a name with more folders after the prefix", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "fix/cart/total",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a prefix with nothing after it", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "feature/",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the branch feature/ does not start with feature/ or fix/ and a name: rename it",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a name with no prefix", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the branch cart does not start with feature/ or fix/ and a name: rename it",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a prefix with a capital", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "Feature/cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the branch Feature/cart does not start with feature/ or fix/ and a name: rename it",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a prefix with no slash", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "feature-cart",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the branch feature-cart does not start with feature/ or fix/ and a name: rename it",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a name that only holds a base branch", fn() {
        // Arrange
        let message =
          Message(
            kind: BranchName,
            title: "main-old",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            branch_prefixes(["feature/", "fix/"], base: ["main"]),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the branch main-old does not start with feature/ or fix/ and a name: rename it",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
    ]),
    group("the labels of a pull request", [
      it("passes a pull request with a label", fn() {
        // Arrange
        let message =
          Message(
            kind: PullRequest,
            title: "fix: x",
            body: "",
            author: "",
            labels: Some(["bug"]),
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            pull_request_labels(),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("passes a pull request whose file has no labels", fn() {
        // Arrange
        let message =
          Message(
            kind: PullRequest,
            title: "fix: x",
            body: "",
            author: "",
            labels: None,
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            pull_request_labels(),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the message")
      }),
      it("reports a pull request with no label", fn() {
        // Arrange
        let message =
          Message(
            kind: PullRequest,
            title: "fix: x",
            body: "",
            author: "",
            labels: Some([]),
            comments: no_comments,
          )

        // Act
        let problems =
          run_rules_on_messages([SourceMessage(place: "message", message:)], [
            pull_request_labels(),
          ])

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([
          "the pull request has no label: add the labels that describe the change",
        ])
        |> or_fail_with("Expected the problems of the message")
      }),
    ]),
    group("the headings that Git removes", [
      it(
        "passes headings with spaces at their end under the cleanup whitespace",
        fn() {
          // Arrange
          let root =
            create_package_with("git-sections-spaces", [
              #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
            ])
          start_repository(root)
          run_git(root, ["config", "commit.cleanup", "whitespace"])
          save_nested(
            root <> "/msg.txt",
            "feat(cart): update the total\n\n## Why  \n- It was wrong.\n\n## What\t\n- The sum.\n",
          )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt"],
              standards: GitRulesStandards(root:),
            )

          // Assert
          #(outcome.exit_code, outcome.output)
          |> should
          |> be_equal(#(0, "No problems."))
          |> or_fail_with(
            "Expected the headings with spaces at their end to pass",
          )
        },
      ),
    ]),
    group("the report of the example in the docs", [
      it("shows the report of the example of the Git rules", fn() {
        // Arrange
        let root =
          create_package_with("git-rules-example", [
            #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "whitespace"])
        save_nested(
          root <> "/msg.txt",
          "update the cart\n\n## Why\n- The total was wrong.\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: GitRulesStandards(root:),
          )

        // Assert
        Ok(#(outcome.exit_code, outcome.output))
        |> should
        |> be_equal(get_shown_report("git_rules", 1))
        |> or_fail_with("Expected git_rules.txt with exit code 1")
      }),
    ]),
    group("the labels in the file of a pull request", [
      it("reports a file of GitHub with no label", fn() {
        // Arrange
        let root =
          create_package_with("git-pr-labels-0", [
            #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        start_repository(root)
        save_nested(
          root <> "/pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Why\", \"labels\": []}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: RootedStandards(rules: [PullRequestLabels], root:),
          )

        // Assert
        #(
          outcome.exit_code,
          outcome.output |> contains("the pull request has no label"),
        )
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the exit code and the report of the labels")
      }),
      it("passes a file of GitHub with a label", fn() {
        // Arrange
        let root =
          create_package_with("git-pr-labels-1", [
            #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        start_repository(root)
        save_nested(
          root <> "/pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Why\", \"labels\": [{\"name\": \"bug\", \"color\": \"d73a4a\"}]}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: RootedStandards(rules: [PullRequestLabels], root:),
          )

        // Assert
        #(
          outcome.exit_code,
          outcome.output |> contains("the pull request has no label"),
        )
        |> should
        |> be_equal(#(0, False))
        |> or_fail_with("Expected the exit code and the report of the labels")
      }),
      it("passes a file with no labels, whose labels nobody knows", fn() {
        // Arrange
        let root =
          create_package_with("git-pr-labels-2", [
            #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        start_repository(root)
        save_nested(
          root <> "/pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Why\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: RootedStandards(rules: [PullRequestLabels], root:),
          )

        // Assert
        #(
          outcome.exit_code,
          outcome.output |> contains("the pull request has no label"),
        )
        |> should
        |> be_equal(#(0, False))
        |> or_fail_with("Expected the exit code and the report of the labels")
      }),
    ]),
  ])
}
