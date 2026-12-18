//// The result of a run: what its readers give, and the exit code that it
//// decides from its problems and diagnostics.

import dream_quality.{Exception}
import dream_quality/command.{run_standards}
import dream_quality/result.{
  EachModule, FileCount, RuleNumbers, UnknownFiles, create_rule_facts,
  create_run_result, get_exit_code, get_off_rules, get_percent, get_rule_numbers,
  get_rules_not_run, is_checked, is_exceptions_listed, is_quiet, is_timed,
  set_exceptions, set_exceptions_listed, set_off_rules, set_old_problems,
  set_quiet, set_recorded_problems, set_rules_not_run, set_timed, set_warn_fails,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Error, Warn}
import dream_quality/standards.{set_root}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{create_package_with}
import fixtures/rule_sets.{create_standards_with}
import fixtures/run_results.{
  create_diagnostic, create_problem, create_problem_at, create_rule_result,
}
import fixtures/text_rules.{missing_doc_rule, missing_file_rule}
import gleam/list.{filter}
import gleam/option.{None, Some}
import snippets/doc/rule_package.{create_package_facts, get_package}
import snippets/doc/shown_run.{create_full_run, describe_shown}

pub fn tests() -> TestSuite {
  describe("result", [
    group("the problems that a report shows", [
      it("shows all problems after set_shown_problems with AllProblems", fn() {
        // Arrange
        let run = create_full_run()

        // Act
        let shown = describe_shown(run)

        // Assert
        shown
        |> should
        |> be_equal("all problems")
        |> or_fail_with("Expected all problems")
      }),
      it("shows the new problems of a run that kept the default", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let shown = describe_shown(run)

        // Assert
        shown
        |> should
        |> be_equal("new problems")
        |> or_fail_with("Expected new problems")
      }),
    ]),
    group("the package of a rule", [
      it("gives the package that set_fact_package set", fn() {
        // Arrange
        let facts = create_package_facts()

        // Act
        let package = get_package(facts)

        // Assert
        package
        |> should
        |> be_equal(Some("shop_standards"))
        |> or_fail_with("Expected the package shop_standards")
      }),
      it("gives no package for the facts of a rule of the team", fn() {
        // Arrange
        let facts =
          create_rule_facts(
            name: "Team.NoTodo",
            description: "No TODO is left.",
            input: EachModule,
          )

        // Act
        let package = get_package(facts)

        // Assert
        package
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected no package")
      }),
    ]),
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
    group("the numbers of each rule", [
      it("counts each problem of the rule, and each file with one once", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(4)],
            problems: [
              create_problem_at("src/a.gleam", rule: "Lint.NoNestedCase"),
              create_problem_at("src/a.gleam", rule: "Lint.NoNestedCase"),
              create_problem_at("src/b.gleam", rule: "Lint.NoNestedCase"),
            ],
            diagnostics: [],
          )

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 3,
            files: FileCount(clean: 2, whole: 4),
          ),
        ])
        |> or_fail_with("Expected 3 problems in 2 of 4 files")
      }),
      it("counts the problems that the baseline has", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(4)],
            problems: [],
            diagnostics: [],
          )
          |> set_recorded_problems([
            create_problem_at("src/a.gleam", rule: "Lint.NoNestedCase"),
          ])

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 3, whole: 4),
          ),
        ])
        |> or_fail_with("Expected the recorded problem to count")
      }),
      it("counts the old problems of a check", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(4)],
            problems: [],
            diagnostics: [],
          )
          |> set_old_problems([
            create_problem_at("src/a.gleam", rule: "Lint.NoNestedCase"),
          ])

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 3, whole: 4),
          ),
        ])
        |> or_fail_with("Expected the old problem to count")
      }),
      it("counts a file with an exception as a file with a problem", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(4)],
            problems: [],
            diagnostics: [],
          )
          |> set_exceptions([
            Exception(
              problem: create_problem_at(
                "src/a.gleam",
                rule: "Lint.NoNestedCase",
              ),
              reason: "kept",
            ),
          ])

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 0,
            files: FileCount(clean: 3, whole: 4),
          ),
        ])
        |> or_fail_with("Expected the file with an exception not to be clean")
      }),
      it("does not count the problems of another rule", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(4)],
            problems: [create_problem_at("src/a.gleam", rule: "Lint.NoPanic")],
            diagnostics: [],
          )

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 0,
            files: FileCount(clean: 4, whole: 4),
          ),
        ])
        |> or_fail_with("Expected no problem of Lint.NoNestedCase")
      }),
      it("gives the numbers of a rule with no file", fn() {
        // Arrange
        let run =
          create_run_result(
            rules: [create_rule_result(0)],
            problems: [],
            diagnostics: [],
          )

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 0,
            files: FileCount(clean: 0, whole: 0),
          ),
        ])
        |> or_fail_with("Expected 0 of 0 files")
      }),
      it("gives no numbers for a run with no rule", fn() {
        // Arrange
        let run = create_run_result(rules: [], problems: [], diagnostics: [])

        // Act
        let numbers = get_rule_numbers(run)

        // Assert
        numbers
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no numbers")
      }),
      it(
        "gives no percentage when the run does not know the files of the rule",
        fn() {
          // Arrange
          let rule_numbers =
            RuleNumbers(
              rule: "Package.NecessaryFiles",
              problems: 1,
              files: UnknownFiles,
            )

          // Act
          let numbers = get_percent(rule_numbers)

          // Assert
          numbers
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected no percentage")
        },
      ),
      it("does not know the files of a rule that reads only the paths", fn() {
        // Arrange
        let root =
          create_package_with("numbers-paths", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let numbers =
          create_standards_with([missing_file_rule(["LICENSE", "README.md"])])
          |> set_root(root)
          |> run_standards
          |> get_rule_numbers
          |> filter(fn(numbers) { numbers.rule == "Test.Missing" })

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(rule: "Test.Missing", problems: 2, files: UnknownFiles),
        ])
        |> or_fail_with("Expected no count of files")
      }),
      it("counts a file that a rule of texts names and that is not there", fn() {
        // Arrange
        let root =
          create_package_with("numbers-missing", [#("docs/a.md", "# A\n")])

        // Act
        let numbers =
          create_standards_with([missing_doc_rule(["docs/a.md", "docs/b.md"])])
          |> set_root(root)
          |> run_standards
          |> get_rule_numbers
          |> filter(fn(numbers) { numbers.rule == "Test.MissingDoc" })

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Test.MissingDoc",
            problems: 1,
            files: FileCount(clean: 1, whole: 2),
          ),
        ])
        |> or_fail_with("Expected 1 of 2 files with no problem")
      }),
      it("counts the modules that a rule looked at", fn() {
        // Arrange
        let root =
          create_package_with("numbers-modules", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "src/b.gleam",
              "pub fn b(x) {\n  case x {\n    1 -> case x {\n      _ -> 2\n    }\n    _ -> 3\n  }\n}\n",
            ),
          ])

        // Act
        let numbers =
          create_standards_with([no_nested_case(max_depth: 1)])
          |> set_root(root)
          |> run_standards
          |> get_rule_numbers
          |> filter(fn(numbers) { numbers.rule == "Lint.NoNestedCase" })

        // Assert
        numbers
        |> should
        |> be_equal([
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 1, whole: 2),
          ),
        ])
        |> or_fail_with("Expected 1 of 2 modules with no problem")
      }),
      it("rounds the percentage down, so 661 of 662 files is not 100", fn() {
        // Arrange
        let rule_numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 661, whole: 662),
          )

        // Act
        let numbers = get_percent(rule_numbers)

        // Assert
        numbers
        |> should
        |> be_equal(Some("99.8"))
        |> or_fail_with("Expected 99.8")
      }),
      it("gives 100 when each file has no problem", fn() {
        // Arrange
        let rule_numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 662, whole: 662),
          )

        // Act
        let numbers = get_percent(rule_numbers)

        // Assert
        numbers
        |> should
        |> be_equal(Some("100"))
        |> or_fail_with("Expected 100")
      }),
      it("keeps the decimal of a round percentage below 100", fn() {
        // Arrange
        let rule_numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 1, whole: 2),
          )

        // Act
        let numbers = get_percent(rule_numbers)

        // Assert
        numbers
        |> should
        |> be_equal(Some("50.0"))
        |> or_fail_with("Expected 50.0")
      }),
      it("gives 0.0 when each file has a problem", fn() {
        // Arrange
        let rule_numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 0, whole: 3),
          )

        // Act
        let numbers = get_percent(rule_numbers)

        // Assert
        numbers
        |> should
        |> be_equal(Some("0.0"))
        |> or_fail_with("Expected 0.0")
      }),
      it("gives no percentage when the rule looked at no file", fn() {
        // Arrange
        let rule_numbers =
          RuleNumbers(
            rule: "Lint.NoNestedCase",
            problems: 1,
            files: FileCount(clean: 0, whole: 0),
          )

        // Act
        let numbers = get_percent(rule_numbers)

        // Assert
        numbers
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected no percentage")
      }),
    ]),
  ])
}
