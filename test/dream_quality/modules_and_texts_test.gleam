//// The tests of the check `OnModulesAndTexts`: a rule reads all modules
//// and the texts that its paths name, in one call.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, type Texts,
  BadExampleNotReported, OnModulesAndTexts, create_example, create_finding,
  create_rule, get_files, get_syntax, get_text_files, set_examples,
  validate_rules,
}
import dream_quality/rules/modules.{OpaqueTypeAccess, no_internal_attribute}
import dream_quality/standards.{add_rule, create_standards, set_root}
import dream_test/matchers.{
  be_equal, be_ok, contain_string, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/projects.{create_package_with}
import fixtures/standards_runs.{run_with_terminal}
import glance.{type Definition, type Function}
import gleam/int.{to_string}
import gleam/list.{filter, flat_map, length, map}

pub fn tests() -> TestSuite {
  describe("OnModulesAndTexts", [
    it("accepts the examples of a rule that reads modules and texts", fn() {
      // Arrange
      let rule =
        create_bad_rule()
        |> set_examples([
          create_example(
            path: "src/shop/cart.gleam",
            bad: "pub fn bad() {\n  1\n}\n",
            good: "pub fn good() {\n  1\n}\n",
          ),
        ])

      // Act
      let checked = validate_rules([rule])

      // Assert
      checked
      |> should
      |> be_ok
      |> or_fail_with("Expected the examples to pass")
    }),
    it("reports a bad example that the rule does not find", fn() {
      // Arrange
      let rule =
        create_bad_rule()
        |> set_examples([
          create_example(
            path: "src/shop/cart.gleam",
            bad: "pub fn good() {\n  1\n}\n",
            good: "pub fn good() {\n  2\n}\n",
          ),
        ])

      // Act
      let checked = validate_rules([rule])

      // Assert
      checked
      |> should
      |> be_equal(
        Error([
          BadExampleNotReported(rule: "Test.Bad", path: "src/shop/cart.gleam"),
        ]),
      )
      |> or_fail_with("Expected the bad example")
    }),
    it("gives a rule only the texts that its paths name", fn() {
      // Arrange
      let root =
        create_package_with("modules-and-texts", [
          #("src/shop/cart.gleam", "pub fn bad() {\n  1\n}\n"),
          #("src/shop/cart.mjs", "export function bad() {}\n"),
        ])
      let standards =
        create_standards()
        |> add_rule(create_bad_rule())
        |> add_rule(no_internal_attribute(allow: OpaqueTypeAccess))
        |> set_root(root)

      // Act
      let printed = run_with_terminal(standards)

      // Assert
      printed.output
      |> should
      |> contain_string("bad, with 1 text")
      |> or_fail_with("Expected gleam.toml only, not the JavaScript file")
    }),
  ])
}

/// A rule that reports each function named `bad`, and says how many texts
/// it got.
fn create_bad_rule() -> Rule {
  create_rule(
    name: "Test.Bad",
    description: "No function is named bad.",
    check: OnModulesAndTexts(paths: ["gleam.toml"], find: find_bad),
  )
}

fn find_bad(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  let count = length(get_text_files(texts))
  flat_map(get_files(files), find_bad_functions(_, count:))
}

fn find_bad_functions(file: File, count count: Int) -> List(Finding) {
  get_syntax(file).functions
  |> filter(is_bad)
  |> map(create_bad_finding(file, _, count:))
}

fn is_bad(definition: Definition(Function)) -> Bool {
  definition.definition.name == "bad"
}

fn create_bad_finding(
  file: File,
  definition: Definition(Function),
  count count: Int,
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "bad, with " <> to_string(count) <> " text",
  )
}
