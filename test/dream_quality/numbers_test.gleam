//// `--numbers`: the count and the percentage of each rule, and on a
//// branch the change from the commit where the branch began. Each test
//// makes its own Git repository.

import dream_quality/result.{FileCount, RuleNumbers, UnknownFiles, get_percent}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  BaselineStandards, CommitChecklistStandards, LineOneTextRule, MessageStandards,
  MissingFilesRule, NoNestedCase, RootedStandards, run_in_vm,
}
import fixtures/git_branches.{run_git, start_branch}
import fixtures/projects.{create_package_with, start_repository}
import gleam/option.{None, Some}
import gleam/string.{contains, split_once, trim_end}
import simplifile.{delete, read, write}

pub fn tests() -> TestSuite {
  describe("the numbers of each rule", [
    group("a run with no branch", [
      it("shows no numbers without --numbers", fn() {
        // Arrange
        let root =
          create_package_with("nb-off", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        contains(outcome.output, "Numbers:")
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no block of numbers")
      }),
      it(
        "shows the count, the files with none and the percentage of a rule",
        fn() {
          // Arrange
          let root =
            create_package_with("nb-plain", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #(
                "src/fee.gleam",
                "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
              ),
            ])

          // Act
          let outcome =
            run_in_vm(
              arguments: ["--numbers"],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "Lint.NoNestedCase         1 problem    1 of 2 files have none   50.0%",
          )
          |> or_fail_with("Expected the numbers of Lint.NoNestedCase")
        },
      ),
      it("says why a run out of Git has no comparison", fn() {
        // Arrange
        let root =
          create_package_with("nb-no-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "No comparison with the commit where the branch began: ",
        )
        |> or_fail_with("Expected the reason")
      }),
      it("gives no percentage for a rule with no file", fn() {
        // Arrange
        let root =
          create_package_with("nb-zero", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "Docs.FenceLanguage        0 problems   0 of 0 files have none\n",
        )
        |> or_fail_with("Expected the counts with no percentage")
      }),
      it("rounds 661 of 662 files down to 99.8", fn() {
        // Arrange
        let numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 661, whole: 662),
          )

        // Act
        let percent = get_percent(numbers)

        // Assert
        percent
        |> should
        |> be_equal(Some("99.8"))
        |> or_fail_with("Expected 99.8, never 100 with a file left")
      }),
      it("gives 100 only when each file has none", fn() {
        // Arrange
        let numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 0,
            files: FileCount(clean: 662, whole: 662),
          )

        // Act
        let percent = get_percent(numbers)

        // Assert
        percent
        |> should
        |> be_equal(Some("100"))
        |> or_fail_with("Expected 100")
      }),
      it(
        "gives no percentage for a rule that names files it does not read",
        fn() {
          // Arrange
          let numbers =
            RuleNumbers(
              rule: "Files.Required",
              problems: 0,
              files: UnknownFiles,
            )

          // Act
          let percent = get_percent(numbers)

          // Assert
          percent
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected no percentage")
        },
      ),
    ]),
    group("a branch", [
      it(
        "shows no change and no percentage for a rule with no file on both sides",
        fn() {
          // Arrange
          let root =
            create_package_with("nb-none-same", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
            ])
          start_repository(root)
          start_branch(root, "feature")
          let assert Ok(Nil) =
            write(
              root <> "/src/fee.gleam",
              "pub fn get_fee() -> Int {\n  1\n}\n",
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check", "--numbers"],
              standards: RootedStandards(
                rules: [NoNestedCase(max_depth: 1), LineOneTextRule(paths: [])],
                root:,
              ),
            )

          // Assert
          outcome.output
          |> should
          |> contain_string("no change: 0 problems\n")
          |> or_fail_with("Expected no change with no percentage")
        },
      ),
      it("shows only the problems of a rule that counts no files", fn() {
        // Arrange
        let root =
          create_package_with("nb-unknown-change", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        start_repository(root)
        start_branch(root, "feature")
        let assert Ok(Nil) = write(root <> "/NOTES.md", "Notes\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: RootedStandards(
              rules: [
                NoNestedCase(max_depth: 1),
                MissingFilesRule(wanted: ["NOTES.md", "TODO.md"]),
              ],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("2 -> 1 problem\n")
        |> or_fail_with("Expected only the problems")
      }),
      it("counts the messages of a rule of messages", fn() {
        // Arrange
        let root =
          create_package_with("nb-messages", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        start_repository(root)
        start_branch(root, "feature")
        let assert Ok(Nil) =
          write(root <> "/src/fee.gleam", "pub fn get_fee() -> Int {\n  1\n}\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--numbers"],
            standards: MessageStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(" messages have none")
        |> or_fail_with("Expected the messages as the unit")
      }),
      it("gives no line to a rule that a person checks", fn() {
        // Arrange
        let root =
          create_package_with("nb-reader", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--numbers"],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        contains(outcome.output, "Docs.CommentsAreTrue")
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no line for the rule of a reader")
      }),
      it("shows the change of a rule when the branch adds a problem", fn() {
        // Arrange
        let root =
          create_package_with("nb-added", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/fee.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("1 -> 2 problems   50.0% -> 0.0% of files have none")
        |> or_fail_with("Expected the change")
      }),
      it("shows no change when the branch changes no number", fn() {
        // Arrange
        let root =
          create_package_with("nb-same", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) = write(root <> "/README.md", "# Shop\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("no change: 1 problem, 50.0%")
        |> or_fail_with("Expected no change")
      }),
      it("shows no change when the branch adds a file with no problem", fn() {
        // Arrange
        let root =
          create_package_with("nb-same-more", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/tax.gleam",
            "//// The tax.\n\npub fn get_tax() -> Int {\n  1\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "Functions.FewParameters   no change: 0 problems, 100%",
        )
        |> or_fail_with("Expected no change")
      }),
      it("counts a removed file that had a problem", fn() {
        // Arrange
        let root =
          create_package_with("nb-removed", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) = delete(root <> "/src/shop.gleam")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("1 -> 0 problems   50.0% -> 100% of files have none")
        |> or_fail_with("Expected the removed file")
      }),
      it("counts an added file with a problem", fn() {
        // Arrange
        let root =
          create_package_with("nb-new-file", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/cart.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("1 -> 2 problems   50.0% -> 33.3% of files have none")
        |> or_fail_with("Expected the added file")
      }),
      it("counts a file renamed with a change", fn() {
        // Arrange
        let root =
          create_package_with("nb-renamed", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        run_git(root, ["mv", "src/shop.gleam", "src/store.gleam"])
        let assert Ok(Nil) =
          write(
            root <> "/src/store.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_tax(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("1 -> 2 problems   50.0% -> 50.0% of files have none")
        |> or_fail_with("Expected the renamed file")
      }),
      it("counts a file with a new exception as a file with a problem", fn() {
        // Arrange
        let root =
          create_package_with("nb-exception", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      // nolint:Lint.NoNestedCase -- the two prices come from the list of the shop\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("1 -> 0 problems   50.0% -> 50.0% of files have none")
        |> or_fail_with(
          "Expected the file with the exception to stay a file with a problem",
        )
      }),
      it("says why a branch that changes the rules has no comparison", fn() {
        // Arrange
        let root =
          create_package_with("nb-rules", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/gleam.toml",
            "name = \"nb-rules\"\nversion = \"1.0.1\"\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "No comparison with the commit where the branch began: the branch changes the rules.",
        )
        |> or_fail_with("Expected the reason")
      }),
      it("says why the base branch has no comparison", fn() {
        // Arrange
        let root =
          create_package_with("nb-base", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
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
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "No comparison with the commit where the branch began: the run is on the base branch.",
        )
        |> or_fail_with("Expected the reason")
      }),
    ]),
    group("the other outputs", [
      it("compares a branch with no problem with the start", fn() {
        // Arrange
        let root =
          create_package_with("nb-clean", [
            #("README.md", "# Shop\n"),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/tax.gleam",
            "//// The tax.\n\npub fn get_tax() -> Int {\n  1\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        #(
          contains(
            outcome.output,
            "Functions.FewParameters   no change: 0 problems, 100%",
          ),
          contains(outcome.output, "No comparison"),
        )
        |> should
        |> be_equal(#(True, False))
        |> or_fail_with("Expected no change, and a comparison")
      }),
      it("shows the change again from a saved log", fn() {
        // Arrange
        let root =
          create_package_with("nb-saved", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/fee.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
        let shown =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )
        let _saved =
          run_in_vm(
            arguments: [
              "check",
              "--numbers",
              "--save-result=" <> root <> "/run.sarif",
            ],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", root <> "/run.sarif"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with("Expected the text of the check")
      }),
      it("shows the change in the summary of a pull request", fn() {
        // Arrange
        let root =
          create_package_with("nb-github", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/fee.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--reporter=github"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("1 -> 2 problems, 50.0% -> 0.0% of files have none")
        |> or_fail_with("Expected the change in the summary")
      }),
      it(
        "puts the problems before the numbers in the summary of a pull request",
        fn() {
          // Arrange
          let root =
            create_package_with("nb-gh-order", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #(
                "src/fee.gleam",
                "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
          let assert Ok(Nil) =
            write(
              root <> "/src/fee.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check", "--reporter=github"],
              standards: BaselineStandards(root:),
            )

          // Assert
          let before_numbers = case split_once(outcome.output, "<details>") {
            Ok(#(before, _after)) -> before
            Error(Nil) -> ""
          }
          contains(before_numbers, "case nested inside case")
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the problem before the numbers")
        },
      ),
      it("puts the rules with no change inside a details element", fn() {
        // Arrange
        let root =
          create_package_with("nb-gh-details", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/fee.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--reporter=github"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("<details><summary>8 rules with no change</summary>")
        |> or_fail_with(
          "Expected the 8 rules with no change in a details element",
        )
      }),
      it(
        "counts the old problems of the baseline in the summary of a pull request",
        fn() {
          // Arrange
          let root =
            create_package_with("nb-gh-old", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #(
                "src/fee.gleam",
                "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
          let assert Ok(Nil) =
            write(
              root <> "/src/fee.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check", "--reporter=github"],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome.output
          |> should
          |> contain_string(
            "Baseline: 1 problem in 1 file. The baseline holds them, so they do not fail this branch.",
          )
          |> or_fail_with("Expected the count of the old problems")
        },
      ),
      it("gives the numbers of the guide", fn() {
        // Arrange
        let root =
          create_package_with("nb-guide", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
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
        let assert Ok(Nil) =
          write(
            root <> "/src/fee.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

        let assert Ok(expected) = read("test/snippets/output/numbers.txt")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(trim_end(expected))
        |> or_fail_with("Expected the text of test/snippets/output/numbers.txt")
      }),
    ]),
  ])
}
