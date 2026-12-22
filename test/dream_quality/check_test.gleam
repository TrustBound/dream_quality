//// `check`: the run for CI, which compares with the commit where the
//// branch began, and writes nothing.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  BaselineStandards, BranchStandards, DocumentedStandards, InitStandards,
  LineRule, Printed, TypedBaselineStandards, run_in_vm, run_in_vm_at,
  run_in_vm_with,
}
import fixtures/git_branches.{
  add_saving_hook, add_worktree, commit_all, read_commit, read_saved_variables,
  run_git, start_branch,
}
import fixtures/init_folders.{
  get_command_arguments, read_output, read_text, save_nested,
  set_windows_line_ends,
}
import fixtures/packages.{get_current_directory}
import fixtures/projects.{
  create_package_with, save_failing_program, start_empty_repository,
  start_repository,
}
import fixtures/stand_in_git.{load_git_questions, save_git_stand_in}
import gleam/string.{contains, drop_start, slice}
import simplifile.{
  create_directory_all, create_symlink, delete, is_file, set_permissions_octal,
  write,
}
import snippets/doc/check_states.{create_checked_run, describe_check}

pub fn tests() -> TestSuite {
  describe("check", [
    group("Git failures during branch discovery", [
      it("retains the cause when Git cannot read the current branch", fn() {
        // Arrange
        let root =
          create_package_with("ck-failed-branch", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        let environment =
          save_failing_program(
            "build/test-cli-ck-failed-branch-bin",
            program: "git",
            failing: "rev-parse --abbrev-ref HEAD",
            exit_code: 128,
            output: "fixture could not read repository state",
          )
        let expected =
          Printed(
            exit_code: 2,
            output: "check cannot read the branch from Git: fixture could not read repository state\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
            errors: "",
          )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["check"],
            standards: BaselineStandards(root:),
            environment:,
          )

        // Assert
        outcome
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the exact command response")
      }),
      it(
        "names the command when Git cannot read the current branch and gives only whitespace",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-empty-branch", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          let environment =
            save_failing_program(
              "build/test-cli-ck-empty-branch-bin",
              program: "git",
              failing: "rev-parse --abbrev-ref HEAD",
              exit_code: 128,
              output: "   \n",
            )
          let expected =
            Printed(
              exit_code: 2,
              output: "check cannot read the branch from Git: git rev-parse --abbrev-ref HEAD in "
                <> get_current_directory()
                <> "/"
                <> root
                <> " ended with the exit code 128, and printed nothing\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
              errors: "",
            )

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["check"],
              standards: BaselineStandards(root:),
              environment:,
            )

          // Assert
          outcome
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the exact command response")
        },
      ),
      it("retains the cause when Git cannot locate the pending merge", fn() {
        // Arrange
        let root =
          create_package_with("ck-failed-merge", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        let environment =
          save_failing_program(
            "build/test-cli-ck-failed-merge-bin",
            program: "git",
            failing: "rev-parse --path-format=absolute --git-path MERGE_HEAD",
            exit_code: 128,
            output: "fixture could not read repository state",
          )
        let expected =
          Printed(
            exit_code: 2,
            output: "check cannot find the merge in Git: fixture could not read repository state\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
            errors: "",
          )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["check"],
            standards: BaselineStandards(root:),
            environment:,
          )

        // Assert
        outcome
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the exact command response")
      }),
      it(
        "names the command when Git cannot locate the pending merge and gives no output",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-empty-merge", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          let environment =
            save_failing_program(
              "build/test-cli-ck-empty-merge-bin",
              program: "git",
              failing: "rev-parse --path-format=absolute --git-path MERGE_HEAD",
              exit_code: 128,
              output: "",
            )
          let expected =
            Printed(
              exit_code: 2,
              output: "check cannot find the merge in Git: git rev-parse --path-format=absolute --git-path MERGE_HEAD in "
                <> get_current_directory()
                <> "/"
                <> root
                <> " ended with the exit code 128, and printed nothing\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
              errors: "",
            )

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["check"],
              standards: BaselineStandards(root:),
              environment:,
            )

          // Assert
          outcome
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the exact command response")
        },
      ),
    ]),
    group("the question to Git about its variables", [
      it("asks Git for its variables one time in a run", fn() {
        // Arrange
        let root =
          create_package_with("ck-git-asked", [
            #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        start_repository(root)
        let folder = "build/stand-in-git/ck-asked"
        let variables = save_git_stand_in(folder, empty_first: False)

        // Act
        let _ =
          run_in_vm_with(
            arguments: ["check"],
            standards: BaselineStandards(root:),
            environment: variables,
          )

        // Assert
        load_git_questions(folder)
        |> should
        |> be_equal("questions: 1, other calls: more than one")
        |> or_fail_with("Expected one question in a run with more Git calls")
      }),
      it("asks Git again when its first answer was empty", fn() {
        // Arrange
        let root =
          create_package_with("ck-git-empty", [
            #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        start_repository(root)
        let folder = "build/stand-in-git/ck-empty"
        let variables = save_git_stand_in(folder, empty_first: True)

        // Act
        let _ =
          run_in_vm_with(
            arguments: ["check"],
            standards: BaselineStandards(root:),
            environment: variables,
          )

        // Assert
        load_git_questions(folder)
        |> should
        |> be_equal("questions: 2, other calls: more than one")
        |> or_fail_with("Expected a second question after an empty answer")
      }),
    ]),
    it("describes a check with the functions of the result", fn() {
      // Arrange
      let run = create_checked_run([])

      // Act
      let described = describe_check(run)

      // Assert
      described
      |> should
      |> be_equal(
        "0 old problems, 1 place with old lines of this branch, strict",
      )
      |> or_fail_with("Expected the text of the snippet check_states")
    }),
    it("fails a problem of the branch with the file that init writes", fn() {
      // Arrange
      let root =
        create_package_with("ck-init", [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      start_repository(root)
      start_branch(root, "feature")
      save_nested(
        root <> "/src/shop/fee.gleam",
        "pub fn get_fee() -> Int {\n  2\n}\n",
      )
      commit_all(root)

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: get_command_arguments("check"),
          standards: InitStandards(rules: [LineRule(line: 1)]),
        )

      // Assert
      #(
        outcome.exit_code,
        contains(outcome.output, "src/shop/fee.gleam:1:1: [Test.Line]"),
        is_file(root <> "/STANDARDS.md"),
      )
      |> should
      |> be_equal(#(1, True, Ok(False)))
      |> or_fail_with(
        "Expected the problem of the branch, and no file written by check",
      )
    }),
    group("on the base branch", [
      it("passes when the baseline has each problem", fn() {
        // Arrange
        let root =
          create_package_with("ck-main-pass", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: get_command_arguments("check"),
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the recorded problem to pass")
      }),
      it("fails for a problem with no line", fn() {
        // Arrange
        let root =
          create_package_with("ck-main-new", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of get_fee to fail")
      }),
      it("tells each old line, and does not fail for it", fn() {
        // Arrange
        let root =
          create_package_with("ck-main-old", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_fee with no problem. The next full run removes it.\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. The next full run removes it.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with(
          "Expected the two old lines in the order of their places",
        )
      }),
    ]),
    group("in a branch", [
      it("fails for a problem that the branch added", fn() {
        // Arrange
        let root =
          create_package_with("ck-new", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of get_fee to fail")
      }),
      it("names the cause when check in a branch cannot read rules.jsonl", fn() {
        // Arrange
        let root =
          create_package_with("ck-branch-rules-folder", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        let rules = root <> "/standards_baseline/rules.jsonl"
        let assert Ok(Nil) = simplifile.delete(rules)
        let assert Ok(Nil) = create_directory_all(rules)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            root
              <> "/standards_baseline/rules.jsonl: the run cannot read or write the baseline here: Is a directory\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause, not rules that count as changed")
      }),
      it(
        "fails for a problem that came back, also when an old line would cover it",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-back", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper (this branch brought the problem back to fn get_price, and the line of the baseline is from before, so it does not cover it)\n\nOff: Lint.NoPanic\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the problem that came back to fail")
        },
      ),
      it("fails for a line that the branch made old", fn() {
        // Arrange
        let root =
          create_package_with("ck-made-old", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: read_output("check_made_old"),
          errors: "",
        ))
        |> or_fail_with(
          "Expected the text of test/snippets/output/check_made_old.txt",
        )
      }),
      it("fails when the branch removes the line of a problem that stays", fn() {
        // Arrange
        let root =
          create_package_with("ck-removed", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        let _ = delete(root <> "/standards_baseline/src/shop.gleam.jsonl")
        commit_all(root)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper (the baseline at the start of this branch has a line for fn get_price, and this branch removed it)\n\nOff: Lint.NoPanic\n1 problem. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of the removed line to fail")
      }),
      it("fails on main after the merge of a branch that removed a line", fn() {
        // Arrange
        let root =
          create_package_with("ck-removed-merged", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        let _ = delete(root <> "/standards_baseline/src/shop.gleam.jsonl")
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "main"])
        run_git(root, ["merge", "--quiet", "--no-ff", "--no-edit", "feature"])

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\n1 problem. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem to fail on main after the merge")
      }),
      it("tells on main a line that a merged branch made old, and passes", fn() {
        // Arrange
        let root =
          create_package_with("ck-made-old-main", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "main"])
        run_git(root, ["merge", "--quiet", "--no-ff", "--no-edit", "feature"])

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. The next full run removes it.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected main to tell the old line and pass")
      }),
      it("tells on main a line that was old before, and passes", fn() {
        // Arrange
        let root =
          create_package_with("ck-old-before-main", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )
        start_repository(root)
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. The next full run removes it.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected main to tell the old line and pass")
      }),
      it(
        "fails when a later commit brings back a problem that the branch repaired and recorded",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-repaired-back", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
          )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          commit_all(root)
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          commit_all(root)

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper (the baseline at the start of this branch has a line for fn get_price, and this branch removed it)\n\nOff: Lint.NoPanic\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the problem that came back to fail")
        },
      ),
      it("passes a proved move that the branch recorded", fn() {
        // Arrange
        let root =
          create_package_with("ck-moved-recorded", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        commit_all(root)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the recorded move to pass")
      }),
      it(
        "gives the result of a check by hand in a hook of a linked worktree",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-hook-root", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let package = root
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root: package),
            )
          let _ =
            run_in_vm(
              arguments: [],
              standards: BaselineStandards(root: package),
            )
          start_repository(root)
          let folder = get_current_directory() <> "/" <> root
          add_worktree(root, folder: folder <> "-wt", branch: "feature")
          add_saving_hook(root, folder <> "-hook.env")
          let worktree = root <> "-wt"
          save_nested(
            worktree <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          commit_all(worktree)
          let variables = read_saved_variables(folder <> "-hook.env")

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["check"],
              standards: BaselineStandards(root: worktree),
              environment: variables,
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "-wt/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the result of a check by hand")
        },
      ),
      it(
        "gives the result of a check by hand in a hook of a linked worktree with the package in a folder",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-hook-folder", [
              #("packages/shop/gleam.toml", "name = \"shop\"\n"),
              #(
                "packages/shop/src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("packages/shop/README.md", "# Shop\n"),
            ])
          let package = root <> "/packages/shop"
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root: package),
            )
          let _ =
            run_in_vm(
              arguments: [],
              standards: BaselineStandards(root: package),
            )
          start_repository(root)
          let folder = get_current_directory() <> "/" <> root
          add_worktree(root, folder: folder <> "-wt", branch: "feature")
          add_saving_hook(root, folder <> "-hook.env")
          let worktree = root <> "-wt"
          save_nested(
            worktree <> "/packages/shop/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          commit_all(worktree)
          let variables = read_saved_variables(folder <> "-hook.env")

          // Act
          let outcome =
            run_in_vm_with(
              arguments: ["check"],
              standards: BaselineStandards(root: worktree <> "/packages/shop"),
              environment: variables,
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "-wt/packages/shop/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the result of a check by hand")
        },
      ),
      it("passes when only the line ends of the baseline differ", fn() {
        // Arrange
        let root =
          create_package_with("ck-crlf", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        set_windows_line_ends(root <> "/standards_baseline/rules.jsonl")
        set_windows_line_ends(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
        )
        start_repository(root)
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the check to pass")
      }),
      it(
        "keeps the line ends of a file of the baseline whose only difference is its line ends",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-crlf-kept", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          set_windows_line_ends(root <> "/standards_baseline/rules.jsonl")
          set_windows_line_ends(
            root <> "/standards_baseline/src/shop.gleam.jsonl",
          )

          let before = read_text(root <> "/standards_baseline/rules.jsonl")

          // Act
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          read_text(root <> "/standards_baseline/rules.jsonl")
          |> should
          |> be_equal(before)
          |> or_fail_with("Expected rules.jsonl to keep its line ends")
        },
      ),
      it("fails for a small file of the baseline with conflict signs", fn() {
        // Arrange
        let root =
          create_package_with("ck-conflict", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
          "<<<<<<< ours\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n=======\n>>>>>>> theirs\n",
        )
        commit_all(root)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems, but the check fails. standards_baseline/rules.jsonl is up to date. standards_baseline/src/shop.gleam.jsonl has the conflict signs of Git. A full run reads both sides and writes it.",
          errors: "",
        ))
        |> or_fail_with("Expected the conflict signs to fail")
      }),
      it(
        "tells conflict signs that the file had where the branch began, and passes",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-conflict-before", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/standards_baseline/src/shop.gleam.jsonl",
            "<<<<<<< ours\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n=======\n>>>>>>> theirs\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
          commit_all(root)

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline/rules.jsonl is up to date. standards_baseline/src/shop.gleam.jsonl has the conflict signs of Git, as it had at the start of this branch. A full run reads both sides and writes it.",
            errors: "",
          ))
          |> or_fail_with("Expected the old conflict signs to be told")
        },
      ),
      it("fails on the base branch for a small file with conflict signs", fn() {
        // Arrange
        let root =
          create_package_with("ck-conflict-main", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
          "<<<<<<< ours\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n=======\n>>>>>>> theirs\n",
        )
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems, but the check fails. standards_baseline/rules.jsonl is up to date. standards_baseline/src/shop.gleam.jsonl has the conflict signs of Git. A full run reads both sides and writes it.",
          errors: "",
        ))
        |> or_fail_with(
          "Expected the conflict signs to fail on the base branch",
        )
      }),
      it("tells a line that was old before the branch, and passes", fn() {
        // Arrange
        let root =
          create_package_with("ck-old-before", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False ->\n      case member {\n        True -> 3\n        False -> 4\n      }\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nsrc/shop.gleam: the baseline has 2 lines of Lint.NoNestedCase in fn get_price with no problem. The next full run removes them.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the old line to be told")
      }),
      it(
        "tells a problem that the base branch had with no line, and passes",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-old-problem", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the old problem to be told")
        },
      ),
      it("passes a problem that the branch recorded", fn() {
        // Arrange
        let root =
          create_package_with("ck-recorded", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 2 problems in 1 file\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the recorded problem to pass")
      }),
      it(
        "fails for a function with a new name and other code, and gives the arguments that carry its lines",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-renamed", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 5\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. This branch made it old: a full run removes it.\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with(
            "Expected the new name to fail, with the rename arguments",
          )
        },
      ),
      it("writes nothing", fn() {
        // Arrange
        let root =
          create_package_with("ck-writes", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )
        let _ =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Act
        let written =
          read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
        )
        |> or_fail_with("Expected the line to stay")
      }),
      it("compares with origin/main when there is no branch main", fn() {
        // Arrange
        let root =
          create_package_with("ck-origin", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False ->\n      case member {\n        True -> 3\n        False -> 4\n      }\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        run_git(root, ["update-ref", "refs/remotes/origin/main", "HEAD"])
        start_branch(root, "feature")
        run_git(root, ["branch", "--quiet", "-D", "main"])
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Off: Lint.NoPanic\nsrc/shop.gleam: the baseline has 2 lines of Lint.NoNestedCase in fn get_price with no problem. This branch made them old: a full run removes them.\nNo problems, but the check fails. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the old line of the branch to fail")
      }),
      it("compares with the base branch of the standards", fn() {
        // Arrange
        let root =
          create_package_with("ck-develop", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        start_repository(root)
        run_git(root, ["branch", "--quiet", "-m", "develop"])
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: BranchStandards(root:, base_branch: "develop"),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of develop to be told")
      }),
      it(
        "names the words of Git when Git cannot look for the base branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-base-log", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: BranchStandards(root:, base_branch: "main@{99}"),
            )

          // Assert
          #(
            outcome.exit_code,
            contains(
              outcome.output,
              "check cannot ask Git for main@{99}: git rev-parse --verify --quiet main@{99}^{commit} in /",
            )
              && contains(
              outcome.output,
              "/"
                <> root
                <> " ended with the exit code 128, and printed nothing\n",
            ),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with(
            "Expected the words of Git, not a base that is not there",
          )
        },
      ),
      it(
        "names the cause when it cannot read the merge that is not committed",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-merge-head-folder", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          let assert Ok(Nil) = create_directory_all(root <> "/.git/MERGE_HEAD")

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          #(
            outcome.exit_code,
            contains(
              outcome.output,
              "/" <> root <> "/.git/MERGE_HEAD: Is a directory\n",
            ),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with("Expected the cause")
        },
      ),
      it("names the cause when it cannot read a file that sets the rules", fn() {
        // Arrange
        let root =
          create_package_with("ck-manifest-locked", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("manifest.toml", "packages = []\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        let manifest = root <> "/manifest.toml"
        let assert Ok(Nil) = set_permissions_octal(manifest, 0o000)

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))
        let assert Ok(Nil) = set_permissions_octal(manifest, 0o644)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "could not read " <> root <> "/manifest.toml: Permission denied\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause")
      }),
      it("stops a full run in a branch when dev is a file", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-file-run", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("dev", "a file\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "could not read " <> root <> "/dev: Not a directory\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause, not a baseline that is up to date")
      }),
      it(
        "names a closed downloaded file that the run on the start of the branch needs",
        fn() {
          // Arrange
          let root =
            create_package_with("ck_start_closed_package", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: TypedBaselineStandards(root:),
            )
          start_repository(root)
          start_branch(root, "feature")
          let closed = root <> "/build/packages/extra/closed.bin"
          let assert Ok(Nil) =
            create_directory_all(root <> "/build/packages/extra")
          let assert Ok(Nil) = write(closed, "closed")
          let assert Ok(Nil) = set_permissions_octal(closed, 0o000)

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: TypedBaselineStandards(root:),
            )
          let assert Ok(Nil) = set_permissions_octal(closed, 0o644)

          // Assert
          outcome.output
          |> should
          |> be_equal(
            "Baseline: 1 problem in 1 file\nThe rules that read types were not compared with the commit where the branch began, so each of their problems that has its line counts as old. At that commit, could not copy "
            <> closed
            <> ": Permission denied.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          )
          |> or_fail_with("Expected the closed downloaded file to stop the run")
        },
      ),
      it(
        "names both causes when no run on the start of the branch can read it",
        fn() {
          // Arrange
          let root =
            create_package_with("ck_start_loop_typed", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: TypedBaselineStandards(root:),
            )
          let _ =
            run_in_vm(arguments: [], standards: TypedBaselineStandards(root:))
          let assert Ok(Nil) =
            create_symlink("loop.gleam", root <> "/src/loop.gleam")
          start_repository(root)
          start_branch(root, "feature")
          run_git(root, ["rm", "--quiet", "src/loop.gleam"])

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: TypedBaselineStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 2,
            output: "the same rules stop on the commit where the branch began: could not read: Too many levels of symbolic links. The other rules did not run on that commit either: could not read: Too many levels of symbolic links\n\nBaseline: 1 problem in 1 file\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
            errors: "",
          ))
          |> or_fail_with("Expected the cause of both runs on the start")
        },
      ),
      it("goes on and says why when the rules at the start do not parse", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-token", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("dev/rules.gleam", "pub fn 1() {}\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/dev/rules.gleam",
          "//// The rules.\n\npub const rules = 1\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "\nThe rules at the commit where the branch began do not parse, so the run counts the rules of the branch as changed: could not parse ",
          ),
          contains(
            outcome.output,
            "/dev/rules.gleam: unexpected token \"pub\" at byte 0\n",
          ),
        )
        |> should
        |> be_equal(#(1, True, True))
        |> or_fail_with(
          "Expected the run to go on and name the words of the parser",
        )
      }),
      it("goes on when the rules at the start end too soon", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-short", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("dev/rules.gleam", "pub fn main("),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/dev/rules.gleam",
          "//// The rules.\n\npub const rules = 1\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "\nThe rules at the commit where the branch began do not parse, so the run counts the rules of the branch as changed: could not parse ",
          ),
          contains(outcome.output, "/dev/rules.gleam: unexpected end of file\n"),
        )
        |> should
        |> be_equal(#(1, True, True))
        |> or_fail_with(
          "Expected the run to go on and name the words of the parser",
        )
      }),
      it("goes on in a full run when the rules at the start do not parse", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-full", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("dev/rules.gleam", "pub fn main("),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/dev/rules.gleam",
          "//// The rules.\n\npub const rules = 1\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "\nThe rules at the commit where the branch began do not parse, so the run counts the rules of the branch as changed: could not parse ",
          ),
          contains(outcome.output, "/dev/rules.gleam: unexpected end of file\n"),
        )
        |> should
        |> be_equal(#(0, True, True))
        |> or_fail_with(
          "Expected the run to go on and name the words of the parser",
        )
      }),
      it("names the cause when it cannot read the rules at the start", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-loop", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        let assert Ok(Nil) = create_directory_all(root <> "/dev")
        let assert Ok(Nil) =
          create_symlink("rules.gleam", root <> "/dev/rules.gleam")
        start_repository(root)
        start_branch(root, "feature")
        let assert Ok(Nil) = simplifile.delete(root <> "/dev/rules.gleam")
        save_nested(
          root <> "/dev/rules.gleam",
          "//// The rules.\n\npub const rules = 1\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(outcome.output, "/dev: Too many levels of symbolic links\n"),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause, not a change of the rules")
      }),
      it(
        "stops when the rules of the branch and of its start do not parse",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-dev-end", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
              #("dev/rules.gleam", "pub fn main("),
            ])
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(root <> "/dev/rules.gleam", "pub fn main(")

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          #(
            outcome.exit_code,
            contains(
              outcome.output,
              root
                <> "/dev/rules.gleam:1:13: could not parse: unexpected end of file\n",
            ),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with("Expected the words of the parser for the branch")
        },
      ),
      it("stops when the rules of the branch do not parse", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-branch", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("dev/rules.gleam", "//// The rules.\n\npub const rules = 1\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/dev/rules.gleam", "pub fn 1() {}\n")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            root
              <> "/dev/rules.gleam:1:1: could not parse: unexpected token \"pub\"\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the words of the parser for the branch")
      }),
      it("names the cause when dev is a file and not a folder", fn() {
        // Arrange
        let root =
          create_package_with("ck-dev-file", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("dev", "a file\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "could not read " <> root <> "/dev: Not a directory\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause, not a package with no rules")
      }),
      it(
        "compares with the branch of --base in a repository with no main",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-base", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          run_git(root, ["branch", "--quiet", "-m", "release/1.0"])
          start_branch(root, "feature")
          // Act
          let outcome =
            run_in_vm(
              arguments: get_command_arguments("check_base"),
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the problem of release/1.0 to be told")
        },
      ),
      it(
        "compares with the branch of --base over the base branch of the standards",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-base-wins", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          run_git(root, ["branch", "--quiet", "-m", "release/1.0"])
          start_branch(root, "feature")
          // Act
          let outcome =
            run_in_vm(
              arguments: ["check", "--base=release/1.0"],
              standards: BranchStandards(root:, base_branch: "develop"),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected --base to win over develop")
        },
      ),
      it(
        "compares with origin when the branch of --base is only on origin",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-base-origin", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          run_git(root, ["branch", "--quiet", "-m", "release/1.0"])
          run_git(root, [
            "update-ref",
            "refs/remotes/origin/release/1.0",
            "HEAD",
          ])
          start_branch(root, "feature")
          run_git(root, ["branch", "--quiet", "-D", "release/1.0"])
          // Act
          let outcome =
            run_in_vm(
              arguments: ["check", "--base=release/1.0"],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with(
            "Expected the problem of origin/release/1.0 to be told",
          )
        },
      ),
      it("fails a problem with no line on the branch of --base itself", fn() {
        // Arrange
        let root =
          create_package_with("ck-base-self", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        start_repository(root)
        run_git(root, ["branch", "--quiet", "-m", "release/1.0"])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--base=release/1.0"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with(
          "Expected the problem with no line to fail on the base branch",
        )
      }),
      it("stops when the branch of --base does not exist", fn() {
        // Arrange
        let root =
          create_package_with("ck-base-missing", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        start_repository(root)
        run_git(root, ["branch", "--quiet", "-m", "release/1.0"])
        start_branch(root, "feature")
        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--base=release/9.9"],
            standards: BaselineStandards(root:),
          )

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "check finds no branch release/9.9 and no origin/release/9.9 to compare with. Fetch it first, or give the base branch with --base=<branch>. In CI, fetch the whole history, such as with fetch-depth: 0\n\nLint.NoNestedCase, 1 error\nbuild/test-cli-ck-base-missing/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 1 problem.",
        ))
        |> or_fail_with(
          "Expected the missing branch of --base to stop the check",
        )
      }),
      it("compares a package in a folder of the repository", fn() {
        // Arrange
        let root =
          create_package_with("ck-folder", [
            #("packages/shop/gleam.toml", "name = \"shop\"\n"),
            #(
              "packages/shop/src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("packages/shop/README.md", "# Shop\n"),
          ])
        let package = root <> "/packages/shop"
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root: package),
          )
        let _ =
          run_in_vm(arguments: [], standards: BaselineStandards(root: package))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shops\n")
        save_nested(
          root <> "/packages/shop/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: BaselineStandards(root: package),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/packages/shop/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of get_fee to fail")
      }),
      it("runs only the rule of --only", fn() {
        // Arrange
        let root =
          create_package_with("ck-only", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--only=Docs.ModuleDoc"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nNot run: Lint.NoNestedCase, Docs.FenceLanguage, Docs.LinkText, Functions.FewParameters. Only a part of the rules ran.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected no problem of the other rules")
      }),
    ]),
    group("a strict check", [
      it(
        "does not count another folder of a local dependency in manifest.toml as a change of the rules",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-manifest-path", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "manifest.toml",
                "packages = [\n  { name = \"tiny\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \"local\", path = \"../tiny\" },\n]\n\n[requirements]\ntiny = { path = \"../tiny\" }\n",
              ),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/manifest.toml",
            "packages = [\n  { name = \"tiny\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \"local\", path = \"/elsewhere/tiny\" },\n]\n\n[requirements]\ntiny = { path = \"/elsewhere/tiny\" }\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          contains(outcome.output, "This branch changes the rules")
          |> should
          |> be_equal(False)
          |> or_fail_with(
            "Expected the manifest to decide a change of the rules",
          )
        },
      ),
      it(
        "counts another version in manifest.toml as a change of the rules",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-manifest-version", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "manifest.toml",
                "packages = [\n  { name = \"tiny\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \"local\", path = \"../tiny\" },\n]\n\n[requirements]\ntiny = { path = \"../tiny\" }\n",
              ),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/manifest.toml",
            "packages = [\n  { name = \"tiny\", version = \"1.1.0\", build_tools = [\"gleam\"], requirements = [], source = \"local\", path = \"../tiny\" },\n]\n\n[requirements]\ntiny = { path = \"../tiny\" }\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          contains(outcome.output, "This branch changes the rules")
          |> should
          |> be_equal(True)
          |> or_fail_with(
            "Expected the manifest to decide a change of the rules",
          )
        },
      ),
      it(
        "counts a change after the folder of a local dependency as a change of the rules",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-manifest-after", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "manifest.toml",
                "packages = [\n  { name = \"tiny\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \"local\", path = \"../tiny\" },\n]\n\n[requirements]\ntiny = { path = \"../tiny\" }\n",
              ),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/manifest.toml",
            "packages = [\n  { name = \"tiny\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \"local\", path = \"/elsewhere/tiny\" },\n]\n\n[requirements]\ntiny = { path = \"/elsewhere/tiny\", dev = true }\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          contains(outcome.output, "This branch changes the rules")
          |> should
          |> be_equal(True)
          |> or_fail_with(
            "Expected the manifest to decide a change of the rules",
          )
        },
      ),
      it(
        "passes a strict check when each problem has its line and each line its problem",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-strict-pass", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/gleam.toml",
            "name = \"ck-strict-pass\"\nversion = \"1.0.0\"\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\nNo problems. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the strict check to pass")
        },
      ),
      it(
        "fails for a line with no problem when the branch changes gleam.toml",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-strict-old", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/gleam.toml",
            "name = \"ck-strict-old\"\nversion = \"1.0.0\"\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Off: Lint.NoPanic\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. This branch made it old: a full run removes it.\nNo problems, but the check fails. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the old line to fail")
        },
      ),
      it(
        "fails for a problem with no line when the branch changes gleam.toml",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-strict-problem", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/gleam.toml",
            "name = \"ck-strict-problem\"\nversion = \"1.0.0\"\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the old problem to fail")
        },
      ),
      it("fails when rules.jsonl does not have the rules", fn() {
        // Arrange
        let root =
          create_package_with("ck-rules-file", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/standards_baseline/rules.jsonl", "")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\nNo problems, but the check fails. standards_baseline/rules.jsonl is out of date. A full run writes it.",
          errors: "",
        ))
        |> or_fail_with("Expected rules.jsonl to be out of date")
      }),
      it(
        "is strict when the branch changes a module that a module in dev imports",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-strict-import", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "dev/our_standards.gleam",
                "import shop/rules\n\npub fn main() -> Nil {\n  rules.get_limit()\n  Nil\n}\n",
              ),
              #(
                "src/shop/rules.gleam",
                "//// The limits of the rules.\n\npub fn get_limit() -> Int {\n  1\n}\n",
              ),
              #(
                "src/shop/other.gleam",
                "//// The limits of the rules.\n\npub fn get_limit() -> Int {\n  1\n}\n",
              ),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/src/shop/rules.gleam",
            "//// The limits of the rules.\n\npub fn get_limit() -> Int {\n  2\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the old problem to fail")
        },
      ),
      it(
        "is not strict when the branch changes a module that dev does not import",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-not-strict", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "dev/our_standards.gleam",
                "import shop/rules\n\npub fn main() -> Nil {\n  rules.get_limit()\n  Nil\n}\n",
              ),
              #(
                "src/shop/rules.gleam",
                "//// The limits of the rules.\n\npub fn get_limit() -> Int {\n  1\n}\n",
              ),
              #(
                "src/shop/other.gleam",
                "//// The limits of the rules.\n\npub fn get_limit() -> Int {\n  1\n}\n",
              ),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/src/shop/other.gleam",
            "//// The limits of the rules.\n\npub fn get_limit() -> Int {\n  2\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with("Expected the old problem to be told")
        },
      ),
      it(
        "fails when STANDARDS.md is out of date and the branch changes the rules",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-document-strict", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "test/shop_test.gleam",
                "//// The tests of the shop.\n\npub fn main() -> Nil {\n  Nil\n}\n",
              ),
            ])
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/gleam.toml",
            "name = \"ck-document-strict\"\nversion = \"1.0.0\"\n",
          )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: DocumentedStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Off: Lint.NoPanic\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\nNo problems, but the check fails. STANDARDS.md is out of date. A full run writes it. AGENTS.md is out of date. A full run writes it.",
            errors: "",
          ))
          |> or_fail_with("Expected STANDARDS.md to fail")
        },
      ),
      it(
        "tells that STANDARDS.md is out of date when the branch keeps the rules",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-document-told", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
              #(
                "test/shop_test.gleam",
                "//// The tests of the shop.\n\npub fn main() -> Nil {\n  Nil\n}\n",
              ),
            ])
          start_repository(root)
          start_branch(root, "feature")
          save_nested(root <> "/README.md", "# Shops\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: DocumentedStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nNo problems. STANDARDS.md is out of date. A full run writes it. AGENTS.md is out of date. A full run writes it.",
            errors: "",
          ))
          |> or_fail_with("Expected STANDARDS.md to be told")
        },
      ),
    ]),
    group("stops", [
      it("stops outside a Git repository", fn() {
        // Arrange
        let root =
          create_package_with("ck-no-repository", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["check"],
            standards: BaselineStandards(root:),
            environment: [
              #("GIT_CEILING_DIRECTORIES", get_current_directory() <> "/build"),
            ],
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(", and Git ended with the exit code 128: ")
        |> or_fail_with("Expected the message about Git")
      }),
      it(
        "passes a problem of the baseline before the first commit, as on the base branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-no-commit", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_empty_repository(root, branch: "main")

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected exit code 0: the baseline has the problem")
        },
      ),
      it(
        "fails a new problem before the first commit, as on the base branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-no-commit-new", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_empty_repository(root, branch: "main")
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected exit code 1 for the problem of get_fee")
        },
      ),
      it("stops when there is no base branch", fn() {
        // Arrange
        let root =
          create_package_with("ck-no-base", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        run_git(root, ["branch", "--quiet", "-m", "trunk"])
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "check finds no branch main and no origin/main to compare with. Fetch it first, or give the base branch with --base=<branch>. In CI, fetch the whole history, such as with fetch-depth: 0\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
          errors: "",
        ))
        |> or_fail_with("Expected the message about the base branch")
      }),
      it(
        "stops when the branch has no commit in common with the base branch",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-orphan", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          run_git(root, ["checkout", "--quiet", "--orphan", "feature"])
          save_nested(root <> "/README.md", "# Shop of another history\n")
          commit_all(root)

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "check finds no commit where this branch began on main: ",
          )
          |> or_fail_with("Expected the message about the start of the branch")
        },
      ),
      it("stops when it cannot copy the start of the branch", fn() {
        // Arrange
        let root =
          create_package_with("ck-no-copy", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["check"],
            standards: BaselineStandards(root:),
            environment: [
              #(
                "TMPDIR",
                get_current_directory() <> "/" <> root <> "/README.md",
              ),
            ],
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "check cannot copy the commit where the branch began: ",
        )
        |> or_fail_with("Expected the message about the copy")
      }),
      it("stops when the rules stop on the start of the branch", fn() {
        // Arrange
        let root =
          create_package_with("ck-old-broken", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
            #("src/broken.gleam", "pub fn {"),
          ])
        start_repository(root)
        let _ = delete(root <> "/src/broken.gleam")
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "the same rules stop on the commit where the branch began: ",
        )
        |> or_fail_with("Expected the message about the start of the branch")
      }),
      it(
        "stops when the baseline of the start of the branch has a wrong line",
        fn() {
          // Arrange
          let root =
            create_package_with("ck-old-baseline", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          save_nested(
            root <> "/standards_baseline/src/shop.gleam.jsonl",
            "{\"in\":\"fn get_price\"}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/standards_baseline/src/shop.gleam.jsonl",
            "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
          )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome.output
          |> should
          |> contain_string("this line is not a line of the baseline")
          |> or_fail_with("Expected the wrong line to be named")
        },
      ),
      it("refuses a path", fn() {
        // Arrange
        let root =
          create_package_with("ck-path", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "src/shop.gleam"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "check compares the whole package with the start of the branch, so it takes no path. Add --help to see the options",
          errors: "",
        ))
        |> or_fail_with("Expected the whole package")
      }),
    ]),
    group("a move", [
      it("follows a new name when the function calls itself by its name", fn() {
        // Arrange
        let root =
          create_package_with("mv-self", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> get_price(False, member)\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> get_cost(False, member)\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the call of itself to count as its own name")
      }),
      it("follows a new name with other white space and comments", fn() {
        // Arrange
        let root =
          create_package_with("mv-layout", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(\n  open: Bool,\n  member: Bool\n) -> Int {\n  // The price of a member.\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the layout not to count")
      }),
      it("does not follow a new name when a qualified name changes too", fn() {
        // Arrange
        let root =
          create_package_with("mv-qualified", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\nimport shop/money\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> money.get_price(1)\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\nimport shop/money\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> money.get_cost(1)\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected money.get_price to count as other code")
      }),
      it(
        "does not follow a new name that the old code called as another function",
        fn() {
          // Arrange
          let root =
            create_package_with("mv-called", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> get_cost(1)\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> get_cost(1)\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          outcome.exit_code
          |> should
          |> be_equal(1)
          |> or_fail_with(
            "Expected the call of get_cost to count as other code",
          )
        },
      ),
      it("does not follow a new name when the text of a string changes", fn() {
        // Arrange
        let root =
          create_package_with("mv-string", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> length(\"a b\")\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> length(\"a  b\")\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the text of the string to count")
      }),
      it(
        "follows a function with a new name when Git shows the same code",
        fn() {
          // Arrange
          let root =
            create_package_with("mv-name", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline was updated.",
            errors: "",
          ))
          |> or_fail_with("Expected the line to follow the new name")
        },
      ),
      it("writes the line at the new name", fn() {
        // Arrange
        let root =
          create_package_with("mv-name-line", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Act
        let written =
          read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"in\":\"fn get_cost\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
        )
        |> or_fail_with("Expected the line of fn get_cost")
      }),
      it("does not follow a new name with other code", fn() {
        // Arrange
        let root =
          create_package_with("mv-changed", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 5\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\n1 problem. standards_baseline was not written, because the run found a problem that it does not have.",
          errors: "",
        ))
        |> or_fail_with("Expected the new name to fail")
      }),
      it("does not follow a copy when the old place is still there", fn() {
        // Arrange
        let root =
          create_package_with("mv-copy", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline was not written, because the run found a problem that it does not have.",
          errors: "",
        ))
        |> or_fail_with("Expected the copy to fail")
      }),
      it("does not follow when two definitions have the old code", fn() {
        // Arrange
        let root =
          create_package_with("mv-twins", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 2 errors\n"
            <> root
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n"
            <> root
            <> "/src/shop.gleam:17:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\n2 problems. standards_baseline was not written, because the run found a problem that it does not have.",
          errors: "",
        ))
        |> or_fail_with("Expected both definitions to fail")
      }),
      it("follows a function to another file", fn() {
        // Arrange
        let root =
          create_package_with("mv-file", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline was updated.",
          errors: "",
        ))
        |> or_fail_with("Expected the line to follow the file")
      }),
      it("removes the small file of a file that moved", fn() {
        // Arrange
        let root =
          create_package_with("mv-file-gone", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Act
        let left = is_file(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        left
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no small file of src/shop.gleam")
      }),
      it("follows no move of a file that the last commit does not have", fn() {
        // Arrange
        let root =
          create_package_with("mv-not-committed", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        run_git(root, ["rm", "--cached", "--quiet", "src/shop.gleam"])
        run_git(root, ["commit", "--quiet", "--message", "Leave out the shop"])
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/cart.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nsrc/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam\" \"<new path>\"\n1 problem. standards_baseline was not written, because the run found a problem that it does not have.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem in cart.gleam to fail")
      }),
      it("follows no move of a place that the old file does not have", fn() {
        // Arrange
        let root =
          create_package_with("mv-no-old-place", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/cart.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nsrc/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam\" \"<new path>\"\n1 problem. standards_baseline was not written, because the run found a problem that it does not have.",
          errors: "",
        ))
        |> or_fail_with(
          "Expected no move of a place the old file does not have",
        )
      }),
      it(
        "names the cause when it cannot read the old file at the start of the branch",
        fn() {
          // Arrange
          let root =
            create_package_with("mv-start-folder", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          let _ = delete(root <> "/src/shop.gleam")
          save_nested(root <> "/src/shop.gleam/note.txt", "A note.\n")
          start_repository(root)
          start_branch(root, "feature")
          let _ = delete(root <> "/src/shop.gleam")
          save_nested(
            root <> "/src/cart.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          #(
            outcome.exit_code,
            contains(outcome.output, "/src/shop.gleam: Is a directory\n"),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with("Expected the cause, not a file that was not there")
        },
      ),
      it(
        "follows no move of a file that the start of the branch does not have",
        fn() {
          // Arrange
          let root =
            create_package_with("mv-start-absent", [
              #("src/start.gleam", "//// The start.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
          start_repository(root)
          start_branch(root, "feature")
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )
          let _ = delete(root <> "/src/shop.gleam")
          save_nested(
            root <> "/src/cart.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/cart.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. This branch made it old: a full run removes it.\nsrc/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam\" \"<new path>\"\n1 problem. standards_baseline/rules.jsonl is up to date.",
            errors: "",
          ))
          |> or_fail_with(
            "Expected no move of a file that the start does not have",
          )
        },
      ),
      it("names the cause when it cannot read the old file of a move", fn() {
        // Arrange
        let root =
          create_package_with("mv-old-locked", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        let blob = read_commit(root, "HEAD:src/shop.gleam")
        let object =
          root
          <> "/.git/objects/"
          <> slice(blob, 0, 2)
          <> "/"
          <> drop_start(blob, 2)
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let assert Ok(Nil) = set_permissions_octal(object, 0o000)

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))
        let assert Ok(Nil) = set_permissions_octal(object, 0o444)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "ended with the exit code 128: error: unable to open loose object "
              <> blob
              <> ": Permission denied",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the cause, not lines that are dropped")
      }),
      it("does not move lines to a place that has lines", fn() {
        // Arrange
        let root =
          create_package_with("mv-taken", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nsrc/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. The next full run removes it.\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the old line to stay at fn get_price")
      }),
      it("follows a new name in a branch", fn() {
        // Arrange
        let root =
          create_package_with("mv-branch", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "feature")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the line to follow the new name")
      }),
      it("follows no move outside Git", fn() {
        // Arrange
        let root =
          create_package_with("mv-no-git", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: [],
            standards: BaselineStandards(root:),
            environment: [
              #("GIT_CEILING_DIRECTORIES", get_current_directory() <> "/build"),
            ],
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Lint.NoNestedCase, 1 error\n"
            <> root
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\n1 problem. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
            <> root
            <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
          errors: "",
        ))
        |> or_fail_with("Expected the new name to fail")
      }),
    ]),
  ])
}
