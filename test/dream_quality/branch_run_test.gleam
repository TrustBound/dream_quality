//// A full run in a branch: it judges each problem as `check` does, and
//// writes the baseline. The Git hooks give it `--git-dir` and
//// `--package-path`.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{BaselineStandards, Printed, run_in_vm, run_in_vm_with}
import fixtures/git_branches.{
  add_worktree, commit_all, copy_without_git, run_git, run_merge_with_conflict,
  run_rebase_with_conflict, start_branch,
}
import fixtures/init_folders.{read_text, save_nested}
import fixtures/packages.{get_current_directory}
import fixtures/projects.{
  create_package_with, create_project_folder, start_repository,
}
import simplifile.{delete}

/// A module with one problem of `Lint.NoNestedCase`, in `fn get_price`.
const shop_source =
  "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n"

/// A second function with one problem of `Lint.NoNestedCase`.
const fee_source =
  "\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 3\n        False -> 4\n      }\n    False -> 0\n  }\n}\n"

/// The module with no problem.
const good_source =
  "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n"

pub fn tests() -> TestSuite {
  describe("a full run in a branch", [
    it(
      "tells a problem of the base branch that nobody recorded, and passes",
      fn() {
        // Arrange
        let root =
          create_package_with("br-old", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
        commit_all(root)
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
        commit_all(root)

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of main to be told")
      },
    ),
    it(
      "writes no line for a problem of the base branch that nobody recorded",
      fn() {
        // Arrange
        let root =
          create_package_with("br-old-line", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
        commit_all(root)
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
        commit_all(root)
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Act
        let written =
          read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
        )
        |> or_fail_with("Expected no line for the problem of main")
      },
    ),
    it("fails a full run for a problem that the branch added", fn() {
      // Arrange
      let root =
        create_package_with("br-new", [
          #("src/shop.gleam", shop_source),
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
      save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
      commit_all(root)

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
      |> or_fail_with("Expected the problem of the branch to fail")
    }),
    it("keeps the baseline when the branch must answer for a problem", fn() {
      // Arrange
      let root =
        create_package_with("br-new-kept", [
          #("src/shop.gleam", shop_source),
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
      save_nested(root <> "/src/shop.gleam", good_source <> fee_source)
      commit_all(root)
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

      // Act
      let kept = read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

      // Assert
      kept
      |> should
      |> be_equal(
        "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
      )
      |> or_fail_with("Expected the old line to stay")
    }),
    it("fails a full run when a repaired problem comes back with no line", fn() {
      // Arrange
      let root =
        create_package_with("br-back", [
          #("src/shop.gleam", shop_source),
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
      save_nested(root <> "/src/shop.gleam", good_source)
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      commit_all(root)
      save_nested(root <> "/src/shop.gleam", shop_source)
      commit_all(root)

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
          <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper (the baseline at the start of this branch has a line for fn get_price, and this branch removed it)\n\nOff: Lint.NoPanic\n1 problem. standards_baseline was not written, because the run found a problem that it does not have.",
        errors: "",
      ))
      |> or_fail_with("Expected the problem that came back to fail")
    }),
    it("fails a full run on the base branch for a problem with no line", fn() {
      // Arrange
      let root =
        create_package_with("br-main", [
          #("src/shop.gleam", shop_source),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
      commit_all(root)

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
      |> or_fail_with("Expected the problem to fail on main")
    }),
    it("is strict in a branch that changes the rules", fn() {
      // Arrange
      let root =
        create_package_with("br-strict", [
          #("src/shop.gleam", shop_source),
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
        "name = \"br-strict\"\nversion = \"1.0.0\"\n",
      )
      commit_all(root)

      // Act
      let outcome =
        run_in_vm(arguments: [], standards: BaselineStandards(root:))

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\nNo problems. standards_baseline is up to date.",
        errors: "",
      ))
      |> or_fail_with("Expected a strict run")
    }),
    it(
      "tells the problems of the base branch in a merge that is not committed yet",
      fn() {
        // Arrange
        let root =
          create_package_with("br-merge", [
            #("src/shop.gleam", shop_source),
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
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "main"])
        save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "feature"])
        run_git(root, ["merge", "--quiet", "--no-commit", "--no-ff", "main"])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of main to be told in the merge")
      },
    ),
    it("tells the problems of the base branch in a merge with a conflict", fn() {
      // Arrange
      let root =
        create_package_with("br-merge-conflict", [
          #("src/shop.gleam", shop_source),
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
      save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
      commit_all(root)
      run_git(root, ["checkout", "--quiet", "main"])
      save_nested(root <> "/README.md", "# Shop\n\nThe fees.\n")
      save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
      commit_all(root)
      run_git(root, ["checkout", "--quiet", "feature"])
      run_merge_with_conflict(root, "main")
      save_nested(root <> "/README.md", "# Shop\n\nThe prices and the fees.\n")
      run_git(root, ["add", "README.md"])

      // Act
      let outcome =
        run_in_vm(arguments: [], standards: BaselineStandards(root:))

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
        errors: "",
      ))
      |> or_fail_with(
        "Expected the problem of main to be told after the conflict",
      )
    }),
    it(
      "tells the problems of the base branch in a rebase that stops for a conflict",
      fn() {
        // Arrange
        let root =
          create_package_with("br-rebase", [
            #("src/shop.gleam", shop_source),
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
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "main"])
        save_nested(root <> "/README.md", "# Shop\n\nThe fees.\n")
        save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "feature"])
        run_rebase_with_conflict(root, "main")
        save_nested(
          root <> "/README.md",
          "# Shop\n\nThe prices and the fees.\n",
        )
        run_git(root, ["add", "README.md"])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem of main to be told in the rebase")
      },
    ),
    it(
      "tells the problems of the base branch when it is the second branch of an octopus merge",
      fn() {
        // Arrange
        let root =
          create_package_with("br-octopus", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_branch(root, "side")
        save_nested(root <> "/NOTES.md", "# Notes\n")
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "main"])
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "main"])
        save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
        commit_all(root)
        run_git(root, ["checkout", "--quiet", "feature"])
        run_git(root, ["merge", "--quiet", "--no-commit", "side", "main"])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected each branch of the octopus merge to count")
      },
    ),
    it(
      "fails each problem with no line when it cannot copy the start of the branch",
      fn() {
        // Arrange
        let root =
          create_package_with("br-no-copy", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
          ])
        start_repository(root)
        start_branch(root, "feature")

        // Act
        let outcome =
          run_in_vm_with(
            arguments: [],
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
          "The run cannot copy the commit where the branch began: ",
        )
        |> or_fail_with("Expected the note about the copy")
      },
    ),
    it(
      "fails each problem with no line when the rules stop on the start of the branch",
      fn() {
        // Arrange
        let root =
          create_package_with("br-old-broken", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
            #("src/broken.gleam", "pub fn {"),
          ])
        start_repository(root)
        start_branch(root, "feature")
        let _ = delete(root <> "/src/broken.gleam")
        commit_all(root)

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "the same rules stop on the commit where the branch began: ",
        )
        |> or_fail_with("Expected the note about the start of the branch")
      },
    ),
    it(
      "fails each problem with no line when the baseline of the start of the branch has a wrong line",
      fn() {
        // Arrange
        let root =
          create_package_with("br-old-baseline", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
          ])
        save_nested(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
          "{\"in\":\"fn get_price\"}\n",
        )
        start_repository(root)
        start_branch(root, "feature")
        let _ = delete(root <> "/standards_baseline/src/shop.gleam.jsonl")
        commit_all(root)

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
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\n1 problem. standards_baseline was not written, because the run found a problem that it does not have. The run cannot read the baseline of the commit where the branch began, at standards_baseline/src/shop.gleam.jsonl:1. So each problem with no line fails, as on the base branch.",
          errors: "",
        ))
        |> or_fail_with("Expected the note about the baseline of the start")
      },
    ),
    it("stops when --git-dir is empty", fn() {
      // Arrange
      let root =
        create_package_with("br-flag-empty", [
          #("src/shop.gleam", good_source),
          #("README.md", "# Shop\n"),
        ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["--git-dir=", "--package-path="],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "--git-dir=<Git folder> and --package-path=<folder of the package in the repository> go together, once each. The Git hooks give them. --package-path= is empty for a package at the root of the repository. Add --help to see the options",
        errors: "",
      ))
      |> or_fail_with("Expected a Git folder in --git-dir")
    }),
    it("stops when --git-dir has no --package-path", fn() {
      // Arrange
      let root =
        create_package_with("br-flag-one", [
          #("src/shop.gleam", good_source),
          #("README.md", "# Shop\n"),
        ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["--git-dir=.git"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "--git-dir=<Git folder> and --package-path=<folder of the package in the repository> go together, once each. The Git hooks give them. --package-path= is empty for a package at the root of the repository. Add --help to see the options",
        errors: "",
      ))
      |> or_fail_with("Expected the flags to go together")
    }),
    it("stops when --git-dir and --package-path come with the word fix", fn() {
      // Arrange
      let root =
        create_package_with("br-flag-fix", [
          #("src/shop.gleam", good_source),
          #("README.md", "# Shop\n"),
        ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--git-dir=.git", "--package-path="],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "--git-dir and --package-path go only with a full run or check of the whole package, with no word such as fix, explain or baseline, no path and no --only. Add --help to see the options",
        errors: "",
      ))
      |> or_fail_with("Expected the flags only with a full run")
    }),
    it("stops when --git-dir is given twice", fn() {
      // Arrange
      let root =
        create_package_with("br-flag-twice", [
          #("src/shop.gleam", good_source),
          #("README.md", "# Shop\n"),
        ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["--git-dir=.git", "--git-dir=.git", "--package-path="],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "--git-dir=<Git folder> and --package-path=<folder of the package in the repository> go together, once each. The Git hooks give them. --package-path= is empty for a package at the root of the repository. Add --help to see the options",
        errors: "",
      ))
      |> or_fail_with("Expected one Git folder")
    }),
    it("stops a full run when --git-dir does not name a Git folder", fn() {
      // Arrange
      let root =
        create_package_with("br-flag-none", [
          #("src/shop.gleam", good_source),
          #("README.md", "# Shop\n"),
        ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["--git-dir=build/no-such-folder", "--package-path="],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "The run needs the Git repository of build/no-such-folder, and Git ended with the exit code 128: fatal: not a git repository: 'build/no-such-folder'\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        errors: "",
      ))
      |> or_fail_with("Expected a Git folder")
    }),
    it("stops check when --git-dir does not name a Git folder", fn() {
      // Arrange
      let root =
        create_package_with("br-flag-none-check", [
          #("src/shop.gleam", good_source),
          #("README.md", "# Shop\n"),
        ])

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "check",
            "--git-dir=build/no-such-folder",
            "--package-path=",
          ],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "check needs the Git repository of build/no-such-folder, and Git ended with the exit code 128: fatal: not a git repository: 'build/no-such-folder'\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        errors: "",
      ))
      |> or_fail_with("Expected a Git folder for check")
    }),
    it(
      "compares a copy of the package outside the repository with its Git folder",
      fn() {
        // Arrange
        let root =
          create_package_with("br-copy", [
            #("src/shop.gleam", shop_source),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
        commit_all(root)
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
        commit_all(root)
        let copy = "build/test-cli-br-copy room/ü 'q\""
        copy_without_git(from: root, to: copy)

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "--git-dir=" <> get_current_directory() <> "/" <> root <> "/.git",
              "--package-path=",
            ],
            standards: BaselineStandards(root: copy),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with(
          "Expected the copy to compare with the start of the branch",
        )
      },
    ),
    it("compares a copy of a package in a folder of the repository", fn() {
      // Arrange
      let repository = "build/test-cli-br-sub"
      create_project_folder(repository)
      let root =
        create_package_with("br-sub/pkg one", [
          #("src/shop.gleam", shop_source),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(repository)
      save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
      commit_all(root)
      start_branch(repository, "feature")
      save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
      commit_all(repository)
      let copy = "build/test-cli-br-sub-copy"
      copy_without_git(from: repository, to: copy)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "--git-dir=" <> repository <> "/.git",
            "--package-path=pkg one",
          ],
          standards: BaselineStandards(root: copy <> "/pkg one"),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
        errors: "",
      ))
      |> or_fail_with("Expected the package in a folder to compare")
    }),
    it("takes the path of the package with a slash at its end", fn() {
      // Arrange
      let repository = "build/test-cli-br-slash"
      create_project_folder(repository)
      let root =
        create_package_with("br-slash/pkg one", [
          #("src/shop.gleam", shop_source),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(repository)
      save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
      commit_all(root)
      start_branch(repository, "feature")
      save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
      commit_all(repository)
      let copy = "build/test-cli-br-slash-copy"
      copy_without_git(from: repository, to: copy)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "--git-dir=" <> repository <> "/.git",
            "--package-path=pkg one/",
          ],
          standards: BaselineStandards(root: copy <> "/pkg one"),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
        errors: "",
      ))
      |> or_fail_with("Expected the path with a slash to compare")
    }),
    it("reads the branch of a linked worktree from its own Git folder", fn() {
      // Arrange
      let root =
        create_package_with("br-wt", [
          #("src/shop.gleam", shop_source),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      save_nested(root <> "/src/shop.gleam", shop_source <> fee_source)
      commit_all(root)
      let worktree = get_current_directory() <> "/build/test-cli-br-wt-tree"
      add_worktree(root, folder: worktree, branch: "feature")
      save_nested(worktree <> "/README.md", "# Shop\n\nThe prices.\n")
      commit_all(worktree)
      let copy = "build/test-cli-br-wt-copy"
      copy_without_git(from: worktree, to: copy)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "--git-dir=" <> root <> "/.git/worktrees/test-cli-br-wt-tree",
            "--package-path=",
          ],
          standards: BaselineStandards(root: copy),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nBefore this branch: 1 problem of Lint.NoNestedCase with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline is up to date.",
        errors: "",
      ))
      |> or_fail_with("Expected the branch of the worktree")
    }),
  ])
}
