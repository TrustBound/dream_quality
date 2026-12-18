//// The flag `--all`: a full run, `check` and `changed` also list the
//// problems that the baseline records, one line each, below the count of
//// the baseline. Each test runs the real command on a package whose
//// baseline records a nested case.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  BaselineStandards, LineRule, Printed, RootedStandards, ShowAllStandards,
  run_in_vm, run_in_vm_at,
}
import fixtures/git_branches.{start_branch, start_repository}
import fixtures/init_folders.{get_command_arguments, read_output, save_nested}
import fixtures/packages.{create_package_with}
import gleam/list.{map}
import gleam/string.{contains}

const nested_source =
  "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n"

/// The line of the recorded problem, from the root of the package.
const recorded_line =
  "  src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper"

const refusal =
  "--all goes only with a full run, check or changed, with no word such as fix, explain, baseline or message"

pub fn tests() -> TestSuite {
  describe("the flag --all", [
    it("lists each recorded problem below the count, and passes", fn() {
      // Arrange
      let root = create_recorded_package("all-full")

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: get_command_arguments("all"),
          standards: BaselineStandards(root: "."),
        )

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: read_output("all_recorded"),
        errors: "",
      ))
      |> or_fail_with(
        "Expected the text of test/snippets/output/all_recorded.txt",
      )
    }),
    it("gives only the count of the baseline without --all", fn() {
      // Arrange
      let root = create_recorded_package("all-without")

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: [],
          standards: BaselineStandards(root: "."),
        )

      // Assert
      #(
        outcome.exit_code,
        contains(outcome.output, "Baseline: 1 problem in 1 file"),
        contains(outcome.output, recorded_line),
      )
      |> should
      |> be_equal(#(0, True, False))
      |> or_fail_with("Expected the count of the baseline, and no line of it")
    }),
    it(
      "lists the recorded problems with no flag when the standards show all problems",
      fn() {
        // Arrange
        let root = create_recorded_package("all-standards")

        // Act
        let outcome =
          run_in_vm_at(
            folder: root,
            arguments: [],
            standards: ShowAllStandards(root: "."),
          )

        // Assert
        #(outcome.exit_code, contains(outcome.output, recorded_line))
        |> should
        |> be_equal(#(0, True))
        |> or_fail_with(
          "Expected set_shown_problems(AllProblems) to list the recorded problem",
        )
      },
    ),
    it("lists the recorded problems in the agent output", fn() {
      // Arrange
      let root = create_recorded_package("all-agent")

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: ["--reporter=agent", "--all"],
          standards: BaselineStandards(root: "."),
        )

      // Assert
      #(outcome.exit_code, contains(outcome.output, recorded_line))
      |> should
      |> be_equal(#(0, True))
      |> or_fail_with("Expected the agent output to list the recorded problem")
    }),
    it("lists the recorded problems in check on a branch, and passes", fn() {
      // Arrange
      let root = create_recorded_package("all-check")
      start_repository(root)
      start_branch(root, "feature")
      save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: ["check", "--all"],
          standards: BaselineStandards(root: "."),
        )

      // Assert
      #(outcome.exit_code, contains(outcome.output, recorded_line))
      |> should
      |> be_equal(#(0, True))
      |> or_fail_with("Expected check to list the recorded problem and pass")
    }),
    it("lists the recorded problems of a changed file in changed", fn() {
      // Arrange
      let root = create_recorded_package("all-changed")
      start_repository(root)
      start_branch(root, "feature")
      save_nested(root <> "/src/shop.gleam", nested_source <> "\n// More.\n")

      // Act
      let outcome =
        run_in_vm(
          arguments: ["changed", "--all"],
          standards: BaselineStandards(root:),
        )

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "  " <> root <> "/src/shop.gleam:6:7: [Lint.NoNestedCase]",
        ),
      )
      |> should
      |> be_equal(#(0, True))
      |> or_fail_with("Expected changed to list the recorded problem and pass")
    }),
    it("changes nothing in a run with no baseline", fn() {
      // Arrange
      let root =
        create_package_with("all-no-baseline", [
          #("src/shop.gleam", nested_source),
        ])
      let standards = RootedStandards(rules: [LineRule(line: 1)], root:)

      // Act
      let without = run_in_vm(arguments: [], standards:)
      let with_all = run_in_vm(arguments: ["--all"], standards:)

      // Assert
      with_all
      |> should
      |> be_equal(without)
      |> or_fail_with("Expected --all to change nothing with no baseline")
    }),
    it("refuses fix, explain, baseline and message", fn() {
      // Arrange
      let root = create_recorded_package("all-refused")
      let commands = [
        ["fix", "--all"],
        ["baseline", "record", "Lint.NoNestedCase", "--all"],
        ["message", "COMMIT_MESSAGE", "--all"],
        ["explain", "Lint.NoNestedCase", "--all"],
      ]

      // Act
      let outcomes =
        map(commands, fn(arguments) {
          let outcome =
            run_in_vm(arguments:, standards: BaselineStandards(root:))
          #(outcome.exit_code, outcome.output)
        })

      // Assert
      outcomes
      |> should
      |> be_equal([
        #(2, refusal <> ". Add --help to see the options"),
        #(2, refusal <> ". Add --help to see the options"),
        #(2, refusal <> ". Add --help to see the options"),
        #(
          2,
          "explain takes one rule name, and no flag or path. Add --help to see the options",
        ),
      ])
      |> or_fail_with(
        "Expected each word that lists no problems to refuse --all",
      )
    }),
  ])
}

/// A package whose baseline records the nested case of src/shop.gleam.
fn create_recorded_package(name: String) -> String {
  let root =
    create_package_with(name, [
      #("src/shop.gleam", nested_source),
      #("README.md", "# Shop\n"),
    ])
  let _ =
    run_in_vm(
      arguments: ["baseline", "record", "Lint.NoNestedCase"],
      standards: BaselineStandards(root:),
    )
  let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
  root
}
