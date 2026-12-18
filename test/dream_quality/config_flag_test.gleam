//// `--config`: the final settings of each rule that ran, through the real
//// command and through `report`.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  ChangedPackageStandards, ConfiguredPackageStandards, run_in_vm,
}
import fixtures/golden_files.{parse_sarif}
import fixtures/package_cases.{create_shop_package}
import gleam/list.{length}
import gleam/string.{contains, split, starts_with}
import simplifile.{read, write}

pub fn tests() -> TestSuite {
  describe("the final settings of the run", [
    group("the terminal", [
      it("shows the final settings of each rule that ran", fn() {
        // Arrange
        let root = create_shop_package("config-terminal")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome = run_in_vm(arguments: ["--config"], standards:)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "\nChanged: Functions.FewParameters (max_unlabelled: 2 -> 3)\n"
              <> load_configured_block()
              <> "2 problems.",
          ),
        )
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the settings block before the count")
      }),
      it("names the rules that are off one time", fn() {
        // Arrange
        let root = create_shop_package("config-off-once")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome = run_in_vm(arguments: ["--config"], standards:)

        // Assert
        length(split(outcome.output, "Lint.NoErrorDiscard"))
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected the rule that is off in one line only")
      }),
      it("shows no settings without --config", fn() {
        // Arrange
        let root = create_shop_package("config-none")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome = run_in_vm(arguments: [], standards:)

        // Assert
        #(
          contains(outcome.output, "Settings:"),
          contains(outcome.output, "\nOff: Lint.NoErrorDiscard\n"),
        )
        |> should
        |> be_equal(#(False, True))
        |> or_fail_with("Expected the line of rules that are off, no settings")
      }),
      it(
        "names the changes with no value, and the severity of the package",
        fn() {
          // Arrange
          let root = create_shop_package("config-why")
          let standards = ChangedPackageStandards(root:)

          // Act
          let outcome = run_in_vm(arguments: ["--config"], standards:)

          // Assert
          contains(
            outcome.output,
            "\n  Lint.NoNestedCase from shop_standards: severity warn (the package has error), max_depth 1, why changed, link changed\n",
          )
          |> should
          |> be_equal(True)
          |> or_fail_with("Expected the severity of the package and the why")
        },
      ),
      it("shows only the rules that ran with --only", fn() {
        // Arrange
        let root = create_shop_package("config-only")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["--config", "--only=Lint.NoPanic"], standards:)

        // Assert
        #(
          contains(outcome.output, "\n  Lint.NoPanic: severity error"),
          contains(outcome.output, "Functions.FewParameters from"),
        )
        |> should
        |> be_equal(#(True, False))
        |> or_fail_with(
          "Expected the rule of --only, and no rule that did not run",
        )
      }),
      it("keeps the settings with --quiet", fn() {
        // Arrange
        let root = create_shop_package("config-quiet")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome = run_in_vm(arguments: ["--quiet", "--config"], standards:)

        // Assert
        #(
          contains(outcome.output, load_configured_block()),
          contains(outcome.output, "nobody can release one alone"),
        )
        |> should
        |> be_equal(#(True, False))
        |> or_fail_with("Expected the settings, and no why")
      }),
    ]),
    group("the other reporters", [
      it("shows the settings to an agent", fn() {
        // Arrange
        let root = create_shop_package("config-agent")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["--config", "--reporter=agent"], standards:)

        // Assert
        contains(
          outcome.output,
          "\n" <> load_configured_block() <> "Result: 2 problems, exit code 1.",
        )
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the settings block before the result line")
      }),
      it("keeps the SARIF log the same", fn() {
        // Arrange
        let root = create_shop_package("config-sarif")
        let standards = ConfiguredPackageStandards(root:)
        let plain = run_in_vm(arguments: ["--reporter=sarif"], standards:)

        // Act
        let outcome =
          run_in_vm(arguments: ["--reporter=sarif", "--config"], standards:)

        // Assert
        parse_sarif(outcome.output)
        |> should
        |> be_equal(parse_sarif(plain.output))
        |> or_fail_with("Expected the log that holds every setting already")
      }),
    ]),
    group("a saved result", [
      it("shows the settings of a saved result with report --config", fn() {
        // Arrange
        let root = create_shop_package("config-report")
        let standards = ConfiguredPackageStandards(root:)
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let assert True = starts_with(saved.output, "{")
        let file = root <> "-run.sarif"
        let assert Ok(Nil) = write(file, saved.output)
        let live = run_in_vm(arguments: ["--config"], standards:)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", "--config", file], standards:)

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(1, live.output))
        |> or_fail_with("Expected the output of the run with --config")
      }),
      it("shows no settings of a run saved with --config", fn() {
        // Arrange
        let root = create_shop_package("config-saved-flag")
        let standards = ConfiguredPackageStandards(root:)
        let saved =
          run_in_vm(arguments: ["--reporter=sarif", "--config"], standards:)
        let file = root <> "-run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        contains(outcome.output, "Settings:")
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected the flag of the view, not of the log")
      }),
      it("takes --config after --reporter and the file", fn() {
        // Arrange
        let root = create_shop_package("config-report-order")
        let standards = ConfiguredPackageStandards(root:)
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "-run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", "--reporter=agent", file, "--config"],
            standards:,
          )

        // Assert
        contains(outcome.output, "\n" <> load_configured_block() <> "Result: ")
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the settings in the agent output")
      }),
      it("refuses --config two times", fn() {
        // Arrange
        let root = create_shop_package("config-report-twice")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", "--config", "x.sarif", "--config"],
            standards:,
          )

        // Assert
        #(
          outcome.exit_code,
          contains(outcome.output, "can take --reporter=<name> and --config"),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the use of report")
      }),
      it("refuses --config with no file", fn() {
        // Arrange
        let root = create_shop_package("config-report-no-file")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome = run_in_vm(arguments: ["report", "--config"], standards:)

        // Assert
        #(outcome.exit_code, contains(outcome.output, "report takes the file"))
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the use of report")
      }),
      it("refuses a flag that report does not know", fn() {
        // Arrange
        let root = create_shop_package("config-report-unknown")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", "x.sarif", "--times"], standards:)

        // Assert
        #(outcome.exit_code, contains(outcome.output, "report takes the file"))
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the use of report")
      }),
      it("refuses two files and a reporter with no name", fn() {
        // Arrange
        let root = create_shop_package("config-report-two")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let two =
          run_in_vm(arguments: ["report", "a.sarif", "b.sarif"], standards:)
        let empty =
          run_in_vm(arguments: ["report", "a.sarif", "--reporter="], standards:)

        // Assert
        #(
          two.exit_code,
          empty.exit_code,
          contains(empty.output, "report takes the file"),
        )
        |> should
        |> be_equal(#(2, 2, True))
        |> or_fail_with("Expected the use of report for both")
      }),
    ]),
    group("the other words", [
      it("refuses --config with explain", fn() {
        // Arrange
        let root = create_shop_package("config-explain")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["explain", "Lint.NoPanic", "--config"],
            standards:,
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "explain takes one rule name, and no flag or path",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected explain to refuse the flag")
      }),
      it("names --config in the help", fn() {
        // Arrange
        let root = create_shop_package("config-help")
        let standards = ConfiguredPackageStandards(root:)

        // Act
        let outcome = run_in_vm(arguments: ["--help"], standards:)

        // Assert
        contains(
          outcome.output,
          "  --config           Show the final settings of each rule that ran",
        )
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the flag in the help")
      }),
    ]),
  ])
}

/// The settings block of `ConfiguredPackageStandards`, as the docs show it
/// in `test/snippets/output/config.txt`.
fn load_configured_block() -> String {
  let assert Ok(text) = read("test/snippets/output/config.txt")
  text
}
