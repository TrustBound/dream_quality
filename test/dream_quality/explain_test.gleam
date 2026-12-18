//// `--explain` tells a person what a rule checks, how serious it is in the
//// run, the files it covers, the values of its settings, and where its
//// standard is written.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  MissingFilesRule, NoModulePrefixOff, NoNestedCase, RulesStandards, SharedError,
  TestedModule,
}
import fixtures/golden_files.{read_golden_sarif}
import fixtures/packages.{create_package_with}
import matchers/exit_code.{exit_code}
import matchers/output.{output}
import matchers/run_cli.{run_cli}
import matchers/run_cli_in.{run_cli_in}
import matchers/sarif_value.{sarif_value}

pub fn tests() -> TestSuite {
  describe("explaining a rule", [
    it(
      "shows the rule's severity, input and setting, and no link it does not have",
      fn() {
        // Arrange
        let arguments = ["explain", "Lint.NoNestedCase"]

        // Act
        let result =
          arguments
          |> should
          |> run_cli()

        // Assert
        result
        |> output()
        |> be_equal(
          "Lint.NoNestedCase: error, each file\n"
          <> "Cases are nested at most `max_depth` levels deep.\n"
          <> "max_depth = 1: The most levels of case inside one another.",
        )
        |> or_fail_with("Expected the explanation of the rule")
      },
    ),
    it("explains a rule of the exceptions, which each standards has", fn() {
      // Arrange
      let arguments = ["explain", "Exceptions.Unused"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "Exceptions.Unused: error, each file\n"
        <> "A nolint comment covers a problem of its rule.\n"
        <> "When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.",
      )
      |> or_fail_with("Expected the explanation of the rule of the exceptions")
    }),
    it("shows the value that the run's rule was given", fn() {
      // Arrange
      let rules = [NoNestedCase(max_depth: 3)]

      // Act
      let result =
        ["explain", "Lint.NoNestedCase"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "Lint.NoNestedCase: error, each file\n"
        <> "Cases are nested at most `max_depth` levels deep.\n"
        <> "max_depth = 3: The most levels of case inside one another.",
      )
      |> or_fail_with("Expected the explanation to show max_depth 3")
    }),
    it("says that a check of texts with no path reads only the paths", fn() {
      // Arrange
      let rules = [MissingFilesRule(wanted: ["LICENSE"])]

      // Act
      let result =
        ["explain", "Test.Missing"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "Test.Missing: error, reads only the paths of the files of the package\nReports the files that are not there.",
      )
      |> or_fail_with("Expected the input of a check with no path")
    }),
    it("shows a rule that is off, with the files it covers and skips", fn() {
      // Arrange
      let rules = [
        NoModulePrefixOff(include: ["src/**"], exclude: [
          "src/legacy/**", "src/gen/**",
        ]),
      ]

      // Act
      let result =
        ["explain", "Naming.NoModulePrefix"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "Naming.NoModulePrefix: off, each file\n"
        <> "A public function name does not start with the module name.\n"
        <> "include: src/**\n"
        <> "exclude: src/legacy/**, src/gen/**",
      )
      |> or_fail_with("Expected the rule as the run has it")
    }),
    it("shows a rule that sees all files as a warning", fn() {
      // Arrange
      let rules = [TestedModule]

      // Act
      let result =
        ["explain", "Team.TestedModule"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "Team.TestedModule: warn, all files\n"
        <> "Every module under src has a test module under test.",
      )
      |> or_fail_with("Expected the warning and the input of all files")
    }),
    it("says that a rule reads the types, and shows an empty list", fn() {
      // Arrange
      let rules = [SharedError]

      // Act
      let result =
        ["explain", "Api.SharedError"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "Api.SharedError: error, each file, with the types of the public API from the compiler\n"
        <> "Each error type of a package reaches the shared error type.\n"
        <> "shared_type = errors.Problem: The shared error type, as module.Name.\n"
        <> "packages = (an empty list): The packages that must share it. Empty means each package.",
      )
      |> or_fail_with("Expected the input of the types and the empty list")
    }),
    it("does not know a rule that is not in the run", fn() {
      // Arrange: the parameter rule is not one of the core rules of the run.
      let arguments = ["explain", "Functions.FewParameters"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "unknown rule: Functions.FewParameters. The rules of the standards are Exceptions.NoReason, Exceptions.UnknownRule, Exceptions.Repeated, Exceptions.Unused, Lint.NoNestedCase, Lint.NoErrorDiscard, Naming.NoModulePrefix",
      )
      |> or_fail_with("Expected the rule outside the run to be unknown")
    }),
    it("refuses a rule that does not exist", fn() {
      // Arrange
      // Act
      let result =
        ["explain", "Lint.Nope"]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "unknown rule: Lint.Nope. The rules of the standards are Exceptions.NoReason, Exceptions.UnknownRule, Exceptions.Repeated, Exceptions.Unused, Lint.NoNestedCase, Lint.NoErrorDiscard, Naming.NoModulePrefix",
      )
      |> or_fail_with("Expected the unknown rule as a diagnostic")
    }),
    it("exits 2 for a rule that does not exist", fn() {
      // Arrange
      // Act
      let result =
        ["explain", "Lint.Nope"]
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected an unknown rule to exit 2")
    }),
    it("asks for a rule name when none follows the word", fn() {
      // Arrange
      let arguments = ["explain"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "explain needs a rule name, such as explain Lint.NoNestedCase. Add --help to see the options",
      )
      |> or_fail_with("Expected the missing rule name as a diagnostic")
    }),
    it("gives an Exceptions.Unused result its rule in SARIF", fn() {
      // Arrange
      let root =
        create_package_with("json-links", [
          #(
            "src/unused.gleam",
            "pub fn one() -> Int {\n"
              <> "  // nolint:Lint.NoNestedCase -- nothing nested here\n"
              <> "  1\n"
              <> "}\n",
          ),
        ])

      // Act
      let result =
        ["--reporter=sarif", root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("unused_exception"))
      |> or_fail_with("Expected the log in test/golden/unused_exception.sarif")
    }),
  ])
}
