//// The engine edge: the error mapping, file linting, the report formatter,
//// and the main entrypoint.

import dream_errors.{Failed, Invalid, Unavailable}
import dream_standards
import dream_standards/discard_probe
import dream_standards/severity
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{type AssertionResult, AssertionFailed, AssertionOk}
import dream_test/unit.{describe, it}
import glance
import gleam/list

/// Runs every check and reports the first failure, so a test can hold more
/// than one assertion and still return the single Result `it` expects.
fn all(
  checks: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case checks {
    [] -> Ok(AssertionOk)
    [first, ..rest] -> continue_all(first, rest)
  }
}

fn continue_all(
  first: Result(AssertionResult, String),
  rest: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case first {
    Error(message) -> Error(message)
    // or_fail_with wraps a failed assertion in Ok, so the failure lives
    // inside the Ok: an AssertionFailed fails the test.
    Ok(AssertionFailed(failure)) -> Error(failure.message)
    Ok(_) -> all(rest)
  }
}

pub fn tests() -> TestSuite {
  describe("engine", [
    it("names the path each tool error carries", fn() {
      // Act
      let paths = #(
        dream_standards.error_path(dream_standards.ConfigInvalid(problem: "x")),
        dream_standards.error_path(dream_standards.FileUnreadable(
          path: "a.gleam",
          detail: "d",
        )),
        dream_standards.error_path(dream_standards.SourceUnparseable(
          path: "b.gleam",
          detail: "d",
        )),
      )

      // Assert
      paths
      |> should
      |> be_equal(#("", "a.gleam", "b.gleam"))
      |> or_fail_with(
        "Expected the empty path for the config error and the file paths for the rest",
      )
    }),
    it("maps an invalid config to the ecosystem error", fn() {
      // Arrange
      let error = dream_standards.ConfigInvalid(problem: "unknown key 'cache'")

      // Act
      let mapped = dream_standards.to_dream_error(error)

      // Assert
      mapped
      |> should
      |> be_equal(Invalid("invalid config: unknown key 'cache'", error))
      |> or_fail_with("Expected Invalid with the tool error as the cause")
    }),
    it("maps an unreadable file to the ecosystem error", fn() {
      // Arrange
      let error =
        dream_standards.FileUnreadable(
          path: "gone.gleam",
          detail: "no such file",
        )

      // Act
      let mapped = dream_standards.to_dream_error(error)

      // Assert
      mapped
      |> should
      |> be_equal(Unavailable("could not read gone.gleam: no such file", error))
      |> or_fail_with("Expected Unavailable with the tool error as the cause")
    }),
    it("maps unparseable source to the ecosystem error", fn() {
      // Arrange
      let error =
        dream_standards.SourceUnparseable(
          path: "bad.gleam",
          detail: "unexpected end of input",
        )

      // Act
      let mapped = dream_standards.to_dream_error(error)

      // Assert
      mapped
      |> should
      |> be_equal(Failed(
        "could not parse bad.gleam: unexpected end of input",
        error,
      ))
      |> or_fail_with("Expected Failed with the tool error as the cause")
    }),
    it("lints a file with a nested case and reports the offense", fn() {
      // Arrange: fixtures/good.gleam holds the plan's example.
      // Act
      let report = dream_standards.lint_file("fixtures/good.gleam")

      // Assert
      report
      |> should
      |> be_equal(
        Ok(
          dream_standards.LintReport(source: good_fixture_source(), offenses: [
            dream_standards.Offense(
              path: "fixtures/good.gleam",
              rule: "Lint.NoNestedCase",
              severity: severity.Error,
              span: good_fixture_span(),
              message: "case nested inside case, factor it into a helper",
            ),
          ]),
        ),
      )
      |> or_fail_with("Expected exactly one offense from the fixture")
    }),
    it("treats a file under test as a test module", fn() {
      // Arrange: test/fixtures/valid.gleam holds the same nested case.
      // Act
      let report = dream_standards.lint_file("test/fixtures/valid.gleam")

      // Assert
      case report {
        Ok(report) ->
          list.length(report.offenses)
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the test fixture to offend once")
        Error(error) -> panic as error.message
      }
    }),
    it("treats a test segment mid-path as a test module", fn() {
      // Arrange: fixtures/kind/test/inner.gleam has a test segment that is
      // not the path's first one, as an absolute or prefixed path brings.
      // The module's inner_probe repeats the module segment inner, so the
      // rule would report it if the file were a source module.
      // Act
      let report = dream_standards.lint_file("fixtures/kind/test/inner.gleam")

      // Assert
      case report {
        Ok(report) ->
          list.length(report.offenses)
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected the mid-path test file to be a test module")
        Error(error) -> panic as error.message
      }
    }),
    it("lints a file without the gleam extension", fn() {
      // Act
      let report = dream_standards.lint_file("fixtures/noext")

      // Assert
      case report {
        Ok(report) ->
          list.length(report.offenses)
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the extensionless fixture to offend once")
        Error(error) -> panic as error.message
      }
    }),
    it("reports a missing file as Unavailable", fn() {
      // Act
      let report = dream_standards.lint_file("no_such_file.gleam")

      // Assert
      case report {
        Ok(_) -> panic as "expected the missing file to fail"
        Error(error) ->
          error.message
          |> should
          |> be_equal(
            "could not read no_such_file.gleam: " <> good_fixture_error_detail(),
          )
          |> or_fail_with("Expected Unavailable naming the path")
      }
    }),
    it("reports unparseable source as Failed and keeps the path", fn() {
      // Act
      let report = dream_standards.lint_file("fixtures/bad.gleam")

      // Assert
      case report {
        Ok(_) -> panic as "expected the bad file to fail"
        Error(error) ->
          error.message
          |> should
          |> be_equal(
            "could not parse fixtures/bad.gleam: " <> bad_fixture_error_detail(),
          )
          |> or_fail_with("Expected Failed naming the path")
      }
    }),
    it("reports an extensionless unparseable file as Failed", fn() {
      // Act: the module name keeps the path when there is no extension.
      let report = dream_standards.lint_file("fixtures/bad")

      // Assert
      case report {
        Ok(_) -> panic as "expected the bad file to fail"
        Error(error) ->
          error.message
          |> should
          |> be_equal(
            "could not parse fixtures/bad: " <> bad_fixture_error_detail(),
          )
          |> or_fail_with("Expected Failed naming the extensionless path")
      }
    }),
    it("formats the report with one line per offense and a summary", fn() {
      // Arrange
      let source = good_fixture_source()
      let offenses = [
        dream_standards.Offense(
          path: "fixtures/good.gleam",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: good_fixture_span(),
          message: "case nested inside case, factor it into a helper",
        ),
      ]

      // Act
      let report = dream_standards.format_offense_report(source, offenses)

      // Assert
      report
      |> should
      |> be_equal(
        "fixtures/good.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n1 offense(s)",
      )
      |> or_fail_with("Expected the offense line and the summary")
    }),
    it("formats a clean report as no offenses", fn() {
      // Act
      let report = dream_standards.format_offense_report("pub fn f() { 1 }", [])

      // Assert
      report
      |> should
      |> be_equal("no offenses")
      |> or_fail_with("Expected the clean report")
    }),
    it("runs no rules to no offenses", fn() {
      // Arrange
      let snapshot =
        dream_standards.ModuleSnapshot(
          path: "test.gleam",
          name: "test",
          kind: dream_standards.Source,
          source: "pub fn f() { 1 }",
          ast: parsed_f_fixture(),
        )

      // Act
      let offenses = dream_standards.run_rules([], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected no offenses from no rules")
    }),
    it("runs several rules over one snapshot", fn() {
      // Arrange: the second rule is a trivial inline rule with one finding.
      let snapshot =
        dream_standards.ModuleSnapshot(
          path: "test.gleam",
          name: "test",
          kind: dream_standards.Source,
          source: "pub fn f() { 1 }",
          ast: parsed_f_fixture(),
        )
      let always_offends =
        dream_standards.Rule(
          name: "Test.Always",
          department: "Test",
          description: "Always offends.",
          standards_url: "https://example.com/standards",
          default_severity: severity.Error,
          check: fn(_) {
            [
              dream_standards.Finding(
                span: glance.Span(start: 0, end: 1),
                message: "always",
              ),
            ]
          },
        )

      // Act
      let offenses =
        dream_standards.run_rules(
          [dream_standards.no_nested_case(), always_offends],
          snapshot,
        )

      // Assert
      list.map(offenses, fn(offense) { offense.rule })
      |> should
      |> be_equal(["Test.Always"])
      |> or_fail_with("Expected only the inline rule to offend")
    }),
    it("the discard probe collapses a failure to the fallback", fn() {
      // Act: the probe is the repo's raw discard, kept silent by the
      // config's off severity; the test exercises it directly.
      let kept = discard_probe.default_on_failure(Ok(1), 0)
      let collapsed = discard_probe.default_on_failure(Error("gone"), 0)

      // Assert
      all([
        kept
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the success value to pass through"),
        collapsed
          |> should
          |> be_equal(0)
          |> or_fail_with("Expected the failure to collapse to the fallback"),
      ])
    }),
  ])
}

fn good_fixture_source() -> String {
  "pub fn grade(score: Int) -> String {\n  case score {\n    1 -> case score {\n      _ -> \"low\"\n    }\n    _ -> \"high\"\n  }\n}"
}

fn good_fixture_span() -> glance.Span {
  // The inner `case score` starts at byte 61, at line 3 column 5, and
  // ends after the closing brace of the inner case on line 4.
  glance.Span(start: 61, end: 96)
}

fn bad_fixture_error_detail() -> String {
  "UnexpectedToken(Let, Position(0))"
}

fn good_fixture_error_detail() -> String {
  detail_from_simplifile_error()
}

fn detail_from_simplifile_error() -> String {
  // Pinned from a run: the simplifile error for a missing file.
  "Enoent"
}

fn parsed_f_fixture() -> glance.Module {
  let assert Ok(ast) = glance.module("pub fn f() { 1 }")
  ast
}
