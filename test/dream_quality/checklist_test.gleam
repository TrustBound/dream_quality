//// The checklist: the rules that a reader checks, the template of a pull
//// request that holds their items, the two rules of its boxes, and the
//// checklist of a commit with the word `message`.

import dream_quality.{
  ExampleUnparseable, create_example, get_name, get_reader_fix, get_reader_good,
  get_reader_steps, is_reader_check, set_examples, set_severity, validate_rules,
}
import dream_quality/rules/code.{no_panic}
import dream_quality/severity.{Off}
import dream_quality/standards.{
  AtEachCommit, InPullRequest, add_rule, create_standards, get_checklist_moment,
  get_checklist_template, get_rules,
}
import dream_test/matchers.{
  be_equal, be_ok, contain_string, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  ChecklistElsewhereStandards, ChecklistStandards, CommitChecklistStandards,
  PlainCommitChecklistStandards, Printed, run_in_vm, run_in_vm_with,
}
import fixtures/git_branches.{commit_all, read_commit, run_git}
import fixtures/init_folders.{save_nested}
import fixtures/packages.{create_read_only_folder, get_current_directory}
import fixtures/projects.{
  create_package_with, save_failing_program, start_empty_repository,
  start_repository,
}
import glance.{UnexpectedToken}
import gleam/list.{map}
import gleam/string.{contains, starts_with}
import glexer.{Position}
import glexer/token.{Pub}
import simplifile.{Enoent, describe_error, is_file, read}
import snippets/doc/reader_rule.{
  ask_at_each_commit, comments_are_true, get_answers, get_moment, get_steps,
  get_template, is_checked_by_reader,
}

pub fn tests() -> TestSuite {
  describe("the checklist", [
    group("the standards", [
      it("adds the rules of the boxes for an item in the pull request", fn() {
        // Arrange
        let standards = create_standards() |> add_rule(comments_are_true())

        // Act
        let names = map(get_rules(standards), get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused", "Docs.CommentsAreTrue", "Checklist.MissingBox",
          "Checklist.OpenBox",
        ])
        |> or_fail_with("Expected the two rules of the boxes at the end")
      }),
      it("adds no rule of the boxes when the checklist is at each commit", fn() {
        // Arrange
        let standards = ask_at_each_commit()

        // Act
        let names = map(get_rules(standards), get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused", "Docs.CommentsAreTrue",
        ])
        |> or_fail_with("Expected no rule of the boxes")
      }),
      it("adds no rule of the boxes for an item that is off", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(comments_are_true() |> set_severity(Off))

        // Act
        let names = map(get_rules(standards), get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused", "Docs.CommentsAreTrue",
        ])
        |> or_fail_with("Expected no rule of the boxes")
      }),
      it("adds no rule of the boxes with no item", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let names = map(get_rules(standards), get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused",
        ])
        |> or_fail_with("Expected only the rules of the exceptions")
      }),
      it("asks for the checklist in the pull request by default", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let moment = get_checklist_moment(standards)

        // Assert
        moment
        |> should
        |> be_equal(InPullRequest)
        |> or_fail_with("Expected InPullRequest")
      }),
      it("keeps the moment that set_checklist_moment sets", fn() {
        // Arrange
        let expected = AtEachCommit

        // Act
        let moment = get_moment()

        // Assert
        moment
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected AtEachCommit")
      }),
      it("writes the template where GitHub reads it by default", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let template = get_checklist_template(standards)

        // Assert
        template
        |> should
        |> be_equal(".github/pull_request_template.md")
        |> or_fail_with("Expected the place of GitHub")
      }),
      it("keeps the template that set_checklist_template sets", fn() {
        // Arrange
        let expected = "docs/pull_request_template.md"

        // Act
        let template = get_template()

        // Assert
        template
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the template of the standards")
      }),
    ]),
    group("a rule that a reader checks", [
      it("is checked by a reader", fn() {
        // Arrange
        let expected = True

        // Act
        let checked = is_checked_by_reader()

        // Assert
        checked
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected a check by a reader")
      }),
      it("gives its steps in order", fn() {
        // Arrange
        let expected = [
          "Open each function that you changed, and read its comment next to its body.",
          "For each thing that the comment states, find the line that does it.",
        ]

        // Act
        let steps = get_steps()

        // Assert
        steps
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the two steps")
      }),
      it("gives what good looks like and what to do if not", fn() {
        // Arrange
        let expected = #(
          "Each statement has a line that does it.",
          "Correct the comment. If the code is wrong, correct the code.",
        )

        // Act
        let answers = get_answers()

        // Assert
        answers
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the good and the fix")
      }),
      it("says that a reader does not check a rule of the tool", fn() {
        // Arrange
        let rule = no_panic()

        // Act
        let checked = is_reader_check(rule)

        // Assert
        checked
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no check by a reader")
      }),
      it("gives no step, no good and no fix for a rule of the tool", fn() {
        // Arrange
        let rule = no_panic()

        // Act
        let parts = #(
          get_reader_steps(rule),
          get_reader_good(rule),
          get_reader_fix(rule),
        )

        // Assert
        parts
        |> should
        |> be_equal(#([], "", ""))
        |> or_fail_with("Expected nothing")
      }),
      it("accepts examples that no tool can check", fn() {
        // Arrange
        let rule =
          comments_are_true()
          |> set_examples([
            create_example(
              path: "src/shop.gleam",
              bad: "/// Gives 2.\npub fn one() { 1 }",
              good: "/// Gives 1.\npub fn one() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected no problem of the examples")
      }),
      it(
        "still reports an example of a rule of the tool that does not parse",
        fn() {
          // Arrange
          let rule =
            no_panic()
            |> set_examples([
              create_example(
                path: "src/shop.gleam",
                bad: "pub fn {",
                good: "pub fn one() { 1 }",
              ),
            ])

          // Act
          let checked = validate_rules([rule])

          // Assert
          checked
          |> should
          |> be_equal(
            Error([
              ExampleUnparseable(
                rule: "Lint.NoPanic",
                path: "src/shop.gleam",
                cause: UnexpectedToken(Pub, Position(0)),
              ),
            ]),
          )
          |> or_fail_with("Expected the example that does not parse")
        },
      ),
    ]),
    group("the template", [
      it("writes the checklist into a new template of a pull request", fn() {
        // Arrange
        let root =
          create_package_with("cl-new", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> ".github/pull_request_template.md")
        |> should
        |> be_ok()
        |> contain_string(
          "- [ ] **Comments say what the code does.**\n  <details><summary>How to check</summary>\n\n  1. Open each function that you changed, and read its comment next to its body.\n  2. For each thing that the comment states, find the line that does it.\n\n  **Good:** Each statement has a line that does it.\n\n  **If not:** Correct the comment. If the code is wrong, correct the code.\n\n  </details>",
        )
        |> or_fail_with(
          "Expected .github/pull_request_template.md to hold: - [ ] **Comments say what the code does.**\n  <details><summary>How to check</summary>\n\n  1. Open each function that you changed, and read its comment next to its body.\n  2. For each thing that the comment states, find the line that does it.\n\n  **Good:** Each statement has a line that does it.\n\n  **If not:** Correct the comment. If the code is wrong, correct the code.\n\n  </details>",
        )
      }),
      it("says in the template that a tick needs the check", fn() {
        // Arrange
        let root =
          create_package_with("cl-promise", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> ".github/pull_request_template.md")
        |> should
        |> be_ok()
        |> contain_string("**Do not tick a box unless you did the check.")
        |> or_fail_with(
          "Expected .github/pull_request_template.md to hold: **Do not tick a box unless you did the check.",
        )
      }),
      it("passes a full run that writes a new template", fn() {
        // Arrange
        let root =
          create_package_with("cl-new-code", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("keeps the text of the team around the markers of the template", fn() {
        // Arrange
        let root =
          create_package_with("cl-keep", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        save_nested(
          root <> "/" <> ".github/pull_request_template.md",
          "Our own words.\n\n<!-- dream_quality:start -->\nold\n<!-- dream_quality:end -->\n\nOur last words.\n",
        )

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> ".github/pull_request_template.md")
        |> should
        |> be_ok()
        |> contain_string(
          "Our own words.\n\n<!-- dream_quality:start -->\n\n## Checklist",
        )
        |> or_fail_with(
          "Expected .github/pull_request_template.md to hold: Our own words.\n\n<!-- dream_quality:start -->\n\n## Checklist",
        )
      }),
      it("keeps the text of the team after the markers of the template", fn() {
        // Arrange
        let root =
          create_package_with("cl-keep-end", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        save_nested(
          root <> "/" <> ".github/pull_request_template.md",
          "Our own words.\n\n<!-- dream_quality:start -->\nold\n<!-- dream_quality:end -->\n\nOur last words.\n",
        )

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> ".github/pull_request_template.md")
        |> should
        |> be_ok()
        |> contain_string(
          "</details>\n\n<!-- dream_quality:end -->\n\nOur last words.\n",
        )
        |> or_fail_with(
          "Expected .github/pull_request_template.md to hold: </details>\n\n<!-- dream_quality:end -->\n\nOur last words.\n",
        )
      }),
      it("stops for a template with no markers", fn() {
        // Arrange
        let root =
          create_package_with("cl-no-markers", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        save_nested(
          root <> "/" <> ".github/pull_request_template.md",
          "Our own words.\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          ".github/pull_request_template.md: this file does not have both markers, so the run did not change it",
        )
        |> or_fail_with(
          "Expected: .github/pull_request_template.md: this file does not have both markers, so the run did not change it",
        )
      }),
      it("leaves a template with no markers as it is", fn() {
        // Arrange
        let root =
          create_package_with("cl-no-markers-file", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        save_nested(
          root <> "/" <> ".github/pull_request_template.md",
          "Our own words.\n",
        )

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> ".github/pull_request_template.md")
        |> should
        |> be_ok()
        |> contain_string("Our own words.\n")
        |> or_fail_with(
          "Expected .github/pull_request_template.md to hold: Our own words.\n",
        )
      }),
      it("stops when it cannot make the folder of the template", fn() {
        // Arrange
        let root =
          create_package_with("cl-folder-lock", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        create_read_only_folder(root <> "/docs")

        // Act
        let outcome =
          run_in_vm(
            arguments: [],
            standards: ChecklistElsewhereStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("names the template whose folder it cannot make", fn() {
        // Arrange
        let root =
          create_package_with("cl-folder-lock-text", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        create_read_only_folder(root <> "/docs")

        // Act
        let outcome =
          run_in_vm(
            arguments: [],
            standards: ChecklistElsewhereStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("docs/github/pr.md: the run cannot write this file: ")
        |> or_fail_with(
          "Expected: docs/github/pr.md: the run cannot write this file: ",
        )
      }),
      it("writes the template at the path of set_checklist_template", fn() {
        // Arrange
        let root =
          create_package_with("cl-path", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let _outcome =
          run_in_vm(
            arguments: [],
            standards: ChecklistElsewhereStandards(root:),
          )

        // Assert
        read(root <> "/" <> "docs/github/pr.md")
        |> should
        |> be_ok()
        |> contain_string("## Checklist")
        |> or_fail_with("Expected docs/github/pr.md to hold: ## Checklist")
      }),
      it("writes no template when the checklist is at each commit", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-none", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: CommitChecklistStandards(root:))

        // Assert
        is_file(root <> "/" <> ".github/pull_request_template.md")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no file .github/pull_request_template.md")
      }),
      it("names the template in the files that --hook-lines saves", fn() {
        // Arrange
        let root =
          create_package_with("cl-saved", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["--hook-lines=" <> root <> "/result.txt"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        read(root <> "/" <> "result.txt")
        |> should
        |> be_equal(Ok(
          "dream_quality result\nfile build/test-cli-cl-saved/STANDARDS.md\nfile build/test-cli-cl-saved/.github/pull_request_template.md\nfile build/test-cli-cl-saved/standards_baseline\nchecklist pull-request\n",
        ))
        |> or_fail_with("Expected the whole of result.txt")
      }),
      it("shows the steps of an item in STANDARDS.md", fn() {
        // Arrange
        let root =
          create_package_with("cl-document", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> "STANDARDS.md")
        |> should
        |> be_ok()
        |> contain_string(
          "**How to check:**\n\n1. Open each function that you changed, and read its comment next to its body.\n2. For each thing that the comment states, find the line that does it.\n\n**Good:** Each statement has a line that does it.\n\n**If not:** Correct the comment. If the code is wrong, correct the code.",
        )
        |> or_fail_with(
          "Expected STANDARDS.md to hold: **How to check:**\n\n1. Open each function that you changed, and read its comment next to its body.\n2. For each thing that the comment states, find the line that does it.\n\n**Good:** Each statement has a line that does it.\n\n**If not:** Correct the comment. If the code is wrong, correct the code.",
        )
      }),
      it("says in STANDARDS.md that a reader checks an item", fn() {
        // Arrange
        let root =
          create_package_with("cl-document-reader", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let _outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        read(root <> "/" <> "STANDARDS.md")
        |> should
        |> be_ok()
        |> contain_string(
          "*A reader checks it, with the checklist · only in `src/**`*",
        )
        |> or_fail_with(
          "Expected STANDARDS.md to hold: *A reader checks it, with the checklist · only in `src/**`*",
        )
      }),
    ]),
    group("the boxes in a pull request", [
      it("passes a pull request whose box has a tick", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-ticked", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Why\\n\\n- [x] **Comments say what the code does.**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("passes a box with a capital X", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-capital", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"- [X] **Comments say what the code does.** (10.1)\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("passes a pull request with Windows line ends", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-crlf", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Why\\r\\n\\r\\n* [x] **Comments say what the code does.**\\r\\n\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("names the line of an open box", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-open", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Why\\n\\n- [ ] **Comments say what the code does.**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "pull request:5:1: [Checklist.OpenBox] the box of \"Comments say what the code does.\" has no tick: do its check, then tick it",
        )
        |> or_fail_with(
          "Expected: pull request:5:1: [Checklist.OpenBox] the box of \"Comments say what the code does.\" has no tick: do its check, then tick it",
        )
      }),
      it("fails a pull request with an open box", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-open-code", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"- [ ] **Comments say what the code does.**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("names the item that the text has no box for", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-missing", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"Our own text.\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "pull request:1:1: [Checklist.MissingBox] the text has no box for \"Comments say what the code does.\": copy the checklist of the pull request template into it",
        )
        |> or_fail_with(
          "Expected: pull request:1:1: [Checklist.MissingBox] the text has no box for \"Comments say what the code does.\": copy the checklist of the pull request template into it",
        )
      }),
      it("fails a pull request with no body", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-null", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": null}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("reads no box inside a fenced code block", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-fence", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"```\\n- [x] **Comments say what the code does.**\\n```\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("[Checklist.MissingBox]")
        |> or_fail_with("Expected: [Checklist.MissingBox]")
      }),
      it("reads no box inside a fence of tildes", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-tilde", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"~~~markdown\\n- [x] **Comments say what the code does.**\\n~~~\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("[Checklist.MissingBox]")
        |> or_fail_with("Expected: [Checklist.MissingBox]")
      }),
      it("reads a box after a closed code block", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-after-fence", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"```\\ncode\\n```\\n- [x] **Comments say what the code does.**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads no box whose title has no closing stars", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-no-stars", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"- [x] **Comments say what the code does.\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("[Checklist.MissingBox]")
        |> or_fail_with("Expected: [Checklist.MissingBox]")
      }),
      it("reads no box with another sign in it", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-other-sign", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"- [v] **Comments say what the code does.**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("[Checklist.MissingBox]")
        |> or_fail_with("Expected: [Checklist.MissingBox]")
      }),
      it("lets an open box of no item pass", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-other-item", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"- [x] **Comments say what the code does.**\\n- [ ] **Our own step**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("fails an open box when another box of the item has a tick", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-two", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": \"- [x] **Comments say what the code does.**\\n- [ ] **Comments say what the code does.**\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("pull request:4:1: [Checklist.OpenBox]")
        |> or_fail_with("Expected: pull request:4:1: [Checklist.OpenBox]")
      }),
      it("reads no pull request with no --pull-request", fn() {
        // Arrange
        let root =
          create_package_with("cl-pr-none", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: ChecklistStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("explains the items of the rule of open boxes", fn() {
        // Arrange
        let root =
          create_package_with("cl-explain-box", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["explain", "Checklist.OpenBox"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "items = Comments say what the code does.: The title of each item of the checklist.",
        )
        |> or_fail_with(
          "Expected: items = Comments say what the code does.: The title of each item of the checklist.",
        )
      }),
      it("explains the steps of an item", fn() {
        // Arrange
        let root =
          create_package_with("cl-explain-item", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["explain", "Docs.CommentsAreTrue"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "Docs.CommentsAreTrue: error, checked by a reader, with the checklist\nComments say what the code does.\nStep 1: Open each function",
        )
        |> or_fail_with(
          "Expected: Docs.CommentsAreTrue: error, checked by a reader, with the checklist\nComments say what the code does.\nStep 1: Open each function",
        )
      }),
      it("gives the input reader to an item in SARIF", fn() {
        // Arrange
        let root =
          create_package_with("cl-sarif", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--reporter=sarif"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("\"input\":\"reader\"")
        |> or_fail_with("Expected: \"input\":\"reader\"")
      }),
    ]),
    group("the checklist of a commit", [
      it(
        "reports a missing commit message once when the checklist is enabled",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-no-message", [
              #("README.md", "# Shop\n"),
            ])
          start_repository(root)
          let file = root <> "/missing.txt"
          let expected =
            Printed(
              exit_code: 2,
              output: "message cannot read "
                <> file
                <> ": "
                <> describe_error(Enoent),
              errors: "",
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", file],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected one diagnostic with the file and the cause")
        },
      ),
      it("reports why Git could not read the current commit tree", fn() {
        // Arrange
        let root =
          create_package_with("cl-failed-tree", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        start_repository(root)
        let tree = read_commit(root, "HEAD^{tree}")
        save_nested(root <> "/msg.txt", "fix: the price\n")
        let environment =
          save_failing_program(
            "build/test-cli-cl-failed-tree-bin",
            program: "git",
            failing: "rev-parse -q --verify HEAD^{tree}",
            exit_code: 128,
            output: "no tree",
          )
        let expected =
          Printed(
            exit_code: 2,
            output: "Off: Lint.NoPanic\nNo problems.\ngit rev-parse -q --verify HEAD^{tree} in "
              <> get_current_directory()
              <> "/"
              <> root
              <> " ended with the exit code 128: no tree",
            errors: "",
          )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["message", root <> "/msg.txt", "--tree=" <> tree],
            standards: CommitChecklistStandards(root:),
            environment:,
          )

        // Assert
        outcome
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the exact command response")
      }),
      it(
        "reports why Git could not create the empty tree for the first commit",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-failed-empty", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          start_repository(root)
          let tree = read_commit(root, "HEAD^{tree}")
          run_git(root, ["update-ref", "-d", "HEAD"])
          save_nested(root <> "/msg.txt", "fix: the price\n")
          let environment =
            save_failing_program(
              "build/test-cli-cl-failed-empty-bin",
              program: "git",
              failing: "hash-object -t tree /dev/null",
              exit_code: 128,
              output: "no empty tree",
            )
          let expected =
            Printed(
              exit_code: 2,
              output: "Off: Lint.NoPanic\nNo problems.\nno empty tree",
              errors: "",
            )

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["message", root <> "/msg.txt", "--tree=" <> tree],
              standards: CommitChecklistStandards(root:),
              environment:,
            )

          // Assert
          outcome
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the exact command response")
        },
      ),
      it("shows the items that fit the staged files", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-items", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "\n\nThe checklist of this commit:\n\nComments say what the code does.\n  1. Open each function that you changed, and read its comment next to its body.\n  2. For each thing that the comment states, find the line that does it.\n  Good: Each statement has a line that does it.\n  If not: Correct the comment. If the code is wrong, correct the code.\n\nDo these checks. Then add the line Checklist: done to the message.",
        )
        |> or_fail_with(
          "Expected: \n\nThe checklist of this commit:\n\nComments say what the code does.\n  1. Open each function that you changed, and read its comment next to its body.\n  2. For each thing that the comment states, find the line that does it.\n  Good: Each statement has a line that does it.\n  If not: Correct the comment. If the code is wrong, correct the code.\n\nDo these checks. Then add the line Checklist: done to the message.",
        )
      }),
      it(
        "shows the items of the files that the tree of --tree changes, not of the index",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-tree", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          save_nested(
            root <> "/" <> "src/shop.gleam",
            "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
          )
          run_git(root, ["add", "-A"])
          commit_all(root)
          let tree = read_commit(root, "HEAD^{tree}")
          run_git(root, ["reset", "--quiet", "--soft", "HEAD~1"])
          run_git(root, ["reset", "--quiet"])
          save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt", "--tree=" <> tree],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          contains(outcome.output, "The checklist of this commit:")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the checklist to follow the tree of --tree")
        },
      ),
      it(
        "compares the tree of --tree with an empty tree before the first commit",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-tree-first", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          let tree = read_commit(root, "HEAD^{tree}")
          run_git(root, ["update-ref", "-d", "HEAD"])
          save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt", "--tree=" <> tree],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          #(
            outcome.exit_code,
            contains(outcome.output, "The checklist of this commit:"),
          )
          |> should
          |> be_equal(#(1, True))
          |> or_fail_with("Expected the checklist of each file of the tree")
        },
      ),
      it("puts the checklist in the place of a report of no problems", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-tree-plain", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        commit_all(root)
        let tree = read_commit(root, "HEAD^{tree}")
        run_git(root, ["reset", "--quiet", "--soft", "HEAD~1"])
        run_git(root, ["reset", "--quiet"])
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt", "--tree=" <> tree],
            standards: PlainCommitChecklistStandards(root:),
          )

        // Assert
        starts_with(outcome.output, "The checklist of this commit:")
        |> should
        |> be_equal(True)
        |> or_fail_with(
          "Expected the checklist with no line of no problems before it",
        )
      }),
      it(
        "shows no item when the tree of --tree is the tree of HEAD, whatever the index has",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-tree-same", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          save_nested(
            root <> "/" <> "src/shop.gleam",
            "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
          )
          run_git(root, ["add", "-A"])
          let tree = read_commit(root, "HEAD^{tree}")
          save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt", "--tree=" <> tree],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          contains(outcome.output, "The checklist of this commit:")
          |> should
          |> be_equal(False)
          |> or_fail_with("Expected the checklist to follow the tree of --tree")
        },
      ),
      it(
        "fails a commit whose message does not say that the checklist is done",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-code", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          save_nested(
            root <> "/" <> "src/shop.gleam",
            "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
          )
          run_git(root, ["add", "-A"])
          save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt"],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected exit code 1")
        },
      ),
      it("stops when Git cannot list the staged files", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-bad-index", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> ".git/index", "not an index\n")
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("says that it cannot read the staged files", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-bad-index-text", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> ".git/index", "not an index\n")
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "the checklist cannot read the staged files from Git: ",
        )
        |> or_fail_with(
          "Expected: the checklist cannot read the staged files from Git: ",
        )
      }),
      it("passes a message with the line Checklist: done", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-done", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n\nChecklist: done\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("passes the line Checklist: done with spaces after it", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-spaces", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n\nChecklist: done   \n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads no line Checklist: done in other capitals", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-capitals", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n\nchecklist: done\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("reads no line Checklist: done in a comment line", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-comment", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n# Checklist: done\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("reads no line Checklist: done below the scissors line", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-scissors", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.editor", "vi"])
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n# ------------------------ >8 ------------------------\nChecklist: done\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("shows no item that fits no staged file", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-docs", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(root <> "/" <> "README.md", "# Shop, again\n")
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> "msg.txt", "fix: the readme\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("shows no item for a file that is not staged", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-unstaged", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("shows no checklist when it is in the pull request", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-pr", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: ChecklistStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("saves the line checklist commit when only the checklist fails", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-saved", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let _outcome =
          run_in_vm(
            arguments: [
              "message",
              root <> "/msg.txt",
              "--hook-lines=" <> root <> "/result.txt",
            ],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        read(root <> "/" <> "result.txt")
        |> should
        |> be_equal(Ok(
          "dream_quality result\nfile build/test-cli-cl-commit-saved/standards_baseline\nchecklist commit\n",
        ))
        |> or_fail_with("Expected the whole of result.txt")
      }),
      it("shows the checklist after a problem of the message", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-both", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> "msg.txt", "update\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("[Git.TitleForm]")
        |> or_fail_with("Expected: [Git.TitleForm]")
      }),
      it("shows the items after a problem of the message", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-both-items", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "src/shop.gleam",
          "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
        )
        run_git(root, ["add", "-A"])
        save_nested(root <> "/" <> "msg.txt", "update\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("The checklist of this commit:")
        |> or_fail_with("Expected: The checklist of this commit:")
      }),
      it(
        "saves no line checklist commit when the message has a problem too",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-both-saved", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          save_nested(
            root <> "/" <> "src/shop.gleam",
            "//// The shop.\n\npub fn price() -> Int {\n  2\n}\n",
          )
          run_git(root, ["add", "-A"])
          save_nested(root <> "/" <> "msg.txt", "update\n")

          // Act
          let _outcome =
            run_in_vm(
              arguments: [
                "message",
                root <> "/msg.txt",
                "--hook-lines=" <> root <> "/result.txt",
              ],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          read(root <> "/" <> "result.txt")
          |> should
          |> be_equal(Ok(
            "dream_quality result\nfile build/test-cli-cl-commit-both-saved/standards_baseline\n",
          ))
          |> or_fail_with("Expected the whole of result.txt")
        },
      ),
      it("stops when the package is in no Git repository", fn() {
        // Arrange
        let root =
          create_package_with("cl-commit-no-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("the checklist")
        |> or_fail_with("Expected: the checklist")
      }),
      it(
        "stops with exit code 2 when the package is in no Git repository",
        fn() {
          // Arrange
          let root =
            create_package_with("cl-commit-no-git-code", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt"],
              standards: CommitChecklistStandards(root:),
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(2)
          |> or_fail_with("Expected exit code 2")
        },
      ),
      it(
        "shows the items for a staged file of a package in a folder of the repository",
        fn() {
          // Arrange
          let top =
            create_package_with("cl-folder", [
              #("shop/gleam.toml", "name = \"shop\"\n"),
              #("shop/README.md", "# Shop\n"),
              #(
                "shop/src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
              #("msg.txt", "fix: the price\n"),
            ])
          start_empty_repository(top, branch: "main")
          run_git(top, ["add", "-A"])

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", top <> "/msg.txt"],
              standards: CommitChecklistStandards(root: top <> "/shop"),
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the checklist of the staged src/shop.gleam")
        },
      ),
      it(
        "shows no item for a staged file outside the folder of the package",
        fn() {
          // Arrange
          let top =
            create_package_with("cl-folder-outside", [
              #("shop/gleam.toml", "name = \"shop\"\n"),
              #("shop/README.md", "# Shop\n"),
              #(
                "shop/src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
              #("msg.txt", "fix: the price\n"),
            ])
          start_empty_repository(top, branch: "main")
          run_git(top, ["add", "--", "msg.txt", "gleam.toml"])
          save_nested(
            top <> "/lib1/src/other.gleam",
            "pub fn other() -> Int {\n  1\n}\n",
          )
          run_git(top, ["add", "--", "lib1/src/other.gleam"])

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", top <> "/msg.txt"],
              standards: CommitChecklistStandards(root: top <> "/shop"),
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with(
            "Expected no item for lib1/src/other.gleam, a folder as long as shop/",
          )
        },
      ),
    ]),
  ])
}
