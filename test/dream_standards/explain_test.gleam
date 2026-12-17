//// `--explain` tells a person what a rule checks, how serious it is in the
//// run, the files it covers, the values of its settings, and where its
//// standard is written.

import dream_standards.{
  no_module_prefix, no_nested_case, set_exclude, set_include, set_severity,
}
import dream_standards/severity.{Off}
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
    it("shows the rule's severity, scope, setting and link", fn() {
      // Arrange
      let arguments = ["--explain", "Lint.NoNestedCase"]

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
        <> "max_depth = 1: The most levels of case inside one another.\n"
        <> "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases",
      )
      |> or_fail_with("Expected the explanation of the rule")
    }),
    it("shows the value that the run's rule was given", fn() {
      // Arrange
      let rules = [no_nested_case(max_depth: 3)]

      // Act
      let result =
        ["--explain", "Lint.NoNestedCase"]
        |> should
        |> run_cli_with(rules)

      // Assert
      result
      |> output()
      |> be_equal(
        "Lint.NoNestedCase: error, each file\n"
        <> "Factor a nested case into a helper.\n"
        <> "max_depth = 3: The most levels of case inside one another.\n"
        <> "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases",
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
        ["--explain", "Naming.NoModulePrefix"]
        |> should
        |> run_cli_with(rules)

      // Assert
      result
      |> output()
      |> be_equal(
        "Naming.NoModulePrefix: off, each file\n"
        <> "The module is the namespace: a public function does not start with the module name, except a conversion {module}_to_{other} from the module's own type.\n"
        <> "include: src/**\n"
        <> "exclude: src/legacy/**, src/gen/**\n"
        <> "https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md#module-namespace",
      )
      |> or_fail_with("Expected the rule as the run has it")
    }),
    it("shows a rule that sees all files as a warning", fn() {
      // Arrange
      let rules = [tested_module()]

      // Act
      let result =
        ["--explain", "Team.TestedModule"]
        |> should
        |> run_cli_with(rules)

      // Assert
      result
      |> output()
      |> be_equal(
        "Team.TestedModule: warn, all files\n"
        <> "Every module under src has a test module under test.\n"
        <> "https://example.com/standards#tested-module",
      )
      |> or_fail_with("Expected the warning and the scope of all files")
    }),
    it("does not know a rule that is not in the run", fn() {
      // Arrange: the parameter rule is not one of the default rules.
      let arguments = ["--explain", "Functions.FewParameters"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "unknown rule: Functions.FewParameters\n0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the rule outside the run to be unknown")
    }),
    it("refuses a rule that does not exist", fn() {
      // Arrange
      let root = create_package_with("explain-unknown", [])

      // Act
      let result =
        ["--explain", "Lint.Nope", root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal("unknown rule: Lint.Nope\n0 offense(s)\n1 diagnostic(s)")
      |> or_fail_with("Expected the unknown rule as a diagnostic")
    }),
    it("exits 2 for a rule that does not exist", fn() {
      // Arrange
      let root = create_package_with("explain-unknown-exit", [])

      // Act
      let result =
        ["--explain", "Lint.Nope", root]
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected an unknown rule to exit 2")
    }),
    it("asks for a rule name when none follows the option", fn() {
      // Arrange
      let arguments = ["--explain"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal("--explain needs a rule name\n0 offense(s)\n1 diagnostic(s)")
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
        "{\"schema_version\":3,\"rules\":"
        <> golden.default_rules_json
        <> ",\"diagnostics\":[],\"offenses\":[{\"path\":\""
        <> root
        <> "/src/stale.gleam\",\"line\":2,\"column\":3,\"rule\":\"nolint\","
        <> "\"severity\":\"error\",\"message\":\"stale nolint suppression, no "
        <> "Lint.NoNestedCase offense starts on line 3\",\"standards_url\":null}]}",
      )
      |> or_fail_with("Expected a null link for the nolint offense")
    }),
  ])
}
