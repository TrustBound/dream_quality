//// The output blocks of the README and the guides are copies of the files in
//// test/snippets/output. These tests run the standards of the docs and
//// compare the real output with those files. The list of the optional rules
//// in the docs is compared with the rules in src.

import dream_quality/reporter.{create_agent_reporter, create_sarif_reporter}
import fixtures/doc_outputs.{
  load_expected, load_expected_log, load_rule_names_in_list,
  load_rule_names_in_src, new_package_source, new_package_test, parse_log,
  remove_times, run_command_output, run_dependencies_output, run_docs_output,
  run_example_output, run_new_package_output, run_package_output,
  run_reporter_output, run_toml_output,
}

import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/standards.{create_standards}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/reporters/bdd.{format}
import dream_test/runner.{new, run, silent}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  type SnippetMain, BlankStandards, BuiltStandards, NoErrorDiscard, NoNestedCase,
  OneRuleMain, OneRuleStandards, PackageMain, run_init_in_vm, run_snippet_in_vm,
}
import fixtures/init_folders.{save_nested}
import fixtures/projects.{create_init_folder, start_repository}
import gleam/list.{contains, each, filter}
import gleam/result.{map}
import gleam/string.{contains as has_text}
import simplifile.{type FileError, read, read_directory}
import snippets/init/package_changed.{create_shop_standards}
import snippets/team_command.{get_team_standards}
import team/long_function_name_failure

const deep_source =
  "pub fn get_price(size: Int, color: Int, is_sale: Bool) -> Int {
  case size {
    1 ->
      case color {
        1 ->
          case is_sale {
            True -> 5
            False -> 10
          }
        _ -> 12
      }
    _ -> 20
  }
}
"

const flat_source =
  "pub fn get_price(size: Int) -> Int {
  size * 10
}
"

const cart_source =
  "pub type Cart {
  Cart(total: Float)
}

pub fn cart_total(cart: Cart) -> Float {
  cart.total
}
"

pub fn tests() -> TestSuite {
  describe("the output and the rule list in the docs", [
    group("the output blocks", [
      it("shows the report of one rule as a warning", fn() {
        // Arrange
        let files = [#("src/price.gleam", deep_source)]

        // Act
        let output = run_after_init("one-rule", files:, snippet: OneRuleMain)

        // Assert
        output
        |> should
        |> be_equal(load_expected("one_rule", 0))
        |> or_fail_with("Expected one_rule.txt with exit code 0")
      }),
      it("shows a run that finds nothing", fn() {
        // Arrange
        let files = [#("src/price.gleam", flat_source)]

        // Act
        let output = run_after_init("clean", files:, snippet: OneRuleMain)

        // Assert
        output
        |> should
        |> be_equal(load_expected("clean", 0))
        |> or_fail_with("Expected clean.txt with exit code 0")
      }),
      it("shows only the error of a wrong argument", fn() {
        // Arrange
        let files = [#("src/price.gleam", flat_source)]

        // Act
        let output =
          run_command_output(
            "wrong-argument",
            arguments: ["--json"],
            files:,
            standards: OneRuleStandards,
          )

        // Assert
        output
        |> should
        |> be_equal(load_expected("wrong_argument", 2))
        |> or_fail_with("Expected wrong_argument.txt with exit code 2")
      }),
      it("shows a failed test of a rule as Dream Test reports it", fn() {
        // Arrange
        let suite = long_function_name_failure.tests()

        // Act
        let report =
          new([suite])
          |> silent
          |> run
          |> format
          |> remove_times

        // Assert
        Ok(#(1, report))
        |> should
        |> be_equal(load_expected("failed_rule_test", 1))
        |> or_fail_with("Expected failed_rule_test.txt")
      }),
      it("shows a run with no rule", fn() {
        // Arrange
        let files = [#("src/price.gleam", flat_source)]

        // Act
        let output =
          run_package_output("no-rule", files:, standards: create_standards())

        // Assert
        output
        |> should
        |> be_equal(load_expected("no_rule", 2))
        |> or_fail_with("Expected no_rule.txt with exit code 2")
      }),
      it("shows the report of the standards of one team", fn() {
        // Arrange
        // the standards leave out test/fixtures, so a file must be there
        let files = [
          #("src/cart.gleam", cart_source),
          #("test/fixtures/flat.gleam", flat_source),
        ]

        // Act
        let output =
          run_package_output("team", files:, standards: get_team_standards())

        // Assert
        output
        |> should
        |> be_equal(load_expected("team", 1))
        |> or_fail_with("Expected team.txt with exit code 1")
      }),
      it("shows the agent report of the standards of one team", fn() {
        // Arrange
        let files = [
          #("src/cart.gleam", cart_source),
          #("test/fixtures/flat.gleam", flat_source),
        ]

        // Act
        let output =
          run_reporter_output(
            "team-agent",
            reporter: create_agent_reporter(),
            files:,
            standards: get_team_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(load_expected("team_agent", 1))
        |> or_fail_with("Expected team_agent.txt with exit code 1")
      }),
      it("shows the SARIF log of the standards of one team", fn() {
        // Arrange
        let files = [
          #("src/cart.gleam", cart_source),
          #("test/fixtures/flat.gleam", flat_source),
        ]

        // Act
        let output =
          run_reporter_output(
            "team-sarif",
            reporter: create_sarif_reporter(),
            files:,
            standards: get_team_standards(),
          )
          |> map(parse_log)

        // Assert
        output
        |> should
        |> be_equal(load_expected_log("team.sarif", 1))
        |> or_fail_with("Expected team.sarif with exit code 1")
      }),
      it("lists the exceptions of the exceptions example", fn() {
        // Arrange
        let assert Ok(source) = read("test/snippets/rules/exceptions.gleam")
        let files = [#("src/reply.gleam", source)]
        let standards =
          BuiltStandards(
            base: BlankStandards,
            rules: [NoNestedCase(max_depth: 1), NoErrorDiscard],
            reporters: [],
          )

        // Act
        let output =
          run_command_output(
            "exceptions",
            arguments: ["--exceptions"],
            files:,
            standards:,
          )

        // Assert
        output
        |> should
        |> be_equal(load_expected("exceptions", 0))
        |> or_fail_with("Expected exceptions.txt with exit code 0")
      }),
      it("shows the report of the nested case example", fn() {
        // Arrange
        let rule = no_nested_case(max_depth: 1)

        // Act
        let output = run_example_output("nested_case", rule)

        // Assert
        output
        |> should
        |> be_equal(load_expected("nested_case", 1))
        |> or_fail_with("Expected nested_case.txt with exit code 1")
      }),
      it("shows the report of the dropped reason example", fn() {
        // Arrange
        let rule = no_error_discard()

        // Act
        let output = run_example_output("error_reason_discard", rule)

        // Assert
        output
        |> should
        |> be_equal(load_expected("error_reason_discard", 1))
        |> or_fail_with("Expected error_reason_discard.txt with exit code 1")
      }),
      it("shows the report of the parameters example", fn() {
        // Arrange
        let rule = few_parameters(max_unlabelled: 2)

        // Act
        let output = run_example_output("few_parameters", rule)

        // Assert
        output
        |> should
        |> be_equal(load_expected("few_parameters", 1))
        |> or_fail_with("Expected few_parameters.txt with exit code 1")
      }),
      it("shows the report of the levels example", fn() {
        // Arrange
        let name = "shop_cart"

        // Act
        let output = run_toml_output(name)

        // Assert
        output
        |> should
        |> be_equal(load_expected("levels", 1))
        |> or_fail_with("Expected levels.txt with exit code 1")
      }),
      it("shows the report of the docs of a shop", fn() {
        // Arrange
        let expected = load_expected("docs", 1)

        // Act
        let output = run_docs_output()

        // Assert
        output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected docs.txt with exit code 1")
      }),
      it("shows the report of the dependencies of a package on Hex", fn() {
        // Arrange
        let expected = load_expected("dependencies", 1)

        // Act
        let output = run_dependencies_output()

        // Assert
        output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected dependencies.txt with exit code 1")
      }),
      it("shows the report of the development dependencies example", fn() {
        // Arrange
        let name = "shop_money"

        // Act
        let output = run_toml_output(name)

        // Assert
        output
        |> should
        |> be_equal(load_expected("forbidden", 1))
        |> or_fail_with("Expected forbidden.txt with exit code 1")
      }),
      it("shows the report of a new package with a rule package", fn() {
        // Arrange
        let files = [
          #("src/shop.gleam", new_package_source),
          #("test/shop_test.gleam", new_package_test),
        ]

        // Act
        let output = run_after_init("package-run", files:, snippet: PackageMain)

        // Assert
        output
        |> should
        |> be_equal(load_expected("package_run", 0))
        |> or_fail_with("Expected package_run.txt with exit code 0")
      }),
      it("shows the report of a team that changed a rule package", fn() {
        // Arrange
        let standards = create_shop_standards()

        // Act
        let output = run_new_package_output("package-changed", standards)

        // Assert
        output
        |> should
        |> be_equal(load_expected("package_changed", 0))
        |> or_fail_with("Expected package_changed.txt with exit code 0")
      }),
      it("shows the report of the module name example", fn() {
        // Arrange
        let rule = no_module_prefix()

        // Act
        let output = run_example_output("pool", rule)

        // Assert
        output
        |> should
        |> be_equal(load_expected("pool", 1))
        |> or_fail_with("Expected pool.txt with exit code 1")
      }),
    ]),
    group("the pages of HexDocs", [
      it("lists each guide in the pages of gleam.toml", fn() {
        // Arrange
        let assert Ok(toml) = read("gleam.toml")
        let assert Ok(guides) = read_directory("docs/guides")

        // Act
        let missing =
          filter(guides, fn(guide) {
            !has_text(toml, "source = \"./docs/guides/" <> guide <> "\"")
          })

        // Assert
        missing
        |> should
        |> be_equal([])
        |> or_fail_with(
          "Expected each file of docs/guides in [documentation] pages",
        )
      }),
    ]),
    group("the list of all rules", [
      it("has one section for each rule in src", fn() {
        // Arrange
        let names = load_rule_names_in_src()

        // Act
        let sections = load_rule_names_in_list("## ", "\n")

        // Assert
        sections
        |> should
        |> be_equal(names)
        |> or_fail_with("Expected a section in docs/rules.md for each rule")
      }),
      it("has one line of the table for each rule in src", fn() {
        // Arrange
        let names = load_rule_names_in_src()

        // Act
        let lines = load_rule_names_in_list("| [`", "`]")

        // Assert
        lines
        |> should
        |> be_equal(names)
        |> or_fail_with(
          "Expected a line of the table in docs/rules.md for each rule",
        )
      }),
      it("compares with a real list of rules", fn() {
        // Arrange
        let names = load_rule_names_in_src()

        // Act
        let has_known_rule = map(names, contains(_, "Lint.NoNestedCase"))

        // Assert
        has_known_rule
        |> should
        |> be_ok()
        |> be_equal(True)
        |> or_fail_with("Expected the names of the rules in src")
      }),
    ]),
  ])
}

/// The exit code and the output of a file of the guides, run as a new user
/// runs it: in a package with these files, in Git, where `init` wrote
/// STANDARDS.md and AGENTS.md.
fn run_after_init(
  name: String,
  files files: List(#(String, String)),
  snippet snippet: SnippetMain,
) -> Result(#(Int, String), FileError) {
  let folder = create_init_folder("doc-" <> name)
  each(files, fn(file) { save_nested(folder <> "/" <> file.0, file.1) })
  let _ = run_init_in_vm(arguments: [], folder:)
  start_repository(folder)
  let outcome = run_snippet_in_vm(snippet, folder:)
  Ok(#(outcome.exit_code, outcome.output))
}
