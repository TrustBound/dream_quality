//// The standards of a run: the rules, the paths, the patterns and the root
//// that a team sets, and the check of the rules before the run.

import dream_quality.{DuplicateRule, NoRuleToSet, get_name}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import dream_quality/standards.{
  add_rule, create_standards, get_exclude, get_paths, get_root, get_rules,
  get_warn_fails, set_exclude, set_paths, set_root, set_rule, set_warn_fails,
  validate_standards,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import gleam/list.{append, drop, map}

const exception_rules = [
  "Exceptions.NoReason", "Exceptions.UnknownRule", "Exceptions.Repeated",
  "Exceptions.Unused",
]

pub fn tests() -> TestSuite {
  describe("standards", [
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
        |> be_equal(Ok(Nil))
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
  ])
}
