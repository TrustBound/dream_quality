//// The rules of messages in a run of the command line: the commits that a
//// branch adds, the name of the branch, a pull request from a file, and
//// one commit message with the word `message`.

import dream_quality.{
  BadExampleNotReported, BranchName, Commit, EmptyLineBelowTitle, Message,
  NothingBelowTitle, Problem, SourceMessage, create_example, get_message_kinds,
  no_comments, run_rules_on_messages, set_examples, set_exceptions_allowed,
  set_severity, validate_rules,
}
import dream_quality/rules/code.{no_panic}
import dream_quality/rules/exceptions.{repeated}
import dream_quality/severity.{Off}
import dream_test/matchers.{
  be_equal, be_ok, contain_string, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  BranchNameStandards, MessageStandards, Printed, TitleStandards, run_in_vm,
  run_in_vm_with,
}
import fixtures/git_branches.{read_commit, run_git, run_rebase_with_conflict}
import fixtures/init_folders.{get_command_arguments, save_nested}
import fixtures/message_rules.{
  far_line, get_message, get_place, get_rule, no_todo_line, title_form,
}
import fixtures/packages.{get_current_directory}
import fixtures/projects.{
  create_package_with, save_failing_program, start_empty_repository,
  start_repository,
}
import fixtures/valid_rules.{create_valid_rules}
import glance.{Span}
import gleam/list.{length, map}
import gleam/option.{None}
import gleam/string.{contains, ends_with, slice, split, starts_with}
import simplifile.{
  Enoent, create_directory_all, delete, describe_error, set_permissions_octal,
}
import snippets/doc/branch_name_rule.{check_branch, get_branch_kinds}

pub fn tests() -> TestSuite {
  describe("the rules of messages", [
    group("the engine", [
      it("passes a branch whose name has the agreed start", fn() {
        // Arrange
        let name = "feature/cart"

        // Act
        let problems = check_branch(name)

        // Assert
        problems
        |> should
        |> be_ok
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("names the place of the message in a problem", fn() {
        // Arrange
        let name = "cart"

        // Act
        let problems = check_branch(name)

        // Assert
        problems
        |> should
        |> be_ok
        |> be_equal([
          Problem(
            suggestion: None,
            part: None,
            path: "branch cart",
            rule: "Git.BranchPrefix",
            severity: severity.Error,
            span: Span(start: 0, end: 0),
            line: 1,
            column: 1,
            message: "the name does not start with feature/ or fix/",
            code: "cart",
          ),
        ])
        |> or_fail_with("Expected the problem of the branch")
      }),
      it("gives the kinds of message that a rule reads", fn() {
        // Arrange
        let expected = [BranchName]

        // Act
        let kinds = get_branch_kinds()

        // Assert
        kinds
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected [BranchName]")
      }),
      it("gives no kind of message for a rule of files", fn() {
        // Arrange
        let rule = no_panic()

        // Act
        let kinds = get_message_kinds(rule)

        // Assert
        kinds
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no kind")
      }),
      it("gives a rule no message of a kind that it does not read", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "branch update",
            message: Message(
              kind: BranchName,
              title: "update",
              body: "",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: NothingBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages([message], create_valid_rules([title_form()]))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("gives a rule that is off no message", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "commit 1a2b3c4",
            message: Message(
              kind: Commit,
              title: "update",
              body: "",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: NothingBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages(
            [message],
            create_valid_rules([title_form() |> set_severity(Off)]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("names the line of the body that a finding names", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "commit 1a2b3c4",
            message: Message(
              kind: Commit,
              title: "fix: the price",
              body: "Why\nTODO later",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: EmptyLineBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages([message], create_valid_rules([no_todo_line()]))

        // Assert
        problems
        |> map(get_place)
        |> should
        |> be_equal([#(4, "TODO later")])
        |> or_fail_with("Expected line 4")
      }),
      it("names the title for a line outside the message", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "commit 1a2b3c4",
            message: Message(
              kind: Commit,
              title: "update",
              body: "",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: NothingBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages([message], create_valid_rules([far_line()]))

        // Assert
        problems
        |> map(get_place)
        |> should
        |> be_equal([#(1, "update"), #(1, "update")])
        |> or_fail_with("Expected the title for line 0 and line 9")
      }),
      it("reports a Nolint line for a rule that allows no exception", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "commit 1a2b3c4",
            message: Message(
              kind: Commit,
              title: "update",
              body: "Nolint: Git.TitleForm -- copied",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: EmptyLineBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages(
            [message],
            create_valid_rules([
              title_form() |> set_exceptions_allowed(False),
            ]),
          )

        // Assert
        problems
        |> map(get_message)
        |> should
        |> be_equal([
          "the title does not start with feat, fix or docs",
          "Git.TitleForm allows no exception in these standards, so this comment hides nothing: remove it, and change the code",
        ])
        |> or_fail_with("Expected the problem and the forbidden exception")
      }),
      it("reports a second Nolint line for one rule", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "commit 1a2b3c4",
            message: Message(
              kind: Commit,
              title: "update",
              body: "Nolint: Git.TitleForm -- copied\nNolint: Git.TitleForm -- again",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: EmptyLineBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages(
            [message],
            create_valid_rules([title_form(), repeated()]),
          )

        // Assert
        problems
        |> map(get_rule)
        |> should
        |> be_equal(["Exceptions.Repeated"])
        |> or_fail_with("Expected a repeated exception")
      }),
      it("reads a line with nolint in the middle as no exception", fn() {
        // Arrange
        let message =
          SourceMessage(
            place: "commit 1a2b3c4",
            message: Message(
              kind: Commit,
              title: "update",
              body: "See Nolint: Git.TitleForm -- copied",
              author: "",
              labels: None,
              comments: no_comments,
              below_title: EmptyLineBelowTitle,
            ),
          )

        // Act
        let problems =
          run_rules_on_messages([message], create_valid_rules([title_form()]))

        // Assert
        problems
        |> map(get_rule)
        |> should
        |> be_equal(["Git.TitleForm"])
        |> or_fail_with("Expected the problem")
      }),
      it("accepts the examples of a rule of messages", fn() {
        // Arrange
        let rule =
          title_form()
          |> set_examples([
            create_example(
              path: "commit",
              bad: "update",
              good: "fix: the price",
            ),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected the examples to pass")
      }),
      it("reports an example of a rule of messages that it does not find", fn() {
        // Arrange
        let rule =
          title_form()
          |> set_examples([
            create_example(
              path: "commit",
              bad: "fix: the price\n\nWhy",
              good: "docs: a",
            ),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(
          Error([BadExampleNotReported(rule: "Git.TitleForm", path: "commit")]),
        )
        |> or_fail_with("Expected the bad example")
      }),
    ]),
    group("a full run", [
      it("names the commit of a title in the wrong form", fn() {
        // Arrange
        let root =
          create_package_with("ms-title", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "[Git.TitleForm] the title does not start with feat, fix or docs",
        )
        |> or_fail_with(
          "Expected: [Git.TitleForm] the title does not start with feat, fix or docs",
        )
      }),
      it("fails a run for a title in the wrong form", fn() {
        // Arrange
        let root =
          create_package_with("ms-title-code", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("passes the commits of a branch in the right form", fn() {
        // Arrange
        let root =
          create_package_with("ms-good", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads each commit that the branch adds", fn() {
        // Arrange
        let root =
          create_package_with("ms-two", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "tidy",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string("Git.TitleForm, 2 errors")
        |> or_fail_with("Expected: Git.TitleForm, 2 errors")
      }),
      it("reads no commit of the base branch", fn() {
        // Arrange
        let root =
          create_package_with("ms-old", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads no branch name for rules that read no branch", fn() {
        // Arrange
        let root =
          create_package_with("ms-no-branch-rule", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome = run_in_vm(arguments: [], standards: TitleStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads no commit for rules that read only the branch name", fn() {
        // Arrange
        let root =
          create_package_with("ms-no-commit-rule", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BranchNameStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads no commit on the base branch", fn() {
        // Arrange
        let root =
          create_package_with("ms-main", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads no commit in a repository with no commit yet", fn() {
        // Arrange
        let root =
          create_package_with("ms-unborn", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_empty_repository(root, branch: "feature/cart")

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("does not give a merge commit to a rule of commits", fn() {
        // Arrange
        let root =
          create_package_with("ms-merge", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "fix/other"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: other",
        ])
        run_git(root, ["checkout", "--quiet", "main"])
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        run_git(root, ["merge", "--quiet", "--no-ff", "--no-edit", "fix/other"])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("does not give a fixup commit to a rule of commits", fn() {
        // Arrange
        let root =
          create_package_with("ms-fixup", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fixup! fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("does not give a squash! commit to a rule of commits", fn() {
        // Arrange
        let root =
          create_package_with("ms-squash", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "squash! fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("does not give an amend! commit to a rule of commits", fn() {
        // Arrange
        let root =
          create_package_with("ms-amend", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "amend! fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("names the branch of a name in the wrong form", fn() {
        // Arrange
        let root =
          create_package_with("ms-branch", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "branch cart:1:1: [Git.BranchPrefix] the name does not start with feature/ or fix/",
        )
        |> or_fail_with(
          "Expected: branch cart:1:1: [Git.BranchPrefix] the name does not start with feature/ or fix/",
        )
      }),
      it("reads the name of --branch in place of the branch of Git", fn() {
        // Arrange
        let root =
          create_package_with("ms-branch-flag", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--branch=cart"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("branch cart:1:1: [Git.BranchPrefix]")
        |> or_fail_with("Expected: branch cart:1:1: [Git.BranchPrefix]")
      }),
      it(
        "stops a check when Git checked out no branch and no --branch names one",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-detached", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price",
          ])
          run_git(root, ["checkout", "--quiet", "--detach"])

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "the rules of the branch name have no branch: Git checked out no branch, so give its name with --branch=<name>",
          )
          |> or_fail_with(
            "Expected: the rules of the branch name have no branch: Git checked out no branch, so give its name with --branch=<name>",
          )
        },
      ),
      it(
        "leaves out the rules of commits in a full run when the repository has no base branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nobase-note", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["branch", "--move", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "WIP: the price",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "The rules of commits did not run: the rules of commits finds no branch main and no origin/main to compare with. Fetch it first, or give the base branch with --base=<branch>. In CI, fetch the whole history, such as with fetch-depth: 0.",
          )
          |> or_fail_with(
            "Expected: The rules of commits did not run: the rules of commits finds no branch main and no origin/main to compare with. Fetch it first, or give the base branch with --base=<branch>. In CI, fetch the whole history, such as with fetch-depth: 0.",
          )
        },
      ),
      it(
        "runs the rules of commits from the branch of --base in a repository with no main",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-base-run", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["branch", "--move", "release/1.0"])
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "update",
          ])

          // Act
          let outcome =
            run_in_vm(
              arguments: get_command_arguments("run_in_ci"),
              standards: MessageStandards(root:),
            )

          // Assert
          #(
            outcome.exit_code,
            contains(
              outcome.output,
              "[Git.TitleForm] the title does not start with feat, fix or docs",
            ),
            contains(outcome.output, "did not run"),
          )
          |> should
          |> be_equal(#(1, True, False))
          |> or_fail_with(
            "Expected the title of the commit on feature/cart to fail",
          )
        },
      ),
      it("refuses --base twice", fn() {
        // Arrange
        let root =
          create_package_with("ms-base-twice", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--base=a", "--base=b"],
            standards: MessageStandards(root:),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "--base can name one branch, and it is given 2 times",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected: --base can name one branch, and it is given 2 times",
        )
      }),
      it("refuses an empty --base", fn() {
        // Arrange
        let root =
          create_package_with("ms-base-empty", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--base="],
            standards: MessageStandards(root:),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "--base needs a branch after =, such as --base=release/1.0.0",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected: --base needs a branch after =, such as --base=release/1.0.0",
        )
      }),
      it("refuses --base with fix", fn() {
        // Arrange
        let root =
          create_package_with("ms-base-fix", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--base=main"],
            standards: MessageStandards(root:),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "--base goes only with a full run, check or changed, with no word such as fix, explain, baseline or message",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected: --base goes only with a full run, check or changed, with no word such as fix, explain, baseline or message",
        )
      }),
      it("refuses --base with baseline record", fn() {
        // Arrange
        let root =
          create_package_with("ms-base-record", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "record",
              "Lint.NoNestedCase",
              "--base=main",
            ],
            standards: MessageStandards(root:),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "--base goes only with a full run, check or changed",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected: --base goes only with a full run, check or changed",
        )
      }),
      it("refuses --base with explain", fn() {
        // Arrange
        let root =
          create_package_with("ms-base-explain", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["explain", "Git.TitleForm", "--base=main"],
            standards: MessageStandards(root:),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "--base goes only with a full run, check or changed",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected: --base goes only with a full run, check or changed",
        )
      }),
      it(
        "passes a full run with no problem when the repository has no base branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nobase-pass", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["branch", "--move", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "WIP: the price",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it("stops check when the repository has no base branch", fn() {
        // Arrange
        let root =
          create_package_with("ms-nobase-check", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["branch", "--move", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "WIP: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it(
        "leaves out the rules of the branch name in a full run when Git checked out no branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-detached-note", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price",
          ])
          run_git(root, ["checkout", "--quiet", "--detach"])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "Git checked out no branch, so the rules of the branch name did not run. Give its name with --branch=<name>.",
          )
          |> or_fail_with(
            "Expected: Git checked out no branch, so the rules of the branch name did not run. Give its name with --branch=<name>.",
          )
        },
      ),
      it("checks the titles in a full run when Git checked out no branch", fn() {
        // Arrange
        let root =
          create_package_with("ms-detached-title", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        run_git(root, ["checkout", "--quiet", "--detach"])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("reads the branch of a rebase that stopped", fn() {
        // Arrange
        let root =
          create_package_with("ms-rebase-branch", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "wip"])
        save_nested(root <> "/README.md", "# Cart\n")
        run_git(root, [
          "commit",
          "--quiet",
          "--all",
          "--message",
          "fix: the cart",
        ])
        run_git(root, ["checkout", "--quiet", "main"])
        save_nested(root <> "/README.md", "# Shop of things\n")
        run_git(root, [
          "commit",
          "--quiet",
          "--all",
          "--message",
          "fix: the shop",
        ])
        run_git(root, ["checkout", "--quiet", "wip"])
        run_rebase_with_conflict(root, "main")

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string("branch wip:1:1: [Git.BranchPrefix]")
        |> or_fail_with("Expected: branch wip: [Git.BranchPrefix]")
      }),
      it(
        "says that no branch is checked out during a rebase of a detached commit",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-rebase-branch-detached", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "wip"])
          save_nested(root <> "/README.md", "# Cart\n")
          run_git(root, [
            "commit",
            "--quiet",
            "--all",
            "--message",
            "fix: the cart",
          ])
          run_git(root, ["checkout", "--quiet", "main"])
          save_nested(root <> "/README.md", "# Shop of things\n")
          run_git(root, [
            "commit",
            "--quiet",
            "--all",
            "--message",
            "fix: the shop",
          ])
          run_git(root, ["checkout", "--quiet", "--detach", "wip"])
          run_rebase_with_conflict(root, "main")

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "Git checked out no branch, so the rules of the branch name did not run.",
          )
          |> or_fail_with("Expected the note that no branch is checked out")
        },
      ),
      it("checks the first commit of a repository with no commit yet", fn() {
        // Arrange
        let root =
          create_package_with("ms-first", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_empty_repository(root, branch: "main")
        run_git(root, ["add", "--all"])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reads the commits of the branch of --head", fn() {
        // Arrange
        let root =
          create_package_with("ms-head", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        let pushed = read_commit(root, "HEAD")
        run_git(root, ["checkout", "--quiet", "main"])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--head=" <> pushed, "--branch=feature/cart"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "[Git.TitleForm] the title does not start with feat, fix or docs",
        )
        |> or_fail_with(
          "Expected: [Git.TitleForm] the title does not start with feat, fix or docs",
        )
      }),
      it("reads no commit of the branch of HEAD with --head", fn() {
        // Arrange
        let root =
          create_package_with("ms-head-only", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        run_git(root, ["checkout", "--quiet", "main"])
        run_git(root, ["checkout", "--quiet", "-b", "feature/other"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the other",
        ])
        let pushed = read_commit(root, "HEAD")
        run_git(root, ["checkout", "--quiet", "feature/cart"])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--head=" <> pushed, "--branch=feature/other"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("No problems, but the check fails.")
        |> or_fail_with("Expected: No problems, but the check fails.")
      }),
      it(
        "covers a rule for an earlier commit with its short name in a Nolint line",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nolint-short", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "update",
          ])
          let bad = read_commit(root, "HEAD")
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price\n\nNolint: Git.TitleForm "
              <> slice(bad, 0, 7)
              <> " -- it was pushed",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it(
        "covers a rule for an earlier commit with its full name in a Nolint line",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nolint-full", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "update",
          ])
          let bad = read_commit(root, "HEAD")
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price\n\nNolint: Git.TitleForm "
              <> bad
              <> " -- it was pushed",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it("covers no other rule than the one that the Nolint line names", fn() {
        // Arrange
        let root =
          create_package_with("ms-nolint-other", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        let bad = read_commit(root, "HEAD")
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price\n\nNolint: Git.BranchPrefix "
            <> slice(bad, 0, 7)
            <> " -- it was pushed",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "[Git.TitleForm] the title does not start with feat, fix or docs",
        )
        |> or_fail_with(
          "Expected: [Git.TitleForm] the title does not start with feat, fix or docs",
        )
      }),
      it("reports a Nolint line that names no commit of the branch", fn() {
        // Arrange
        let root =
          create_package_with("ms-nolint-unknown", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price\n\nNolint: Git.TitleForm 0000000 -- it was pushed",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "[Exceptions.UnknownRule] this exception names the commit 0000000, which is not a commit of this run",
        )
        |> or_fail_with(
          "Expected: [Exceptions.UnknownRule] this exception names the commit 0000000, which is not a commit of this run",
        )
      }),
      it(
        "reports a Nolint line for an earlier commit that names no rule of the run",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nolint-rule", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "update",
          ])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price\n\nNolint: Git.NoSuchRule 0000000 -- it was pushed",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "[Exceptions.UnknownRule] this exception names Git.NoSuchRule, which is not a rule of the run: correct the name, or remove the exception",
          )
          |> or_fail_with(
            "Expected: [Exceptions.UnknownRule] this exception names Git.NoSuchRule, which is not a rule of the run: correct the name, or remove the exception",
          )
        },
      ),
      it(
        "reads a Nolint line with a word that is not the name of a commit as an exception of its own commit",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nolint-word", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "update",
          ])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price\n\nNolint: Git.TitleForm main -- it was pushed",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "[Exceptions.UnknownRule] this exception names Git.TitleForm main, which is not a rule of the run",
          )
          |> or_fail_with(
            "Expected the line to be read as an exception of its own commit",
          )
        },
      ),
      it(
        "reports a Nolint line with a short name that fits two commits of the run",
        fn() {
          // Arrange
          // The commits have fixed dates, so their names are fixed: the
          // second and the third both start with 37d3.
          let root =
            create_package_with("ms-nolint-many", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          let objects = root <> "-objects"
          start_empty_repository(root, branch: "main")
          run_git(root, ["add", "--all"])
          run_git(root, ["write-tree"])
          save_nested(
            objects <> "/c0",
            "tree 76cc3df73661876c9e7632547f743cf4be9469ca\nauthor Test <test@example.com> 1700000000 +0000\ncommitter Test <test@example.com> 1700000000 +0000\n\nfix: the start\n",
          )
          save_nested(
            objects <> "/c1",
            "tree 76cc3df73661876c9e7632547f743cf4be9469ca\nparent 2e5ff36da28bde0fbbe1fea5ef992047671b9b0c\nauthor Test <test@example.com> 1700000000 +0000\ncommitter Test <test@example.com> 1700000000 +0000\n\nfix: the cart\n",
          )
          save_nested(
            objects <> "/c2",
            "tree 76cc3df73661876c9e7632547f743cf4be9469ca\nparent 37d3f3f2135934790c76ecb0071e57510c180efa\nauthor Test <test@example.com> 1700000000 +0000\ncommitter Test <test@example.com> 1700000000 +0000\n\nfix: the cart 202773\n",
          )
          save_nested(
            objects <> "/c3",
            "tree 76cc3df73661876c9e7632547f743cf4be9469ca\nparent 37d391eb80065f273c110a1601dadd23f14b556a\nauthor Test <test@example.com> 1700000000 +0000\ncommitter Test <test@example.com> 1700000000 +0000\n\nfix: the price\n\nNolint: Git.TitleForm 37d3 -- it was pushed\n",
          )
          run_git(root, [
            "hash-object",
            "-w",
            "-t",
            "commit",
            "../test-cli-ms-nolint-many-objects/c0",
          ])
          run_git(root, [
            "hash-object",
            "-w",
            "-t",
            "commit",
            "../test-cli-ms-nolint-many-objects/c1",
          ])
          run_git(root, [
            "hash-object",
            "-w",
            "-t",
            "commit",
            "../test-cli-ms-nolint-many-objects/c2",
          ])
          run_git(root, [
            "hash-object",
            "-w",
            "-t",
            "commit",
            "../test-cli-ms-nolint-many-objects/c3",
          ])
          run_git(root, [
            "update-ref",
            "refs/heads/main",
            "2e5ff36da28bde0fbbe1fea5ef992047671b9b0c",
          ])
          run_git(root, [
            "update-ref",
            "refs/heads/feature/cart",
            "98afe626a18613a9caf8baf0f0eac421dbfbc6ad",
          ])
          run_git(root, ["checkout", "--quiet", "feature/cart"])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "this exception names the commit 37d3, which fits more than one commit of this run: write more of its name",
          )
          |> or_fail_with(
            "Expected: the commit 37d3 fits more than one commit of this run",
          )
        },
      ),
      it(
        "reports a Nolint line for a commit that has no problem of the rule",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-nolint-unused", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the cart",
          ])
          let good = read_commit(root, "HEAD")
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: the price\n\nNolint: Git.TitleForm "
              <> slice(good, 0, 7)
              <> " -- it was pushed",
          ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: MessageStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string("[Exceptions.Unused]")
          |> or_fail_with("Expected: [Exceptions.Unused]")
        },
      ),
      it("reports a Nolint line for an earlier commit with no reason", fn() {
        // Arrange
        let root =
          create_package_with("ms-nolint-reason", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        let bad = read_commit(root, "HEAD")
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price\n\nNolint: Git.TitleForm " <> slice(bad, 0, 7),
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string("[Exceptions.NoReason]")
        |> or_fail_with("Expected: [Exceptions.NoReason]")
      }),
      it("reads the commits of --commits", fn() {
        // Arrange
        let root =
          create_package_with("ms-commits", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--commits=HEAD~1..HEAD"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("[Git.TitleForm] the title does not start")
        |> or_fail_with("Expected: [Git.TitleForm] the title does not start")
      }),
      it("stops for a range of --commits that Git does not know", fn() {
        // Arrange
        let root =
          create_package_with("ms-commits-bad", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--commits=nothing..HEAD"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "the rules of commits cannot read the commits nothing..HEAD: ",
        )
        |> or_fail_with(
          "Expected: the rules of commits cannot read the commits nothing..HEAD: ",
        )
      }),
      it("goes on when the package is in no Git repository", fn() {
        // Arrange
        let root =
          create_package_with("ms-no-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("says one time why it read no message with no Git repository", fn() {
        // Arrange
        let root =
          create_package_with("ms-no-git-once", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        split(outcome.output, "The rules of messages did not read Git: ")
        |> length
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected the line one time")
      }),
      it("stops a check when the package is in no Git repository", fn() {
        // Arrange
        let root =
          create_package_with("ms-no-git-check", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("fails a problem of a message after baseline record of its rule", fn() {
        // Arrange
        let root =
          create_package_with("ms-baseline", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "update",
        ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Git.TitleForm"],
            standards: MessageStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("stops when the history of the branch is cut", fn() {
        // Arrange
        let root =
          create_package_with("ms-shallow", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: one",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: two",
        ])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: three",
        ])
        let clone =
          get_current_directory() <> "/build/test-cli-ms-shallow-clone"
        let _ = delete(clone)
        run_git(root, [
          "clone",
          "--quiet",
          "--depth=2",
          "--no-single-branch",
          "--branch=feature/cart",
          "file://" <> get_current_directory() <> "/" <> root,
          clone,
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--commits=origin/main..HEAD"],
            standards: MessageStandards(root: clone),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("the history of the branch is cut at commit ")
        |> or_fail_with("Expected the cut history")
      }),
    ]),
    group("a pull request", [
      it(
        "reports both an unreadable pull request and a repository failure",
        fn() {
          // Arrange
          let root =
            create_package_with("ms-no-repository-or-pr", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          start_repository(root)
          let file = root <> "/missing.json"
          let environment =
            save_failing_program(
              "build/test-cli-ms-no-repository-or-pr-bin",
              program: "git",
              failing: "rev-parse --show-toplevel",
              exit_code: 128,
              output: "repository inaccessible",
            )
          let expected =
            Printed(
              exit_code: 2,
              output: "--pull-request="
                <> file
                <> " cannot be read: "
                <> describe_error(Enoent)
                <> "\nThe rules of messages did not read Git: the run needs the Git repository of "
                <> root
                <> ", and Git ended with the exit code 128: repository inaccessible."
                <> "\ncheck needs the Git repository of "
                <> root
                <> ", and Git ended with the exit code 128: repository inaccessible"
                <> "\n\nOff: Lint.NoPanic\nThe run stopped with 3 diagnostics, so it is not complete. In the part that it checked: no problems.",
              errors: "",
            )

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["check", "--pull-request=" <> file],
              standards: MessageStandards(root:),
              environment:,
            )

          // Assert
          outcome
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the exact command response")
        },
      ),
      it("names the pull request of a title in the wrong form", fn() {
        // Arrange
        let root =
          create_package_with("ms-pr", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"update\", \"body\": \"Why\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "pull request:1:1: [Git.TitleForm] the title does not start",
        )
        |> or_fail_with(
          "Expected: pull request:1:1: [Git.TitleForm] the title does not start",
        )
      }),
      it("reads a pull request with no body", fn() {
        // Arrange
        let root =
          create_package_with("ms-pr-null", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"fix: the price\", \"body\": null}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("stops for a file of a pull request that is not JSON", fn() {
        // Arrange
        let root =
          create_package_with("ms-pr-text", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        save_nested(root <> "/" <> "pr.json", "update")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("/pr.json is not JSON with a title and a body")
        |> or_fail_with(
          "Expected: /pr.json is not JSON with a title and a body",
        )
      }),
      it("stops for a file of a pull request that is not there", fn() {
        // Arrange
        let root =
          create_package_with("ms-pr-missing", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/none.json"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("/none.json cannot be read: ")
        |> or_fail_with("Expected: /none.json cannot be read: ")
      }),
      it("reads no pull request with no --pull-request", fn() {
        // Arrange
        let root =
          create_package_with("ms-pr-none", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("covers a problem with a Nolint line that has a reason", fn() {
        // Arrange
        let root =
          create_package_with("ms-pr-nolint", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])
        save_nested(
          root <> "/" <> "pr.json",
          "{\"title\": \"update\", \"body\": \"Why\\r\\n\\r\\nNolint: Git.TitleForm -- the title comes from another tool\"}",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request=" <> root <> "/pr.json"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
    ]),
    group("the reports", [
      it("explains the kinds of message that a rule reads", fn() {
        // Arrange
        let root =
          create_package_with("ms-explain", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["explain", "Git.EveryKind"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "reads commits, merge commits, fixup commits, the name of the branch, pull requests",
        )
        |> or_fail_with(
          "Expected: reads commits, merge commits, fixup commits, the name of the branch, pull requests",
        )
      }),
      it("gives the input messages of a rule of messages in SARIF", fn() {
        // Arrange
        let root =
          create_package_with("ms-sarif", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "fix: the price",
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--reporter=sarif"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("\"input\":\"messages\"")
        |> or_fail_with("Expected: \"input\":\"messages\"")
      }),
    ]),
    group("the flags", [
      it("refuses --commits with fix", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-fix", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--commits=a..b"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "--commits, --branch, --head and --pull-request go only with a full run or check",
        )
        |> or_fail_with(
          "Expected: --commits, --branch and --pull-request go only with a full run or check",
        )
      }),
      it("refuses --branch twice", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-twice", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--branch=a", "--branch=b"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "--branch can name one branch, and it is given 2 times",
        )
        |> or_fail_with(
          "Expected: --branch can name one branch, and it is given 2 times",
        )
      }),
      it("refuses an empty --pull-request", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-empty", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--pull-request="],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("--pull-request needs a file after =")
        |> or_fail_with("Expected: --pull-request needs a file after =")
      }),
      it("refuses an empty --commits", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-commits", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--commits="],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("--commits needs a range after =")
        |> or_fail_with("Expected: --commits needs a range after =")
      }),
      it("refuses message with no file", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-message", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: ["message"], standards: MessageStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string("message needs the file of a commit message")
        |> or_fail_with("Expected: message needs the file of a commit message")
      }),
      it("refuses message with a path", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-message-path", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", "a.txt", "src"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "message checks one commit message, so it takes no path",
        )
        |> or_fail_with(
          "Expected: message checks one commit message, so it takes no path",
        )
      }),
      it("refuses --hook-lines with message and --only", fn() {
        // Arrange
        let root =
          create_package_with("ms-flag-message-save", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "message",
              "a.txt",
              "--only=Git.TitleForm",
              "--hook-lines=r.txt",
            ],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "--hook-lines goes only with a full run, check or message of the whole package",
        )
        |> or_fail_with(
          "Expected: --hook-lines goes only with a full run, check or message of the whole package",
        )
      }),
    ]),
    group("the word message", [
      it("names the commit message of a title in the wrong form", fn() {
        // Arrange
        let root =
          create_package_with("mw-title", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(root <> "/" <> "msg.txt", "update\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "commit message:1:1: [Git.TitleForm] the title does not start",
        )
        |> or_fail_with(
          "Expected: commit message:1:1: [Git.TitleForm] the title does not start",
        )
      }),
      it("names the words of Git when it cannot read the branch", fn() {
        // Arrange
        let root =
          create_package_with("mw-branch-locked", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        let branch = root <> "/.git/refs/heads/main"
        let assert Ok(Nil) = set_permissions_octal(branch, 0o000)

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))
        let assert Ok(Nil) = set_permissions_octal(branch, 0o644)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "/"
              <> root
              <> " ended with the exit code 128: fatal: No such ref: HEAD\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected the words of Git, not a branch that is not there",
        )
      }),
      it("names the cause when it cannot read the branch of a rebase", fn() {
        // Arrange
        let root =
          create_package_with("mw-rebase-folder", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["checkout", "--quiet", "--detach"])
        let assert Ok(Nil) =
          create_directory_all(root <> "/.git/rebase-merge/head-name")

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: MessageStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "/" <> root <> "/.git/rebase-merge/head-name: Is a directory\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause, not a branch that is not there")
      }),
      it("passes a commit message in the right form", fn() {
        // Arrange
        let root =
          create_package_with("mw-good", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(root <> "/" <> "msg.txt", "fix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("leaves out the comment lines that an editor shows", fn() {
        // Arrange
        let root =
          create_package_with("mw-comment", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.editor", "vi"])
        save_nested(
          root <> "/" <> "msg.txt",
          "# Please enter the commit message\nfix: the price\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("keeps the comment lines when Git opened no editor", fn() {
        // Arrange
        let root =
          create_package_with("mw-no-editor", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
            environment: [#("GIT_EDITOR", ":")],
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("keeps the comment lines when Git finds no editor", fn() {
        // Arrange
        let root =
          create_package_with("mw-no-editor-found", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")
        let environment =
          save_failing_program(
            "build/test-cli-mw-no-editor-found-bin",
            program: "git",
            failing: "var GIT_EDITOR",
            exit_code: 1,
            output: "",
          )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
            environment:,
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the comment lines to stay, as with no editor")
      }),
      it("names the command when Git fails and prints nothing", fn() {
        // Arrange
        let root =
          create_package_with("mw-silent-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")
        let environment =
          save_failing_program(
            "build/test-cli-mw-silent-git-bin",
            program: "git",
            failing: "var GIT_AUTHOR_IDENT",
            exit_code: 3,
            output: "",
          )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
            environment:,
          )

        // Assert
        #(
          outcome.exit_code,
          starts_with(outcome.output, "git var GIT_AUTHOR_IDENT in /"),
          ends_with(
            outcome.output,
            "/build/test-cli-mw-silent-git ended with the exit code 3, and printed nothing",
          ),
        )
        |> should
        |> be_equal(#(2, True, True))
        |> or_fail_with(
          "Expected the command and its exit code, never an empty cause",
        )
      }),
      it("keeps the comment lines with commit.cleanup verbatim", fn() {
        // Arrange
        let root =
          create_package_with("mw-verbatim", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "verbatim"])
        save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("keeps the comment lines with commit.cleanup whitespace", fn() {
        // Arrange
        let root =
          create_package_with("mw-whitespace", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "whitespace"])
        save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("cuts at the scissors line with commit.cleanup scissors", fn() {
        // Arrange
        let root =
          create_package_with("mw-scissors-setting", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.editor", "vi"])
        run_git(root, ["config", "commit.cleanup", "scissors"])
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n\n# ------------------------ >8 ------------------------\nNolint: Git.TitleForm -- old\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it(
        "leaves out the comment lines with commit.cleanup strip and no editor",
        fn() {
          // Arrange
          let root =
            create_package_with("mw-strip", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["config", "commit.cleanup", "strip"])
          save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["message", root <> "/msg.txt"],
              standards: MessageStandards(root:),
              environment: [#("GIT_EDITOR", ":")],
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it("uses the comment sign of core.commentChar", fn() {
        // Arrange
        let root =
          create_package_with("mw-sign", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.editor", "vi"])
        run_git(root, ["config", "core.commentChar", ";"])
        save_nested(root <> "/" <> "msg.txt", "; update\nfix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("keeps a line with # when the comment sign is another", fn() {
        // Arrange
        let root =
          create_package_with("mw-sign-other", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.commentChar", ";"])
        save_nested(root <> "/" <> "msg.txt", "# update\nfix: the price\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it("leaves out the lines below the scissors line", fn() {
        // Arrange
        let root =
          create_package_with("mw-scissors", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.editor", "vi"])
        save_nested(
          root <> "/" <> "msg.txt",
          "update\n\n# ------------------------ >8 ------------------------\nNolint: Git.TitleForm -- the diff of git commit -v\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it(
        "keeps the lines below the scissors line when Git opened no editor",
        fn() {
          // Arrange
          let root =
            create_package_with("mw-scissors-no-editor", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          save_nested(
            root <> "/" <> "msg.txt",
            "update\n\n# ------------------------ >8 ------------------------\nNolint: Git.TitleForm -- written by a person\n",
          )

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["message", root <> "/msg.txt"],
              standards: MessageStandards(root:),
              environment: [#("GIT_EDITOR", ":")],
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it("leaves out the empty lines and the spaces at the start", fn() {
        // Arrange
        let root =
          create_package_with("mw-spaces", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "msg.txt",
          "\n\n   \nfix: the price   \n\n\n\nWhy  \n\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("checks nothing in an empty message", fn() {
        // Arrange
        let root =
          create_package_with("mw-empty", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "core.editor", "vi"])
        save_nested(root <> "/" <> "msg.txt", "# only a comment\n\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it(
        "gives a merge a merge commit, which a rule of commits does not read",
        fn() {
          // Arrange
          let root =
            create_package_with("mw-merge", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "-b", "fix/other"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: other",
          ])
          run_git(root, ["checkout", "--quiet", "main"])
          run_git(root, [
            "commit",
            "--quiet",
            "--allow-empty",
            "--message",
            "fix: main",
          ])
          run_git(root, [
            "merge",
            "--quiet",
            "--no-ff",
            "--no-commit",
            "fix/other",
          ])
          save_nested(root <> "/" <> "msg.txt", "update\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt"],
              standards: MessageStandards(root:),
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it(
        "gives a fixup a fixup commit, which a rule of commits does not read",
        fn() {
          // Arrange
          let root =
            create_package_with("mw-fixup", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
              ),
            ])
          start_repository(root)
          save_nested(root <> "/" <> "msg.txt", "fixup! update\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["message", root <> "/msg.txt"],
              standards: MessageStandards(root:),
            )

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0")
        },
      ),
      it("covers a problem with a Nolint line that has a reason", fn() {
        // Arrange
        let root =
          create_package_with("mw-nolint", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "msg.txt",
          "update\n\nNolint: Git.TitleForm -- the title comes from another tool\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("reports a Nolint line with no reason", fn() {
        // Arrange
        let root =
          create_package_with("mw-no-reason", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "msg.txt",
          "update\n\nNolint: Git.TitleForm\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "commit message:3:1: [Exceptions.NoReason] this exception for Git.TitleForm has no reason: write why after --, such as Nolint: Git.TitleForm -- the reason",
        )
        |> or_fail_with(
          "Expected: commit message:3:1: [Exceptions.NoReason] this exception for Git.TitleForm has no reason: write why after --, such as Nolint: Git.TitleForm -- the reason",
        )
      }),
      it("reports a Nolint line that covers no problem", fn() {
        // Arrange
        let root =
          create_package_with("mw-unused", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n\nNolint: Git.TitleForm -- old\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "[Exceptions.Unused] this exception covers no problem of Git.TitleForm on lines 1 to 3: remove it",
        )
        |> or_fail_with(
          "Expected: [Exceptions.Unused] this exception covers no problem of Git.TitleForm on lines 1 to 3: remove it",
        )
      }),
      it("reports a Nolint line for a rule that the run does not have", fn() {
        // Arrange
        let root =
          create_package_with("mw-unknown", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)
        save_nested(
          root <> "/" <> "msg.txt",
          "fix: the price\n\nNolint: Git.Nothing -- old\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "[Exceptions.UnknownRule] this exception names Git.Nothing",
        )
        |> or_fail_with(
          "Expected: [Exceptions.UnknownRule] this exception names Git.Nothing",
        )
      }),
      it("stops for a message file that is not there", fn() {
        // Arrange
        let root =
          create_package_with("mw-missing", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/none.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "message cannot read build/test-cli-mw-missing/none.txt: ",
        )
        |> or_fail_with(
          "Expected: message cannot read build/test-cli-mw-missing/none.txt: ",
        )
      }),
      it("checks a message outside a Git repository", fn() {
        // Arrange
        let root =
          create_package_with("mw-no-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
          ])
        save_nested(root <> "/" <> "msg.txt", "update\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["message", root <> "/msg.txt"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
    ]),
  ])
}
