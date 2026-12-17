//// The engine edge: the error mapping, file linting, and running rules.

import dream_errors.{Failed, Unavailable}
import dream_quality.{type SourceFile, SourceFile, run_rules_on_sources}
import dream_quality/rules/code.{no_nested_case}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden
import fixtures/rule_sets.{get_core_rules}
import fixtures/rules.{always_offending_rule}
import glance
import gleam/list
import matchers/problem_rules.{problem_rules}
import simplifile

pub fn tests() -> TestSuite {
  describe("engine", [
    it("maps an unreadable file to an Unavailable error", fn() {
      // Arrange
      let error =
        dream_quality.FileUnreadable(
          path: "gone.gleam",
          cause: simplifile.Enoent,
        )

      // Act
      let mapped = dream_quality.quality_error_to_dream_error(error)

      // Assert
      mapped
      |> should
      |> be_equal(Unavailable("could not read gone.gleam", error))
      |> or_fail_with("Expected Unavailable with the tool error as the cause")
    }),
    it("maps unparseable source to a Failed error", fn() {
      // Arrange
      let error =
        dream_quality.SourceUnparseable(
          path: "bad.gleam",
          line: 2,
          column: 1,
          cause: glance.UnexpectedEndOfInput,
        )

      // Act
      let mapped = dream_quality.quality_error_to_dream_error(error)

      // Assert
      mapped
      |> should
      |> be_equal(Failed("could not parse bad.gleam", error))
      |> or_fail_with("Expected Failed with the tool error as the cause")
    }),
    it("lints a file with a nested case and reports the problem", fn() {
      // Arrange: fixtures/good.gleam holds the plan's example.
      let path = "fixtures/good.gleam"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.good_report)
      |> or_fail_with("Expected exactly one problem from the fixture")
    }),
    it("treats a file under test as a test module", fn() {
      // Arrange: test/fixtures/valid.gleam holds the same nested case.
      let path = "test/fixtures/valid.gleam"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.valid_test_report)
      |> or_fail_with("Expected the test fixture to offend once")
    }),
    it("treats a test segment mid-path as a test module", fn() {
      // Arrange
      // fixtures/kind/test/inner.gleam has a test segment that is
      // not the path's first one, as an absolute or prefixed path brings.
      // The module's inner_probe repeats the module segment inner, so the
      // rule would report it if the file were a source module.
      let path = "fixtures/kind/test/inner.gleam"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.mid_path_test_report)
      |> or_fail_with("Expected the mid-path test file to be a test module")
    }),
    it("lints a file without the gleam extension", fn() {
      // Arrange
      let path = "fixtures/noext"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.noext_report)
      |> or_fail_with("Expected the extensionless fixture to offend once")
    }),
    it("reports a missing file as Unavailable", fn() {
      // Arrange
      let path = "no_such_file.gleam"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.missing_file_error)
      |> or_fail_with("Expected Unavailable naming the path")
    }),
    it("reports unparseable source as Failed and keeps the path", fn() {
      // Arrange
      let path = "fixtures/bad.gleam"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.unparseable_file_error)
      |> or_fail_with("Expected Failed naming the path")
    }),
    it("reports an extensionless unparseable file as Failed", fn() {
      // Arrange: the module name keeps the path when there is no extension.
      let path = "fixtures/bad"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.unparseable_noext_error)
      |> or_fail_with("Expected Failed naming the extensionless path")
    }),
    it("runs no rules to no problems", fn() {
      // Arrange
      let files = [create_one_source("pub fn f() { 1 }")]

      // Act
      let problems = get_source_problems(files, [])

      // Assert
      problems
      |> should
      |> problem_rules()
      |> be_equal([])
      |> or_fail_with("Expected no problems from no rules")
    }),
    it("runs several rules over one snapshot", fn() {
      // Arrange
      // the second rule is a trivial inline rule with one finding.
      let files = [create_one_source("pub fn f() { 1 }")]

      // Act
      let problems =
        get_source_problems(files, [
          no_nested_case(max_depth: 1),
          always_offending_rule(),
        ])

      // Assert
      problems
      |> should
      |> problem_rules()
      |> be_equal(["Test.Always"])
      |> or_fail_with("Expected only the inline rule to offend")
    }),
  ])
}

fn create_one_source(source: String) -> SourceFile {
  SourceFile(path: "test.gleam", source:, skipped_rules: [])
}

/// The problems of each file that was read and parsed.
fn get_source_problems(
  files: List(SourceFile),
  rules: List(dream_quality.Rule),
) -> List(dream_quality.Problem) {
  run_rules_on_sources(files, rules)
  |> list.flat_map(get_outcome_problems)
}

fn get_outcome_problems(
  outcome: dream_quality.FileOutcome,
) -> List(dream_quality.Problem) {
  let assert Ok(report) = outcome.report
  report.problems
}
