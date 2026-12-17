//// The result of a run: what its readers give, and the exit code that it
//// decides from its problems and diagnostics.

import dream_quality/result.{
  create_run_result, get_exit_code, get_off_rules, get_rules_not_run, is_checked,
  is_exceptions_listed, is_quiet, is_timed, set_exceptions_listed, set_off_rules,
  set_quiet, set_rules_not_run, set_timed, set_warn_fails,
}
import dream_quality/severity.{Error, Warn}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/run_results.{
  create_diagnostic, create_problem, create_rule_result,
}

pub fn tests() -> TestSuite {
  describe("result", [
    group("the exit code", [
      it("is 0 when the run has no problem and no diagnostic", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let exit_code = get_exit_code(run)

        // Assert
        exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("is 1 when a problem is an error", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [],
            problems: [create_problem(Error)],
            diagnostics: [],
          )

        // Act
        let exit_code = get_exit_code(run)

        // Assert
        exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1 for an error")
      }),
      it("is 0 when the only problem is a warning", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [],
            problems: [create_problem(Warn)],
            diagnostics: [],
          )

        // Act
        let exit_code = get_exit_code(run)

        // Assert
        exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected a warning not to fail the run")
      }),
      it("is 1 for a warning when warnings fail the run", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [],
            problems: [create_problem(Warn)],
            diagnostics: [],
          )
          |> set_warn_fails(True)

        // Act
        let exit_code = get_exit_code(run)

        // Assert
        exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected --warn-fails to fail on a warning")
      }),
      it("is 2 when the run has a diagnostic and no problem", fn() {
        // Arrange
        let run =
          create_run_result(rules: [], problems: [], diagnostics: [
            create_diagnostic(),
          ])

        // Act
        let exit_code = get_exit_code(run)

        // Assert
        exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2 for a diagnostic")
      }),
      it("is 2 when the run has a diagnostic and an error", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [],
            problems: [create_problem(Error)],
            diagnostics: [create_diagnostic()],
          )

        // Act
        let exit_code = get_exit_code(run)

        // Assert
        exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected the diagnostic to win over the error")
      }),
    ]),
    group("whether the run checked a file", [
      it("is no when no rule ran", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let checked = is_checked(run)

        // Assert
        checked
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no check with no rule")
      }),
      it("is no when the rules ran on no file", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(0)],
            problems: [],
            diagnostics: [],
          )

        // Act
        let checked = is_checked(run)

        // Assert
        checked
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no check with no file")
      }),
      it("is yes when a rule ran on one file", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(0), create_rule_result(1)],
            problems: [],
            diagnostics: [],
          )

        // Act
        let checked = is_checked(run)

        // Assert
        checked
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected a check with one file")
      }),
    ]),
    group("the flags of the run", [
      it("is not quiet until set_quiet changes it", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let quiet = is_quiet(run)

        // Assert
        quiet
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected a run not to be quiet")
      }),
      it("is quiet after set_quiet", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let quiet = run |> set_quiet(True) |> is_quiet

        // Assert
        quiet
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected set_quiet to make the run quiet")
      }),
      it("is timed after set_timed", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let timed = run |> set_timed(True) |> is_timed

        // Assert
        timed
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected set_timed to make the run timed")
      }),
      it("lists the exceptions after set_exceptions_listed", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let listed = run |> set_exceptions_listed(True) |> is_exceptions_listed

        // Assert
        listed
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the exceptions to be listed")
      }),
      it("gives the rules that are off in their order", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let names =
          run
          |> set_off_rules(["Lint.NoErrorDiscard", "Functions.FewParameters"])
          |> get_off_rules

        // Assert
        names
        |> should
        |> be_equal(["Lint.NoErrorDiscard", "Functions.FewParameters"])
        |> or_fail_with("Expected the rules that are off")
      }),
      it("gives the rules that did not run in their order", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let names =
          run
          |> set_rules_not_run(["Lint.NoNestedCase"])
          |> get_rules_not_run

        // Assert
        names
        |> should
        |> be_equal(["Lint.NoNestedCase"])
        |> or_fail_with("Expected the rules that did not run")
      }),
    ]),
  ])
}
