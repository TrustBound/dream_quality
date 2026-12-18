//// The baseline: a full run, `baseline record`, the comparison with the
//// lines, the places that are gone, and `baseline rename`.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  BaselineStandards, LinedStandards, Printed, run_in_vm, run_in_vm_at,
}
import fixtures/init_folders.{
  get_command_arguments, read_output, read_text, save_nested, set_read_only,
}
import fixtures/projects.{create_package_with, start_repository}
import gleam/option.{Some}
import gleam/string.{contains}
import simplifile.{delete, is_directory, is_file}
import snippets/doc/baseline_settings.{get_baseline_settings}
import snippets/doc/baseline_states.{create_recorded_run, describe_gone}

pub fn tests() -> TestSuite {
  describe("the baseline", [
    group("a full run", [
      it("fails for a problem that the baseline does not have", fn() {
        // Arrange
        let root =
          create_package_with("bl-new", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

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
            <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\n1 problem. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
            <> root
            <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem to fail the run")
      }),
      it(
        "names baseline record and the rule when each new problem is a warning, and passes",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-warning", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          #(
            outcome.exit_code,
            contains(
              outcome.output,
              "standards_baseline was not written, because the run found a problem that it does not have. Each of them is a warning, which does not fail the run. To accept them, run baseline record with each rule: Functions.FewParameters.",
            ),
          )
          |> should
          |> be_equal(#(0, True))
          |> or_fail_with("Expected exit 0 and the command with the rule")
        },
      ),
      it("names no command when an error is new beside the warning", fn() {
        // Arrange
        let root =
          create_package_with("bl-warning-error", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "does not have. The run needs the Git repository of",
          ),
          contains(outcome.output, "baseline record"),
        )
        |> should
        |> be_equal(#(1, True, False))
        |> or_fail_with("Expected exit 1, and no command for an error")
      }),
      it("writes the baseline after baseline record of the warning", fn() {
        // Arrange
        let root =
          create_package_with("bl-warning-record", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Functions.FewParameters"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        #(
          outcome.exit_code,
          contains(outcome.output, "Baseline: 1 problem in 1 file"),
          contains(outcome.output, "baseline record"),
        )
        |> should
        |> be_equal(#(0, True, False))
        |> or_fail_with("Expected the recorded warning, and no command")
      }),
      it("writes no baseline while a problem is not recorded", fn() {
        // Arrange
        let root =
          create_package_with("bl-kept", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        let folder = is_directory(root <> "/standards_baseline")

        // Assert
        folder
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no folder")
      }),
      it("names the cause when check cannot read rules.jsonl", fn() {
        // Arrange
        let root =
          create_package_with("bl-rules-folder", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
            #("standards_baseline/rules.jsonl/inner", ""),
          ])
        start_repository(root)

        // Act
        let printed =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))

        // Assert
        printed
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "build/test-cli-bl-rules-folder/standards_baseline/rules.jsonl: the run cannot read or write the baseline here: Is a directory\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
          errors: "",
        ))
        |> or_fail_with(
          "Expected the cause, not a rules.jsonl that counts as out of date",
        )
      }),
      it(
        "names the cause when the folder of the baseline links to itself",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-folder-loop", [
              #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
              #("README.md", "# Shop\n"),
            ])
          let assert Ok(Nil) =
            simplifile.create_symlink(
              "standards_baseline",
              root <> "/standards_baseline",
            )

          // Act
          let printed =
            run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          #(
            printed.exit_code,
            contains(
              printed.output,
              root
                <> "/standards_baseline: the run cannot read or write the baseline here: Too many levels of symbolic links\n",
            ),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with("Expected the cause, not a folder that is not there")
        },
      ),
      it("writes only rules.jsonl when the package has no problem", fn() {
        // Arrange
        let root =
          create_package_with("bl-clean", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        let written = read_text(root <> "/standards_baseline/rules.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"rule\":\"Docs.FenceLanguage\",\"severity\":\"error\",\"settings\":{},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Docs.LinkText\",\"severity\":\"error\",\"settings\":{\"texts\":[\"click here\"]},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Docs.ModuleDoc\",\"severity\":\"error\",\"settings\":{},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Exceptions.NoReason\",\"severity\":\"error\",\"settings\":{},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Exceptions.Repeated\",\"severity\":\"error\",\"settings\":{},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Exceptions.UnknownRule\",\"severity\":\"error\",\"settings\":{},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Exceptions.Unused\",\"severity\":\"error\",\"settings\":{},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Functions.FewParameters\",\"severity\":\"warn\",\"settings\":{\"max_unlabelled\":2},\"include\":[],\"exclude\":[]}\n{\"rule\":\"Lint.NoNestedCase\",\"severity\":\"error\",\"settings\":{\"max_depth\":1},\"include\":[],\"exclude\":[]}\n",
        )
        |> or_fail_with("Expected the rules that are on")
      }),
      it("writes nothing with --only", fn() {
        // Arrange
        let root =
          create_package_with("bl-only", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["--only=Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let folder = is_directory(root <> "/standards_baseline")

        // Assert
        folder
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no folder")
      }),
      it("writes nothing for a run with paths", fn() {
        // Arrange
        let root =
          create_package_with("bl-paths", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: [root <> "/src/shop.gleam"],
            standards: BaselineStandards(root:),
          )
        let folder = is_directory(root <> "/standards_baseline")

        // Assert
        folder
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no folder")
      }),
    ]),
    group("record", [
      it("writes the line of each problem of the rule", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-line", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let written =
          read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        written
        |> should
        |> be_equal(read_text("test/snippets/output/baseline_line.jsonl"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/baseline_line.jsonl",
        )
      }),
      it(
        "says what it recorded, that the folder is new, and what still fails",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-rec-say", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n\n```\nprice\n```\n"),
            ])

          // Act
          let outcome =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Docs.FenceLanguage, 1 error\n"
              <> root
              <> "/README.md:3:1: [Docs.FenceLanguage] this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\n1 problem. standards_baseline was written.",
            errors: "",
          ))
          |> or_fail_with("Expected the fence problem and the baseline line")
        },
      ),
      it("passes the next run and counts the recorded problems", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-pass", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: get_command_arguments("baseline_record"),
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: read_output("baseline_next_run"),
          errors: "",
        ))
        |> or_fail_with(
          "Expected the text of test/snippets/output/baseline_next_run.txt",
        )
      }),
      it("places a problem of a text file in the place file", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-file", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n\n```\nprice\n```\n"),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Docs.FenceLanguage"],
            standards: BaselineStandards(root:),
          )
        let written = read_text(root <> "/standards_baseline/README.md.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"in\":\"file\",\"rule\":\"Docs.FenceLanguage\",\"code\":\"```\"}\n",
        )
        |> or_fail_with("Expected the place file")
      }),
      it("writes the line of an exception with its reason", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-exception", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      // nolint:Lint.NoNestedCase -- the two prices come from the list of the shop\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        let written =
          read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"exception\":\"the two prices come from the list of the shop\"}\n",
        )
        |> or_fail_with("Expected the exception line")
      }),
      it("refuses a rule that the standards do not have", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-unknown", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNested"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "baseline record names an unknown rule: Lint.NoNested. The rules of the standards are Exceptions.NoReason, Exceptions.UnknownRule, Exceptions.Repeated, Exceptions.Unused, Lint.NoNestedCase, Docs.ModuleDoc, Docs.FenceLanguage, Docs.LinkText, Functions.FewParameters, Lint.NoPanic",
          errors: "",
        ))
        |> or_fail_with("Expected the unknown rule")
      }),
      it("refuses a rule that is off", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-off", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoPanic"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "baseline record names Lint.NoPanic, and that rule is off, so it has no problem to record",
          errors: "",
        ))
        |> or_fail_with("Expected the rule to be off")
      }),
      it("refuses standards with no baseline", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-none", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: LinedStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "the standards have no baseline, so this command has nothing to change: add set_baseline(\"standards_baseline\") to the standards",
          errors: "",
        ))
        |> or_fail_with("Expected the missing baseline")
      }),
      it("refuses a path", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-path", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "record",
              "Lint.NoNestedCase",
              "src/shop.gleam",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "baseline record and baseline rename work on the whole package, so they take no path and no --only. Add --help to see the options",
          errors: "",
        ))
        |> or_fail_with("Expected the whole package")
      }),
      it("refuses the word baseline with no command", fn() {
        // Arrange
        let root =
          create_package_with("bl-word", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["baseline"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "baseline takes record <rule>, or rename <old> <new>. The name of a file is its path, such as src/shop/cart.gleam, and the name of a definition adds it after a colon, such as src/shop/cart.gleam:fn load_cart. Add --help to see the options",
          errors: "",
        ))
        |> or_fail_with("Expected the commands of the baseline")
      }),
      it("records nothing in a run that stopped with a diagnostic", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-diag", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
            #("src/broken.gleam", "pub fn {"),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let folder = is_directory(root <> "/standards_baseline")

        // Assert
        folder
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no folder")
      }),
    ]),
    group("the comparison", [
      it(
        "fails a second problem in a recorded function, and says how many",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-worse", [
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
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False ->\n      case member {\n        True -> 3\n        False -> 4\n      }\n  }\n}\n",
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
              <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper (fn get_price has 2 problems of this rule, and the baseline has 1)\n"
              <> root
              <> "/src/shop.gleam:11:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper (fn get_price has 2 problems of this rule, and the baseline has 1)\n\nOff: Lint.NoPanic\n2 problems. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
              <> root
              <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
            errors: "",
          ))
          |> or_fail_with("Expected both problems with the counts")
        },
      ),
      it("removes the small file when the last problem is gone", fn() {
        // Arrange
        let root =
          create_package_with("bl-fixed", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )

        // Act
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        is_file(root <> "/standards_baseline/src/shop.gleam.jsonl")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no small file")
      }),
      it("says that the baseline was updated when a problem is gone", fn() {
        // Arrange
        let root =
          create_package_with("bl-fixed-say", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nNo problems. standards_baseline was updated.",
          errors: "",
        ))
        |> or_fail_with("Expected the update")
      }),
      it("reads the lines of both sides of a conflict", fn() {
        // Arrange
        let root =
          create_package_with("bl-conflict", [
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
        save_nested(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
          "<<<<<<< ours\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n=======\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n>>>>>>> theirs\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 2 problems in 1 file\nNo problems. standards_baseline was updated.",
          errors: "",
        ))
        |> or_fail_with("Expected the two lines to cover both problems")
      }),
      it("stops for a line that is not a line of the baseline", fn() {
        // Arrange
        let root =
          create_package_with("bl-broken", [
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

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: root
            <> "/standards_baseline/src/shop.gleam.jsonl:1: this line is not a line of the baseline: correct it, or remove it and run the standards again\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 1 problem, which it did not compare with the baseline. "
            <> root
            <> "/standards_baseline could not be read, so the run does not show these problems: correct the baseline, and run again.",
          errors: "",
        ))
        |> or_fail_with("Expected the line to be named")
      }),
      it(
        "names a line of the baseline with no ./ before its path, when the root is .",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-broken-here", [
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

          // Act
          let outcome =
            run_in_vm_at(
              folder: root,
              arguments: [],
              standards: BaselineStandards(root: "."),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 2,
            output: "standards_baseline/src/shop.gleam.jsonl:1: this line is not a line of the baseline: correct it, or remove it and run the standards again\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 1 problem, which it did not compare with the baseline. standards_baseline could not be read, so the run does not show these problems: correct the baseline, and run again.",
            errors: "",
          ))
          |> or_fail_with("Expected the path with no ./")
        },
      ),
      it(
        "says how many problems it did not compare with a broken baseline",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-broken-two", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          save_nested(
            root <> "/standards_baseline/src/shop.gleam.jsonl",
            "{\"in\":\"fn get_price\"}\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 2,
            output: root
              <> "/standards_baseline/src/shop.gleam.jsonl:1: this line is not a line of the baseline: correct it, or remove it and run the standards again\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 2 problems, which it did not compare with the baseline. "
              <> root
              <> "/standards_baseline could not be read, so the run does not show these problems: correct the baseline, and run again.",
            errors: "",
          ))
          |> or_fail_with(
            "Expected the number of problems that were not compared",
          )
        },
      ),
      it("stops when the baseline is a file", fn() {
        // Arrange
        let root =
          create_package_with("bl-file", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
            #("standards_baseline", "notes\n"),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: root
            <> "/standards_baseline: the run cannot read or write the baseline here: Not a directory\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 1 problem, which it did not compare with the baseline. "
            <> root
            <> "/standards_baseline could not be read, so the run does not show these problems: correct the baseline, and run again.",
          errors: "",
        ))
        |> or_fail_with("Expected the folder error")
      }),
      it("stops when it cannot write the baseline", fn() {
        // Arrange
        let root =
          create_package_with("bl-locked", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, club: Bool) -> Int {\n  case open {\n    True ->\n      case club {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        set_read_only(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: root
            <> "/standards_baseline/src/shop.gleam.jsonl: the run cannot read or write the baseline here: Permission denied\n\nOff: Lint.NoPanic\nBaseline: 1 problem in 1 file\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
          errors: "",
        ))
        |> or_fail_with("Expected the write error")
      }),
    ]),
    group("gone places and rename", [
      it(
        "names a function that is gone, with the arguments that carry its lines",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-gone", [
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
            exit_code: 1,
            output: "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\n1 problem. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
              <> root
              <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
            errors: "",
          ))
          |> or_fail_with("Expected the rename arguments")
        },
      ),
      it(
        "names a file that is gone, with the arguments that carry its lines",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-gone-file", [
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
              <> "/src/cart.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nsrc/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam\" \"<new path>\"\n1 problem. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
              <> root
              <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
            errors: "",
          ))
          |> or_fail_with("Expected the rename arguments of the file")
        },
      ),
      it("carries the lines of a function to its new name", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: get_command_arguments("baseline_rename"),
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: read_output("baseline_rename"),
          errors: "",
        ))
        |> or_fail_with(
          "Expected the text of test/snippets/output/baseline_rename.txt",
        )
      }),
      it("passes the run after the lines are carried", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry-pass", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        let _ =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/shop.gleam:fn get_cost",
            ],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nBaseline: 1 problem in 1 file\nNo problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected no problems")
      }),
      it("carries the lines of a file to its new path", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry-file", [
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
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let _ =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam",
              "src/cart.gleam",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(root <> "/standards_baseline/src/cart.gleam.jsonl")
        |> should
        |> be_equal(
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
        )
        |> or_fail_with("Expected the line in the file of the new path")
      }),
      it("carries the lines of a rule to its new name", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry-rule", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        save_nested(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.OldNesting\",\"code\":\"case member {\"}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "Lint.OldNesting",
              "Lint.NoNestedCase",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Carried 1 line of the baseline from Lint.OldNesting to Lint.NoNestedCase.",
          errors: "",
        ))
        |> or_fail_with("Expected one carried line")
      }),
      it("refuses to carry the lines of a function that is still there", fn() {
        // Arrange
        let root =
          create_package_with("bl-still", [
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

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/shop.gleam:fn get_cost",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "src/shop.gleam:fn get_price is still there, so its lines stay. Carry the lines of a name only when it is gone",
          errors: "",
        ))
        |> or_fail_with("Expected the refusal")
      }),
      it("carries the lines of a definition whose file is gone", fn() {
        // Arrange
        let root =
          create_package_with("bl-item-file-gone", [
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
        let _ = delete(root <> "/src/shop.gleam")
        save_nested(
          root <> "/src/cart.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/cart.gleam:fn get_price",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Carried 1 line of the baseline from src/shop.gleam:fn get_price to src/cart.gleam:fn get_price.",
          errors: "",
        ))
        |> or_fail_with("Expected the lines carried to cart.gleam")
      }),
      it(
        "names the cause when it cannot read the old file of a definition",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-item-file-folder", [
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
          let _ = delete(root <> "/src/shop.gleam")
          save_nested(root <> "/src/shop.gleam/note.txt", "A note.\n")
          save_nested(
            root <> "/src/cart.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(
              arguments: [
                "baseline",
                "rename",
                "src/shop.gleam:fn get_price",
                "src/cart.gleam:fn get_price",
              ],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 2,
            output: "could not read "
              <> root
              <> "/src/shop.gleam: Is a directory",
            errors: "",
          ))
          |> or_fail_with("Expected the cause, not a definition that is gone")
        },
      ),
      it("refuses a new name that is not there", fn() {
        // Arrange
        let root =
          create_package_with("bl-not-there", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/shop.gleam:fn get_costs",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "src/shop.gleam:fn get_costs is not there, so nothing moved. Name a file, a definition or a rule that is there",
          errors: "",
        ))
        |> or_fail_with("Expected the refusal")
      }),
      it("refuses a name with no line", fn() {
        // Arrange
        let root =
          create_package_with("bl-no-line", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/shop.gleam:fn get_cost",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "the baseline has no line for src/shop.gleam:fn get_price, so nothing moved",
          errors: "",
        ))
        |> or_fail_with("Expected the refusal")
      }),
      it("refuses a rule name with no line, and names the rule", fn() {
        // Arrange
        let root =
          create_package_with("bl-no-rule-line", [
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

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "Lint.OldNesting",
              "Lint.NoNestedCase",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "the baseline has no line for Lint.OldNesting, so nothing moved",
          errors: "",
        ))
        |> or_fail_with("Expected the refusal")
      }),
      it("refuses to carry the lines when the baseline cannot be written", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry-locked", [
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
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        set_read_only(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/shop.gleam:fn get_cost",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: root
            <> "/standards_baseline/src/shop.gleam.jsonl: the run cannot read or write the baseline here: Permission denied",
          errors: "",
        ))
        |> or_fail_with("Expected the write error")
      }),
      it("refuses rename for standards with no baseline", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry-none", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["baseline", "rename", "src/a.gleam", "src/b.gleam"],
            standards: LinedStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "the standards have no baseline, so this command has nothing to change: add set_baseline(\"standards_baseline\") to the standards",
          errors: "",
        ))
        |> or_fail_with("Expected the missing baseline")
      }),
      it("keeps the lines of the other rules when it records a rule", fn() {
        // Arrange
        let root =
          create_package_with("bl-rec-keep", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n\n```\nprice\n```\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )

        // Act
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Docs.FenceLanguage"],
            standards: BaselineStandards(root:),
          )
        let written =
          read_text(root <> "/standards_baseline/src/shop.gleam.jsonl")

        // Assert
        written
        |> should
        |> be_equal(
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n",
        )
        |> or_fail_with("Expected the line of the nested case to stay")
      }),
      it(
        "says how many problems a text file has, and how many the baseline has",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-file-worse", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n\n```\nprice\n```\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Docs.FenceLanguage"],
              standards: BaselineStandards(root:),
            )
          save_nested(
            root <> "/README.md",
            "# Shop\n\n```\nprice\n```\n\n```\ntotal\n```\n",
          )

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: BaselineStandards(root:))

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Docs.FenceLanguage, 2 errors\n"
              <> root
              <> "/README.md:3:1: [Docs.FenceLanguage] this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing (this file has 2 problems of this rule, and the baseline has 1)\n"
              <> root
              <> "/README.md:7:1: [Docs.FenceLanguage] this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing (this file has 2 problems of this rule, and the baseline has 1)\n\nLint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\n3 problems. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
              <> root
              <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
            errors: "",
          ))
          |> or_fail_with("Expected the counts of the file")
        },
      ),
      it("says how many problems the module has outside its definitions", fn() {
        // Arrange
        let root =
          create_package_with("bl-module-worse", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\nimport gleam/int\n\n// nolint:Lint.NoNestedCase\npub type Price {\n  Price(cents: Int)\n}\n\npub type Cents =\n  Int\n\npub const free = 0\n\npub fn get_free() -> Int {\n  int.absolute_value(free)\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Exceptions.NoReason"],
            standards: BaselineStandards(root:),
          )
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Exceptions.Unused"],
            standards: BaselineStandards(root:),
          )
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\nimport gleam/int\n\n// nolint:Lint.NoNestedCase\npub type Price {\n  Price(cents: Int)\n}\n\npub type Cents =\n  Int\n\n// nolint:Lint.NoNestedCase\npub const free = 0\n\npub fn get_free() -> Int {\n  int.absolute_value(free)\n}\n",
        )

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: BaselineStandards(root:))

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Exceptions.NoReason, 2 errors\n  A reviewer can only check an exception that says why the rule does not hold here.\n"
            <> root
            <> "/src/shop.gleam:5:1: [Exceptions.NoReason] this exception for Lint.NoNestedCase has no reason: write why after --, such as // nolint:Lint.NoNestedCase -- the reason (this module has 2 problems of this rule, and the baseline has 1)\n"
            <> root
            <> "/src/shop.gleam:13:1: [Exceptions.NoReason] this exception for Lint.NoNestedCase has no reason: write why after --, such as // nolint:Lint.NoNestedCase -- the reason (this module has 2 problems of this rule, and the baseline has 1)\n\nOff: Lint.NoPanic\n2 problems. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
            <> root
            <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
          errors: "",
        ))
        |> or_fail_with("Expected the counts of the module")
      }),
      it("names each place that is gone, in the order of their paths", fn() {
        // Arrange
        let root =
          create_package_with("bl-gone-both", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
            #(
              "src/cart.gleam",
              "//// The prices of the shop.\n\npub fn get_total(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = delete(root <> "/src/cart.gleam")
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        save_nested(
          root <> "/src/till.gleam",
          "//// The prices of the shop.\n\npub fn get_total(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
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
            <> "/src/till.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\nOff: Lint.NoPanic\nsrc/cart.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/cart.gleam\" \"<new path>\"\nfn get_price in src/shop.gleam is gone, and the baseline has 1 line for it. If it has a new name, carry its lines with the arguments: baseline rename \"src/shop.gleam:fn get_price\" \"src/shop.gleam:fn <new name>\"\n2 problems. standards_baseline was not written, because the run found a problem that it does not have. The run needs the Git repository of "
            <> root
            <> ", and Git ended with the exit code 128: fatal: not a git repository (or any of the parent directories): .git. So each problem with no line fails, as on the base branch.",
          errors: "",
        ))
        |> or_fail_with("Expected the file and the function")
      }),
      it("carries the exception lines of a function too", fn() {
        // Arrange
        let root =
          create_package_with("bl-carry-exception", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      // nolint:Lint.NoNestedCase -- the two prices come from the list of the shop\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        save_nested(
          root <> "/standards_baseline/src/shop.gleam.jsonl",
          "{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"exception\":\"the two prices come from the list of the shop\"}\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: [
              "baseline",
              "rename",
              "src/shop.gleam:fn get_price",
              "src/shop.gleam:fn get_cost",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Carried 1 line of the baseline from src/shop.gleam:fn get_price to src/shop.gleam:fn get_cost.",
          errors: "",
        ))
        |> or_fail_with("Expected one carried line")
      }),
      it(
        "carries each line of a rule, and leaves the lines of other rules",
        fn() {
          // Arrange
          let root =
            create_package_with("bl-carry-rule-more", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          save_nested(
            root <> "/standards_baseline/src/shop.gleam.jsonl",
            "{\"in\":\"fn get_price\",\"rule\":\"Lint.OldNesting\",\"code\":\"case member {\"}\n{\"in\":\"fn get_price\",\"rule\":\"Lint.OldNesting\",\"exception\":\"the two prices come from the list of the shop\"}\n{\"in\":\"module\",\"rule\":\"Docs.ModuleDoc\",\"code\":\"x\"}\n",
          )

          // Act
          let outcome =
            run_in_vm(
              arguments: [
                "baseline",
                "rename",
                "Lint.OldNesting",
                "Lint.NoNestedCase",
              ],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome
          |> should
          |> be_equal(Printed(
            exit_code: 0,
            output: "Carried 2 lines of the baseline from Lint.OldNesting to Lint.NoNestedCase.",
            errors: "",
          ))
          |> or_fail_with("Expected two carried lines")
        },
      ),
    ]),
    it(
      "describes the places that are gone with the functions of the result",
      fn() {
        // Arrange
        let run = create_recorded_run([])

        // Act
        let described = describe_gone(run)

        // Assert
        described
        |> should
        |> be_equal([
          "src/shop/old_cart.gleam: 3 lines",
          "src/shop/cart.gleam:fn load_cart: 1 lines",
        ])
        |> or_fail_with("Expected the text of the snippet baseline_states")
      },
    ),
    it("keeps the folder and the base branch of the standards", fn() {
      // Arrange
      let expected = #(Some("standards_baseline"), "develop")

      // Act
      let settings = get_baseline_settings()

      // Assert
      settings
      |> should
      |> be_equal(expected)
      |> or_fail_with("Expected the settings of the snippet")
    }),
  ])
}
