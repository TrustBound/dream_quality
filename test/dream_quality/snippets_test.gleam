//// The code blocks of the README and the guides are copies of the files
//// in test/snippets. These tests run those files, so a block that stops
//// working fails here.

import dream_quality.{
  type LintReport, type Problem, type ValidRules, run_rules_on_file,
  validate_rules,
}
import dream_quality/rules/code.{few_parameters}
import dream_quality/severity.{type Severity, Warn}
import dream_quality/standards.{set_root}
import dream_test/matchers.{be_equal, be_error, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{Printed}
import fixtures/projects.{create_package_with}
import fixtures/snippet_lines.{
  get_messages, get_rules_and_lines, get_rules_and_lines_with,
}
import fixtures/standards_runs.{run_with_terminal}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{map}
import gleam/result
import snippets/lint_one_file.{get_rule_names_in_file, get_rules}
import snippets/no_float_total.{no_float_total}
import snippets/rule_copies.{get_standards_with_copies}
import snippets/team_command.{get_team_standards}
import team/long_function_name.{long_function_name}

const nested_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

const covered_source =
  "pub fn grade(score: Int) -> String {
  case score {
    // nolint:Lint.NoNestedCase -- a fixture for the snippet tests
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

pub fn tests() -> TestSuite {
  describe("the tested snippets", [
    group("the rule examples", [
      it("flags only the function with three unlabelled parameters", fn() {
        // Arrange
        let rules = [few_parameters(max_unlabelled: 2)]

        // Act
        let result = get_rules_and_lines_with("few_parameters", rules)

        // Assert
        result
        |> should
        |> be_equal([#("Functions.FewParameters", 3)])
        |> or_fail_with("Expected run_jobs on line 3")
      }),
      it("flags only the nested case of the first function", fn() {
        // Arrange
        let example = "nested_case"

        // Act
        let result = get_rules_and_lines(example)

        // Assert
        result
        |> should
        |> be_equal([#("Lint.NoNestedCase", 5)])
        |> or_fail_with("Expected the nested case on line 5")
      }),
      it(
        "flags only the case on a call, not a named Result or Error(Nil)",
        fn() {
          // Arrange
          let example = "error_reason_discard"

          // Act
          let result = get_rules_and_lines(example)

          // Assert
          result
          |> should
          |> be_equal([#("Lint.NoErrorDiscard", 12)])
          |> or_fail_with("Expected the dropped reason on line 12")
        },
      ),
      it("flags only the function that starts with the module name", fn() {
        // Arrange
        let example = "pool"

        // Act
        let result = get_rules_and_lines(example)

        // Assert
        result
        |> should
        |> be_equal([#("Naming.NoModulePrefix", 7)])
        |> or_fail_with("Expected pool_size on line 7")
      }),
      it("covers both problems of the nolint example", fn() {
        // Arrange
        let example = "exceptions"

        // Act
        let result = get_rules_and_lines(example)

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem and no unused exception")
      }),
    ]),
    group("linting one file", [
      it("names the rule of each problem in the file", fn() {
        // Arrange
        let root =
          create_package_with("snippet-lint", [
            #("src/grade.gleam", nested_source),
          ])

        // Act
        let result =
          get_rule_names_in_file(
            root <> "/src/grade.gleam",
            get_snippet_rules(),
          )

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal(["Lint.NoNestedCase"])
        |> or_fail_with("Expected the nested case")
      }),
      it("leaves out a problem that a nolint line covers", fn() {
        // Arrange
        let root =
          create_package_with("snippet-lint-nolint", [
            #("src/grade.gleam", covered_source),
          ])

        // Act
        let result =
          get_rule_names_in_file(
            root <> "/src/grade.gleam",
            get_snippet_rules(),
          )

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it("returns an error for a file that does not exist", fn() {
        // Arrange
        let path = "build/no-such-snippet-file.gleam"

        // Act
        let result = get_rule_names_in_file(path, get_snippet_rules())

        // Assert
        result
        |> should
        |> be_error()
        |> or_fail_with("Expected an error for the missing file")
      }),
    ]),
    group("the rule of a team", [
      it("reports a total that is a Float", fn() {
        // Arrange
        let root =
          create_package_with("snippet-float-total", [
            #(
              "src/cart.gleam",
              "pub type Cart {\n  Cart(id: Int, total: Float)\n}\n",
            ),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/cart.gleam",
            create_valid_rules([no_float_total()]),
          )
          |> result.map(get_messages)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal(["Cart has a total that is a Float"])
        |> or_fail_with("Expected the Float total")
      }),
      it("does not report a total that is a Float of another module", fn() {
        // Arrange
        let root =
          create_package_with("snippet-float-other", [
            #(
              "src/cart.gleam",
              "pub type Cart {\n  Cart(total: money.Float)\n}\n",
            ),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/cart.gleam",
            create_valid_rules([no_float_total()]),
          )
          |> result.map(get_messages)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([])
        |> or_fail_with("Expected the qualified type to be another type")
      }),
      it("does not report a Float field with another name", fn() {
        // Arrange
        let root =
          create_package_with("snippet-float-name", [
            #(
              "src/cart.gleam",
              "pub type Cart {\n  Cart(weight: Float, total: Int)\n}\n",
            ),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/cart.gleam",
            create_valid_rules([no_float_total()]),
          )
          |> result.map(get_messages)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([])
        |> or_fail_with("Expected only a field named total to count")
      }),
      it("passes the check of its own example", fn() {
        // Arrange
        let rules = [no_float_total()]

        // Act
        let result = validate_rules(rules)

        // Assert
        result
        |> should
        |> be_ok
        |> or_fail_with("Expected the example to agree with the check")
      }),
    ]),
    group("a custom rule", [
      it("flags a public function name longer than the most as a warning", fn() {
        // Arrange
        let root =
          create_package_with("snippet-rule", [
            #("src/tools.gleam", "pub fn get_everything() -> Int {\n  1\n}\n"),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/tools.gleam",
            create_valid_rules([
              long_function_name(max_length: 10),
            ]),
          )

        // Assert
        result
        |> result.map(get_rule_severities)
        |> should
        |> be_ok
        |> be_equal([#("Team.LongFunctionName", Warn)])
        |> or_fail_with("Expected one warning for the long public name")
      }),
      it("passes the same name when the most is its length", fn() {
        // Arrange
        let root =
          create_package_with("snippet-rule-most", [
            #("src/tools.gleam", "pub fn get_everything() -> Int {\n  1\n}\n"),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/tools.gleam",
            create_valid_rules([
              long_function_name(max_length: 14),
            ]),
          )

        // Assert
        result
        |> result.map(get_report_problems)
        |> should
        |> be_ok
        |> be_equal([])
        |> or_fail_with("Expected a name of 14 characters to pass a most of 14")
      }),
      it("leaves a private function with a long name alone", fn() {
        // Arrange
        let root =
          create_package_with("snippet-rule-private", [
            #(
              "src/tools.gleam",
              "fn get_everything() -> Int {\n  1\n}\n\npub fn run() -> Int {\n  get_everything()\n}\n",
            ),
          ])

        // Act
        let result =
          run_rules_on_file(
            root <> "/src/tools.gleam",
            create_valid_rules([
              long_function_name(max_length: 3),
            ]),
          )

        // Assert
        result
        |> result.map(get_report_problems)
        |> should
        |> be_ok
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
    ]),
    group("copies of one rule", [
      it("holds the test files to the looser copy only", fn() {
        // Arrange
        let three =
          "pub fn add(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n"
        let root =
          create_package_with("snippet-copies", [
            #("src/math.gleam", three),
            #("test/math_test.gleam", three),
          ])

        // Act
        let result =
          run_with_terminal(get_standards_with_copies() |> set_root(root))

        // Assert
        result
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Functions.FewParameters, 1 error\n"
            <> root
            <> "/src/math.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n\n1 problem.",
          errors: "",
        ))
        |> or_fail_with("Expected only the source file to offend")
      }),
    ]),
    group("a package's own standards", [
      it(
        "runs the optional rules and the team's own rule with their settings",
        fn() {
          // Arrange
          let root =
            create_package_with("snippet-package-rule", [
              #(
                "src/app.gleam",
                "pub fn app_name(a: Int, b: Int, c: Int) -> Int {\n  a + b + c\n}\n",
              ),
              #("src/grade.gleam", nested_source),
              #("src/report.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
              #("test/report_test.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
              #("test/grade_test.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
              #("test/fixtures/broken.gleam", "pub fn broken( {\n"),
            ])

          // Act
          let result = run_with_terminal(get_team_standards() |> set_root(root))

          // Assert
          result
          |> should
          |> be_equal(Printed(
            exit_code: 1,
            output: "Functions.FewParameters, 1 error\n"
              <> root
              <> "/src/app.gleam:1:1: [Functions.FewParameters] app_name has 3 parameters without a label, the most is 2: label them, or take a record\n\n"
              <> "Naming.NoModulePrefix, 1 warning\n"
              <> root
              <> "/src/app.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name app: remove it, or name the module after its subject\n\n"
              <> "2 problems.",
            errors: "",
          ))
          |> or_fail_with(
            "Expected the rules, the warning, and the fixture left out",
          )
        },
      ),
    ]),
  ])
}

/// The rule and the severity of each problem of the report.
fn get_rule_severities(report: LintReport) -> List(#(String, Severity)) {
  map(report.problems, get_rule_severity)
}

fn get_rule_severity(problem: Problem) -> #(String, Severity) {
  #(problem.rule, problem.severity)
}

/// The problems of the report.
fn get_report_problems(report: LintReport) -> List(Problem) {
  report.problems
}

/// The rules of the snippet that lints one file. The test stops when they
/// have a problem.
fn get_snippet_rules() -> ValidRules {
  let assert Ok(rules) = get_rules()
  rules
}
