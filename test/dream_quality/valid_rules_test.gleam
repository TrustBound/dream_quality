import dream_quality.{
  type Problem, type Rule, ByReader, DuplicateRule, InvalidRuleName, SourceFile,
  create_rule, get_name, get_severity, get_valid_rules, run_rules_on_sources,
  set_name, set_rules_off, validate_rules,
}
import dream_quality/rules/code.{few_parameters, no_nested_case}
import dream_quality/severity.{Error as ErrorSeverity, Off}
import dream_quality/standards.{add_rule, create_standards, validate_standards}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/expected.{nested_source}
import fixtures/source_runs.{get_outcome_problems}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{flat_map, map}
import gleam/result

pub fn tests() -> TestSuite {
  describe("the rules that validation checked", [
    group("validate_rules", [
      it("gives the rules that it checked, in their order", fn() {
        // Arrange
        let rules = [
          few_parameters(max_unlabelled: 2),
          no_nested_case(max_depth: 1),
        ]

        // Act
        let names =
          validate_rules(rules)
          |> result.map(get_valid_rules)
          |> result.map(map(_, get_name))

        // Assert
        names
        |> should
        |> be_ok
        |> be_equal(["Functions.FewParameters", "Lint.NoNestedCase"])
        |> or_fail_with("Expected both rules, in the order of the list")
      }),
      it("reports every problem of several rules at once", fn() {
        // Arrange
        let rules = [
          no_nested_case(max_depth: 1) |> set_name("bad name"),
          few_parameters(max_unlabelled: 2),
          few_parameters(max_unlabelled: 3),
        ]

        // Act
        let checked = validate_rules(rules)

        // Assert
        checked
        |> should
        |> be_equal(
          Error([
            InvalidRuleName("bad name"),
            DuplicateRule("Functions.FewParameters"),
          ]),
        )
        |> or_fail_with("Expected the bad name and the duplicate name")
      }),
    ]),
    group("set_rules_off", [
      it("turns off only the rules that it picks", fn() {
        // Arrange
        let rules =
          create_valid_rules([
            few_parameters(max_unlabelled: 2),
            no_nested_case(max_depth: 1),
          ])

        // Act
        let severities =
          set_rules_off(rules, where: is_named(_, "Lint.NoNestedCase"))
          |> get_valid_rules
          |> map(get_severity)

        // Assert
        severities
        |> should
        |> be_equal([ErrorSeverity, Off])
        |> or_fail_with("Expected only the nested case rule to be off")
      }),
      it("gives a run in which a rule that is off finds nothing", fn() {
        // Arrange
        let rules =
          create_valid_rules([no_nested_case(max_depth: 1)])
          |> set_rules_off(where: is_named(_, "Lint.NoNestedCase"))
        let files = [
          SourceFile(
            path: "src/grade.gleam",
            source: nested_source,
            skipped_rules: [],
          ),
        ]

        // Act
        let problems =
          run_rules_on_sources(files, rules) |> flat_map(get_outcome_problems)

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem from a rule that is off")
      }),
      it("leaves every rule on when it picks none", fn() {
        // Arrange
        let rules = create_valid_rules([no_nested_case(max_depth: 1)])
        let files = [
          SourceFile(
            path: "src/grade.gleam",
            source: nested_source,
            skipped_rules: [],
          ),
        ]

        // Act
        let names =
          run_rules_on_sources(
            files,
            set_rules_off(rules, where: is_named(_, "Team.Other")),
          )
          |> flat_map(get_outcome_problems)
          |> map(get_problem_rule)

        // Assert
        names
        |> should
        |> be_equal(["Lint.NoNestedCase"])
        |> or_fail_with("Expected the rule that it did not pick to run")
      }),
    ]),
    group("validate_standards", [
      it("checks the two rules of the boxes that the run adds", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(create_rule(
            name: "Docs.Read",
            description: "The change reads well.",
            check: ByReader(
              steps: ["Read the change."],
              good: "It reads well.",
              fix: "Write it again.",
            ),
          ))

        // Act
        let names =
          validate_standards(standards)
          |> result.map(get_valid_rules)
          |> result.map(map(_, get_name))

        // Assert
        names
        |> should
        |> be_ok
        |> be_equal([
          "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
          "Exceptions.Unused", "Lint.NoNestedCase", "Docs.Read",
          "Checklist.MissingBox", "Checklist.OpenBox",
        ])
        |> or_fail_with(
          "Expected the rules of the run and the two of the boxes",
        )
      }),
    ]),
  ])
}

fn is_named(rule: Rule, name: String) -> Bool {
  get_name(rule) == name
}

fn get_problem_rule(problem: Problem) -> String {
  problem.rule
}
