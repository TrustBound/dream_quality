//// The code blocks of the README and the guides are copies of the files
//// in test/snippets. These tests run those files, so a block that stops
//// working fails here.

import dream_quality.{
  type LintReport, type Offense, type Rule, byte_to_position, run_rules_on_file,
  run_rules_on_file_at, validate_rules,
}
import dream_quality/internal/cli.{CliOutcome}
import dream_quality/rules/code.{few_parameters}
import dream_quality/severity.{Warn}
import dream_test/matchers.{be_equal, be_error, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{create_package_with}
import fixtures/rule_sets.{get_core_rules}
import gleam/list
import gleam/result
import snippets/custom_rule.{long_function_name}
import snippets/lint_one_file.{get_rule_names_in_file}
import snippets/no_float_total.{no_float_total}
import snippets/rule_copies.{get_standards_with_copies}
import snippets/team_command.{get_team_standards}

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

const suppressed_source =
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
      it("suppresses both offenses of the nolint example", fn() {
        // Arrange
        let example = "suppressed"

        // Act
        let result = get_rules_and_lines(example)

        // Assert
        result
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no offense and no stale suppression")
      }),
    ]),
    group("linting one file", [
      it("names the rule of each offense in the file", fn() {
        // Arrange
        let root =
          create_package_with("snippet-lint", [
            #("src/grade.gleam", nested_source),
          ])

        // Act
        let result = get_rule_names_in_file(root <> "/src/grade.gleam")

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal(["Lint.NoNestedCase"])
        |> or_fail_with("Expected the nested case")
      }),
      it("leaves out an offense that a nolint line suppresses", fn() {
        // Arrange
        let root =
          create_package_with("snippet-lint-nolint", [
            #("src/grade.gleam", suppressed_source),
          ])

        // Act
        let result = get_rule_names_in_file(root <> "/src/grade.gleam")

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([])
        |> or_fail_with("Expected no offense")
      }),
      it("returns an error for a file that does not exist", fn() {
        // Arrange
        let path = "build/no-such-snippet-file.gleam"

        // Act
        let result = get_rule_names_in_file(path)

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
          run_rules_on_file(root <> "/src/cart.gleam", [no_float_total()])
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
          run_rules_on_file(root <> "/src/cart.gleam", [no_float_total()])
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
          run_rules_on_file(root <> "/src/cart.gleam", [no_float_total()])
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
        |> be_equal(Ok(Nil))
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
          run_rules_on_file(root <> "/src/tools.gleam", [
            long_function_name(max_length: 10),
          ])

        // Assert
        let assert Ok(report) = result
        report.offenses
        |> list.map(fn(offense) { #(offense.rule, offense.severity) })
        |> should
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
          run_rules_on_file(root <> "/src/tools.gleam", [
            long_function_name(max_length: 14),
          ])

        // Assert
        let assert Ok(report) = result
        report.offenses
        |> should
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
          run_rules_on_file(root <> "/src/tools.gleam", [
            long_function_name(max_length: 3),
          ])

        // Assert
        let assert Ok(report) = result
        report.offenses
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no offense")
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
        let result = cli.run_with([root], get_standards_with_copies())

        // Assert
        result
        |> should
        |> be_equal(CliOutcome(
          exit_code: 1,
          output: "Functions.FewParameters, 1 error\n"
            <> root
            <> "/src/math.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n\n1 problem.",
        ))
        |> or_fail_with("Expected only the source file to offend")
      }),
    ]),
    group("a package's own standards", [
      it(
        "runs the general rules and the team's own rule with their settings",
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
          let result = cli.run_with([root], get_team_standards())

          // Assert
          result
          |> should
          |> be_equal(CliOutcome(
            exit_code: 1,
            output: "Functions.FewParameters, 1 error\n"
              <> root
              <> "/src/app.gleam:1:1: [Functions.FewParameters] app_name has 3 parameters without a label, the most is 2: label them, or take a record\n\n"
              <> "Lint.NoNestedCase, 1 error\n"
              <> root
              <> "/src/grade.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\n"
              <> "Naming.NoModulePrefix, 1 warning\n"
              <> root
              <> "/src/app.gleam:1:1: [Naming.NoModulePrefix] the function name starts with the module name app: remove it, or name the module after its subject\n\n"
              <> "3 problems.",
          ))
          |> or_fail_with(
            "Expected the rules, the warning, and the fixture left out",
          )
        },
      ),
    ]),
  ])
}

fn get_rules_and_lines(name: String) -> List(#(String, Int)) {
  get_rules_and_lines_with(name, get_core_rules())
}

fn get_rules_and_lines_with(
  name: String,
  rules: List(Rule),
) -> List(#(String, Int)) {
  // Read as source, as a file of src would be: some rules skip tests.
  let assert Ok(report) =
    run_rules_on_file_at(
      "test/snippets/rules/" <> name <> ".gleam",
      "src/" <> name <> ".gleam",
      rules,
    )
  list.map(report.offenses, get_rule_and_line(_, report.source))
}

fn get_rule_and_line(offense: Offense, source: String) -> #(String, Int) {
  let #(line, _column) = byte_to_position(source, offense.span.start)
  #(offense.rule, line)
}

fn get_messages(report: LintReport) -> List(String) {
  list.map(report.offenses, get_message)
}

fn get_message(offense: Offense) -> String {
  offense.message
}
