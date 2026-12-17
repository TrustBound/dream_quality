//// `--explain` tells a person what a rule checks, how serious it is in the
//// run, the files it covers, the values of its settings, and where its
//// standard is written.

import dream_quality.{set_exclude, set_include, set_severity}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/severity.{Off}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden
import fixtures/packages.{create_package_with}
import matchers/exit_code.{exit_code}
import matchers/output.{output}
import matchers/run_cli.{run_cli}
import matchers/run_cli_with.{run_cli_with}
import snippets/all_files_rule.{tested_module}

pub fn tests() -> TestSuite {
  describe("explaining a rule", [
    it(
      "shows the rule's severity, scope and setting, and no link it does not have",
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
          <> "Factor a nested case into a helper.\n"
          <> "max_depth = 1: The most levels of case inside one another.",
        )
        |> or_fail_with("Expected the explanation of the rule")
      },
    ),
    it("shows the value that the run's rule was given", fn() {
      // Arrange
      let rules = [no_nested_case(max_depth: 3)]

      // Act
      let result =
        ["explain", "Lint.NoNestedCase"]
        |> should
        |> run_cli_with(rules)

      // Assert
      result
      |> output()
      |> be_equal(
        "Lint.NoNestedCase: error, each file\n"
        <> "Factor a nested case into a helper.\n"
        <> "max_depth = 3: The most levels of case inside one another.",
      )
      |> or_fail_with("Expected the explanation to show max_depth 3")
    }),
    it("shows a rule that is off, with the files it covers and skips", fn() {
      // Arrange
      let rules = [
        no_module_prefix()
        |> set_severity(Off)
        |> set_include(["src/**"])
        |> set_exclude(["src/legacy/**", "src/gen/**"]),
      ]

      // Act
      let result =
        ["explain", "Naming.NoModulePrefix"]
        |> should
        |> run_cli_with(rules)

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
      let rules = [tested_module()]

      // Act
      let result =
        ["explain", "Team.TestedModule"]
        |> should
        |> run_cli_with(rules)

      // Assert
      result
      |> output()
      |> be_equal(
        "Team.TestedModule: warn, all files\n"
        <> "Every module under src has a test module under test.",
      )
      |> or_fail_with("Expected the warning and the scope of all files")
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
        "unknown rule: Functions.FewParameters\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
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
        "unknown rule: Lint.Nope\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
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
        "explain needs a rule name, such as explain Lint.NoNestedCase\n\nThe run stopped with 1 diagnostic, so it is not complete. No problems.",
      )
      |> or_fail_with("Expected the missing rule name as a diagnostic")
    }),
    it("gives a nolint offense no link in the JSON form", fn() {
      // Arrange
      let root =
        create_package_with("json-links", [
          #(
            "src/stale.gleam",
            "pub fn one() -> Int {\n"
              <> "  // nolint:Lint.NoNestedCase -- nothing nested here\n"
              <> "  1\n"
              <> "}\n",
          ),
        ])

      // Act
      let result =
        ["--json", root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "{\"schema_version\":1,\"rules\":"
        <> golden.core_rules_json
        <> ",\"diagnostics\":[],\"offenses\":[{\"path\":\""
        <> root
        <> "/src/stale.gleam\",\"line\":2,\"column\":3,\"rule\":\"nolint\","
        <> "\"severity\":\"error\",\"message\":\"stale nolint suppression, no "
        <> "Lint.NoNestedCase offense starts on line 3\",\"link\":null}],\"not_run\":[]}",
      )
      |> or_fail_with("Expected a null link for the nolint offense")
    }),
  ])
}
