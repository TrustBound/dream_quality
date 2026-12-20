//// The standards of a run: the rules, the paths, the patterns and the root
//// that a team sets, and the check of the rules before the run.

import dream_quality.{
  DuplicateRule, ExceptionForUnknownRule, ExceptionNotAllowed,
  ExceptionWithoutReason, InvalidExceptionPath, NoRuleToSet, RepeatedException,
  get_name, set_exceptions_allowed, set_name, set_severity,
}
import dream_quality/command.{run_standards}
import dream_quality/result.{
  AllProblems, NewProblems, get_diagnostics, get_exceptions, get_problems,
}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/exceptions.{unused}
import dream_quality/rules/modules.{necessary_files}
import dream_quality/severity.{Off}
import dream_quality/standards.{
  add_exception, add_rule, create_standards, get_exclude, get_paths, get_root,
  get_rules, get_shown_problems, get_warn_fails, set_exclude, set_paths,
  set_root, set_rule, set_warn_fails, validate_standards,
}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/definition_sources.{get_nested_function}
import fixtures/excepted_packages.{
  create_excepted_package, create_excepted_standards, get_diagnostic_message,
  get_exception_reason, get_problem_code, get_problem_place,
  get_problem_rule_and_path, is_unused_problem,
}
import fixtures/projects.{create_package_with}
import fixtures/rules.{unimported_module_rule}
import fixtures/text_rules_words.{create_word_rule}
import gleam/list.{append, drop, filter, map}
import gleam/string.{join}
import snippets/doc/shown_problems.{show_all_problems}

const exception_rules = [
  "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
  "Exceptions.Unused",
]

pub fn tests() -> TestSuite {
  describe("standards", [
    group("the problems that a pull request shows", [
      it(
        "shows each problem for standards with set_shown_problems(AllProblems)",
        fn() {
          // Arrange
          let standards = show_all_problems()

          // Act
          let shown = get_shown_problems(standards)

          // Assert
          shown
          |> should
          |> be_equal(AllProblems)
          |> or_fail_with("Expected AllProblems")
        },
      ),
      it("shows only the new problems for new standards", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let shown = get_shown_problems(standards)

        // Assert
        shown
        |> should
        |> be_equal(NewProblems)
        |> or_fail_with("Expected NewProblems")
      }),
    ]),
    group("new standards", [
      it("have only the four rules of the exceptions", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let names = standards |> get_rules |> map(get_name)

        // Assert
        names
        |> should
        |> be_equal(exception_rules)
        |> or_fail_with("Expected the four rules of the exceptions")
      }),
      it("check the folder where the command runs", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let root = get_root(standards)

        // Assert
        root
        |> should
        |> be_equal(".")
        |> or_fail_with("Expected the root \".\"")
      }),
      it("check the whole root", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let paths = get_paths(standards)

        // Assert
        paths
        |> should
        |> be_equal(["."])
        |> or_fail_with("Expected the path \".\"")
      }),
      it("do not fail on a warning", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let warn_fails = get_warn_fails(standards)

        // Assert
        warn_fails
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected a warning not to fail")
      }),
    ]),
    group("the settings of a team", [
      it("keep the paths that set_paths gives", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let paths = standards |> set_paths(["src"]) |> get_paths

        // Assert
        paths
        |> should
        |> be_equal(["src"])
        |> or_fail_with("Expected only src")
      }),
      it("keep the patterns that set_exclude gives", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let patterns =
          standards |> set_exclude(["test/fixtures/**"]) |> get_exclude

        // Assert
        patterns
        |> should
        |> be_equal(["test/fixtures/**"])
        |> or_fail_with("Expected the pattern of the fixtures")
      }),
      it("keep the root that set_root gives", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let root = standards |> set_root("..") |> get_root

        // Assert
        root
        |> should
        |> be_equal("..")
        |> or_fail_with("Expected the root \"..\"")
      }),
      it("fail on a warning after set_warn_fails", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let warn_fails = standards |> set_warn_fails(True) |> get_warn_fails

        // Assert
        warn_fails
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected a warning to fail")
      }),
    ]),
    group("the rules", [
      it("keep the order in which add_rule adds them", fn() {
        // Arrange
        let standards = create_standards()

        // Act
        let names =
          standards
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(no_error_discard())
          |> get_rules
          |> map(get_name)

        // Assert
        names
        |> should
        |> be_equal(
          append(exception_rules, ["Lint.NoNestedCase", "Lint.NoErrorDiscard"]),
        )
        |> or_fail_with("Expected the rules in their order")
      }),
      it("put the rule of set_rule in the place of the old one", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(no_error_discard())

        // Act
        let rules =
          standards |> set_rule(no_nested_case(max_depth: 2)) |> get_rules

        // Assert
        rules
        |> drop(4)
        |> should
        |> be_equal([no_nested_case(max_depth: 2), no_error_discard()])
        |> or_fail_with("Expected the new rule in the old place")
      }),
      it("pass the check when each rule is there once", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(no_error_discard())

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected the rules to pass the check")
      }),
      it("fail the check for a set_rule that found no rule", fn() {
        // Arrange
        let standards =
          create_standards()
          |> set_rule(no_nested_case(max_depth: 2))

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(Error([NoRuleToSet("Lint.NoNestedCase")]))
        |> or_fail_with("Expected the rule that is not there to replace")
      }),
      it("fail the check for a rule that is there twice", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(no_nested_case(max_depth: 2))

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(Error([DuplicateRule("Lint.NoNestedCase")]))
        |> or_fail_with("Expected the rule that is there twice")
      }),
    ]),
    group("the exceptions of the standards", [
      it("pass the check with an exception for a rule of the standards", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected the exception to pass")
      }),
      it(
        "refuses an exception for a rule value that add_rule never added",
        fn() {
          // Arrange
          let standards =
            create_standards()
            |> add_rule(no_nested_case(max_depth: 1))
            |> add_exception(
              no_error_discard(),
              file: "src/shop/parser.gleam",
              reason: "a tool writes it",
            )

          // Act
          let checked = validate_standards(standards)

          // Assert
          checked
          |> should
          |> be_equal(
            Error([
              ExceptionForUnknownRule(
                rule: "Lint.NoErrorDiscard",
                path: "src/shop/parser.gleam",
              ),
            ]),
          )
          |> or_fail_with("Expected the rule that the standards do not have")
        },
      ),
      it("excepts the rule of the same name, also with other settings", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 3),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected the exception to name the rule by its name")
      }),
      it("pass the check with exceptions for one rule in two files", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/lexer.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected two files to pass")
      }),
      it("fail the check for an exception for a rule that is not there", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_error_discard(),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            ExceptionForUnknownRule(
              rule: "Lint.NoErrorDiscard",
              path: "src/shop/parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected the rule that is not in the standards")
      }),
      it("fail the check for an exception with an empty reason", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "  ",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            ExceptionWithoutReason(
              rule: "Lint.NoNestedCase",
              path: "src/shop/parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected a reason of spaces to be empty")
      }),
      it(
        "fail the check for an exception with a path from the root of the file system",
        fn() {
          // Arrange
          let standards =
            create_standards()
            |> add_rule(no_nested_case(max_depth: 1))
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "/src/shop/parser.gleam",
              reason: "a tool writes it",
            )

          // Act
          let checked = validate_standards(standards)

          // Assert
          checked
          |> should
          |> be_equal(
            Error([
              InvalidExceptionPath(
                rule: "Lint.NoNestedCase",
                path: "/src/shop/parser.gleam",
              ),
            ]),
          )
          |> or_fail_with("Expected the path to be refused")
        },
      ),
      it("fail the check for an exception with a path with a part ..", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/../parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            InvalidExceptionPath(
              rule: "Lint.NoNestedCase",
              path: "src/../parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("fail the check for an exception with a path that is empty", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            InvalidExceptionPath(rule: "Lint.NoNestedCase", path: ""),
          ]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("fail the check for an exception with a path with an empty part", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src//parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            InvalidExceptionPath(
              rule: "Lint.NoNestedCase",
              path: "src//parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("fail the check for an exception with a path with a part .", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "./src/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            InvalidExceptionPath(
              rule: "Lint.NoNestedCase",
              path: "./src/parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it(
        "fail the check for a second exception for the same rule and file",
        fn() {
          // Arrange
          let standards =
            create_standards()
            |> add_rule(no_nested_case(max_depth: 1))
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "src/shop/parser.gleam",
              reason: "a tool writes it",
            )
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "src/shop/parser.gleam",
              reason: "again",
            )

          // Act
          let checked = validate_standards(standards)

          // Assert
          checked
          |> should
          |> be_equal(
            Error([
              RepeatedException(
                rule: "Lint.NoNestedCase",
                path: "src/shop/parser.gleam",
              ),
            ]),
          )
          |> or_fail_with("Expected the second exception to be refused")
        },
      ),
      it("fail the check for an exception for a rule that allows none", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> set_rule(
            no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
          )
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            ExceptionNotAllowed(
              rule: "Lint.NoNestedCase",
              path: "src/shop/parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected the strict rule to refuse the exception")
      }),
      it("give every problem of an exception in one check", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_exception(
            no_error_discard(),
            file: "/parser.gleam",
            reason: " ",
          )

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            ExceptionForUnknownRule(
              rule: "Lint.NoErrorDiscard",
              path: "/parser.gleam",
            ),
            ExceptionWithoutReason(
              rule: "Lint.NoErrorDiscard",
              path: "/parser.gleam",
            ),
            InvalidExceptionPath(
              rule: "Lint.NoErrorDiscard",
              path: "/parser.gleam",
            ),
          ]),
        )
        |> or_fail_with("Expected the three problems of the exception")
      }),
      it(
        "put the problems of the exceptions after the rules that set_rule did not find",
        fn() {
          // Arrange
          let standards =
            create_standards()
            |> add_rule(no_nested_case(max_depth: 1))
            |> set_rule(few_parameters(max_unlabelled: 2))
            |> add_exception(
              no_error_discard(),
              file: "src/a.gleam",
              reason: "x",
            )

          // Act
          let checked = validate_standards(standards)

          // Assert
          checked
          |> should
          |> be_equal(
            Error([
              NoRuleToSet("Functions.FewParameters"),
              ExceptionForUnknownRule(
                rule: "Lint.NoErrorDiscard",
                path: "src/a.gleam",
              ),
            ]),
          )
          |> or_fail_with("Expected the order of the problems")
        },
      ),
      it("covers the problems of its rule in its file", fn() {
        // Arrange
        let root =
          create_excepted_package("covers-the-problems-of-its-rule-in-its-f")
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> map(get_problem_rule_and_path(_, root))
        |> should
        |> be_equal([
          #("Lint.NoNestedCase", "src/shop/grade.gleam"),
          #("Lint.NoErrorDiscard", "src/shop/parser.gleam"),
        ])
        |> or_fail_with(
          "Expected only the nested case of parser.gleam to be covered",
        )
      }),
      it("lists each covered problem with the reason of the standards", fn() {
        // Arrange
        let root =
          create_excepted_package("lists-each-covered-problem-with-the-reas")
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_exceptions
        |> map(get_exception_reason)
        |> should
        |> be_equal(["a tool writes it"])
        |> or_fail_with("Expected the covered problem with its reason")
      }),
      it("reports an exception whose rule finds nothing in its file", fn() {
        // Arrange
        let root =
          create_excepted_package("reports-an-exception-whose-rule-finds-no")
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_error_discard(),
            file: "src/shop/grade.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> map(get_problem_place(_, root))
        |> should
        |> be_equal([
          #(
            "src/shop/grade.gleam",
            1,
            "the exception of the standards for Lint.NoErrorDiscard covers no problem in this file: remove its add_exception",
          ),
        ])
        |> or_fail_with("Expected the unused exception on line 1 of its file")
      }),
      it("reports an exception for a file that the package does not have", fn() {
        // Arrange
        let root = create_excepted_package("gone-file")
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/gone.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> map(get_problem_place(_, root))
        |> should
        |> be_equal([
          #(
            "src/shop/gone.gleam",
            0,
            "the exception of the standards for Lint.NoNestedCase names a file that the package does not have: correct the path, or remove its add_exception",
          ),
        ])
        |> or_fail_with(
          "Expected the exception of a gone file under Exceptions.Unused",
        )
      }),
      it(
        "reports each exception of one file that the package does not have",
        fn() {
          // Arrange
          let root = create_excepted_package("gone-file-two")
          let standards =
            create_excepted_standards(root)
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "src/shop/gone.gleam",
              reason: "a tool writes it",
            )
            |> add_exception(
              no_error_discard(),
              file: "src/shop/gone.gleam",
              reason: "a tool writes it",
            )

          // Act
          let run = run_standards(standards)

          // Assert
          run
          |> get_problems
          |> filter(is_unused_problem)
          |> map(get_problem_place(_, root))
          |> should
          |> be_equal([
            #(
              "src/shop/gone.gleam",
              0,
              "the exception of the standards for Lint.NoErrorDiscard names a file that the package does not have: correct the path, or remove its add_exception",
            ),
            #(
              "src/shop/gone.gleam",
              0,
              "the exception of the standards for Lint.NoNestedCase names a file that the package does not have: correct the path, or remove its add_exception",
            ),
          ])
          |> or_fail_with(
            "Expected one problem for each exception of the gone file",
          )
        },
      ),
      it("reports an exception for a path with a wrong case", fn() {
        // Arrange
        let root = create_excepted_package("gone-file-case")
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/Grade.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> map(get_problem_place(_, root))
        |> should
        |> be_equal([
          #(
            "src/shop/Grade.gleam",
            0,
            "the exception of the standards for Lint.NoNestedCase names a file that the package does not have: correct the path, or remove its add_exception",
          ),
        ])
        |> or_fail_with("Expected a path that differs in case to name no file")
      }),
      it("reports nothing for a gone file outside the paths of the run", fn() {
        // Arrange
        let root = create_excepted_package("gone-file-paths")
        let standards =
          create_excepted_standards(root)
          |> set_paths(["src/shop/grade.gleam"])
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/gone.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> map(get_problem_place(_, root))
        |> should
        |> be_equal([])
        |> or_fail_with(
          "Expected no report for a file that the run does not cover",
        )
      }),
      it("reports nothing for a gone file of a rule that is off", fn() {
        // Arrange
        let root = create_excepted_package("gone-file-off")
        let standards =
          create_excepted_standards(root)
          |> set_rule(no_nested_case(max_depth: 1) |> set_severity(Off))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/gone.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> map(get_problem_place(_, root))
        |> should
        |> be_equal([])
        |> or_fail_with(
          "Expected no report for an exception whose rule does not run",
        )
      }),
      it("reports nothing for a gone file when Exceptions.Unused is off", fn() {
        // Arrange
        let root = create_excepted_package("gone-file-unused-off")
        let standards =
          create_excepted_standards(root)
          |> set_rule(unused() |> set_severity(Off))
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/gone.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> map(get_problem_place(_, root))
        |> should
        |> be_equal([])
        |> or_fail_with(
          "Expected no report when Exceptions.Unused does not run",
        )
      }),
      it(
        "reports nothing for an exception that covers the problem of a missing file",
        fn() {
          // Arrange
          let root = create_excepted_package("gone-file-necessary")
          let standards =
            create_excepted_standards(root)
            |> add_rule(necessary_files(["LICENSE"]))
            |> add_exception(
              necessary_files(["LICENSE"]),
              file: "LICENSE",
              reason: "a tool writes it",
            )

          // Act
          let run = run_standards(standards)

          // Assert
          run
          |> get_problems
          |> filter(is_unused_problem)
          |> map(get_problem_place(_, root))
          |> should
          |> be_equal([])
          |> or_fail_with(
            "Expected the exception to cover the missing file, and not to be unused",
          )
        },
      ),
      it("reports nothing for an exception whose rule skips the file", fn() {
        // Arrange
        let root =
          create_excepted_package("reports-nothing-for-an-exception-whose-r")
        let standards =
          create_excepted_standards(root)
          |> set_rule(
            no_error_discard()
            |> dream_quality.set_exclude(["src/shop/grade.gleam"]),
          )
          |> add_exception(
            no_error_discard(),
            file: "src/shop/grade.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> filter(is_unused_problem)
        |> should
        |> be_equal([])
        |> or_fail_with(
          "Expected no unused exception for a rule that does not run on the file",
        )
      }),
      it(
        "gives exit code 2 for an exception for a rule that is not there",
        fn() {
          // Arrange
          let root =
            create_excepted_package("gives-exit-code-2-for-an-exception-for-a")
          let standards =
            create_excepted_standards(root)
            |> add_exception(
              no_error_discard() |> set_name("Lint.NoSuchRule"),
              file: "src/shop/parser.gleam",
              reason: "a tool writes it",
            )

          // Act
          let run = run_standards(standards)

          // Assert
          run
          |> get_diagnostics
          |> map(get_diagnostic_message)
          |> should
          |> be_equal([
            "add_exception for src/shop/parser.gleam names Lint.NoSuchRule, which is not a rule of the standards: add the rule with add_rule, or remove the exception",
          ])
          |> or_fail_with("Expected the diagnostic of the unknown rule")
        },
      ),
      it("gives the message of an exception for a rule that allows none", fn() {
        // Arrange
        let root =
          create_package_with("gives-the-message-of-an-exception-for-a-rule", [
            #("src/shop/parser.gleam", join(get_nested_function("parse"), "\n")),
          ])
        let standards =
          create_excepted_standards(root)
          |> set_rule(
            no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
          )
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_diagnostics
        |> map(get_diagnostic_message)
        |> should
        |> be_equal([
          "Lint.NoNestedCase allows no exception, so add_exception for src/shop/parser.gleam covers nothing: remove it, and change the code",
        ])
        |> or_fail_with("Expected the message of the strict rule")
      }),
      it("gives the message of an exception with no reason", fn() {
        // Arrange
        let root =
          create_package_with("gives-the-message-of-an-exception-with-no-re", [
            #("src/shop/parser.gleam", join(get_nested_function("parse"), "\n")),
          ])
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_diagnostics
        |> map(get_diagnostic_message)
        |> should
        |> be_equal([
          "add_exception for Lint.NoNestedCase in src/shop/parser.gleam has no reason: write why the rule does not hold in the file",
        ])
        |> or_fail_with("Expected the message of the missing reason")
      }),
      it("gives the message of an exception with a wrong path", fn() {
        // Arrange
        let root =
          create_package_with("gives-the-message-of-an-exception-with-a-wro", [
            #("src/shop/parser.gleam", join(get_nested_function("parse"), "\n")),
          ])
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "../parser.gleam",
            reason: "a tool writes it",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_diagnostics
        |> map(get_diagnostic_message)
        |> should
        |> be_equal([
          "Lint.NoNestedCase: the path \"../parser.gleam\" of add_exception is not relative to the root of the package: give a path such as src/shop/parser.gleam, with no empty, . or .. part",
        ])
        |> or_fail_with("Expected the message of the wrong path")
      }),
      it("gives the message of a second exception for one rule and file", fn() {
        // Arrange
        let root =
          create_package_with("gives-the-message-of-a-second-exception-for-", [
            #("src/shop/parser.gleam", join(get_nested_function("parse"), "\n")),
          ])
        let standards =
          create_excepted_standards(root)
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "a tool writes it",
          )
          |> add_exception(
            no_nested_case(max_depth: 1),
            file: "src/shop/parser.gleam",
            reason: "again",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_diagnostics
        |> map(get_diagnostic_message)
        |> should
        |> be_equal([
          "add_exception repeats an exception for Lint.NoNestedCase in src/shop/parser.gleam: remove one of them",
        ])
        |> or_fail_with("Expected the message of the repeated exception")
      }),
      it("covers the problems of a text file", fn() {
        // Arrange
        let root =
          create_package_with("covers-the-problems-of-a-text-file", [
            #("notes.txt", "TODO: price\n"),
          ])
        let standards =
          create_standards()
          |> add_rule(create_word_rule())
          |> set_root(root)
          |> add_exception(
            create_word_rule(),
            file: "notes.txt",
            reason: "the notes are a list of work",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the word in notes.txt to be covered")
      }),
      it("lists the covered word of a text file with its reason", fn() {
        // Arrange
        let root =
          create_package_with("lists-the-covered-word-of-a-text-file", [
            #("notes.txt", "TODO: price\n"),
          ])
        let standards =
          create_standards()
          |> add_rule(create_word_rule())
          |> set_root(root)
          |> add_exception(
            create_word_rule(),
            file: "notes.txt",
            reason: "the notes are a list of work",
          )

        // Act
        let run = run_standards(standards)

        // Assert
        run
        |> get_exceptions
        |> map(get_exception_reason)
        |> should
        |> be_equal(["the notes are a list of work"])
        |> or_fail_with("Expected the word to be an exception with the reason")
      }),
      it(
        "keeps the diagnostic of a file with an exception that does not parse",
        fn() {
          // Arrange
          let root =
            create_package_with("keeps-the-diagnostic-of-a-file-with-an-excep", [
              #("src/broken.gleam", "pub fn broken( {\n"),
            ])
          let standards =
            create_excepted_standards(root)
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "src/broken.gleam",
              reason: "a tool writes it",
            )

          // Act
          let run = run_standards(standards)

          // Assert
          run
          |> get_diagnostics
          |> map(get_diagnostic_message)
          |> should
          |> be_equal(["could not parse: unexpected token \"{\""])
          |> or_fail_with("Expected the parse error and no crash")
        },
      ),
      it(
        "shows the whole line of a file with no line break in an unused exception",
        fn() {
          // Arrange
          let root =
            create_package_with("shows-the-whole-line-of-a-file-with-no-line-", [
              #("src/shop/grade.gleam", "pub fn grade() -> Int { 1 }"),
            ])
          let standards =
            create_excepted_standards(root)
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "src/shop/grade.gleam",
              reason: "a tool writes it",
            )

          // Act
          let run = run_standards(standards)

          // Assert
          run
          |> get_problems
          |> map(get_problem_code)
          |> should
          |> be_equal(["pub fn grade() -> Int { 1 }"])
          |> or_fail_with("Expected the one line of the file")
        },
      ),
      it(
        "reports nothing for an exception for a file outside the paths of the run",
        fn() {
          // Arrange
          let root =
            create_package_with("reports-nothing-for-an-exception-for-a-file-", [
              #(
                "src/shop/grade.gleam",
                join(get_nested_function("grade"), "\n"),
              ),
              #("src/shop/parser.gleam", "pub fn parse() -> Int { 1 }\n"),
            ])
          let standards =
            create_excepted_standards(root)
            |> add_rule(unimported_module_rule())
            |> set_paths(["src/shop/grade.gleam"])
            |> add_exception(
              no_nested_case(max_depth: 1),
              file: "src/shop/parser.gleam",
              reason: "a tool writes it",
            )

          // Act
          let run = run_standards(standards)

          // Assert
          run
          |> get_problems
          |> filter(is_unused_problem)
          |> should
          |> be_equal([])
          |> or_fail_with(
            "Expected no unused exception for a file that the run does not check",
          )
        },
      ),
    ]),
  ])
}
