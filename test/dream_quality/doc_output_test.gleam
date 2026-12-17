//// The output blocks of the README and the guides are copies of the files in
//// test/snippets/output. These tests run the standards of the docs and
//// compare the real output with those files. The list of the optional rules
//// in the docs is compared with the rules in src.

import dream_quality.{type Rule}
import dream_quality/internal/cli/command_line.{run_with}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/standards.{
  type Standards, add_package, add_rule, create_standards,
}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/reporters/bdd.{format}
import dream_test/runner.{new, run, silent}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/golden_files.{parse_sarif}
import fixtures/packages.{create_package_with}
import gleam/dynamic.{type Dynamic}
import gleam/list.{append, drop, filter, filter_map, flat_map, sort, try_map}
import gleam/regexp.{from_string}
import gleam/result.{map, try}
import gleam/string.{compare, split, split_once, trim_end}
import shop_standards.{create_shop_standards}
import simplifile.{type FileError, get_files, read}
import snippets/init/package_changed
import snippets/one_rule
import snippets/rules/levels.{get_shop_standards}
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
        let output =
          get_output_and_exit_code(
            "one-rule",
            files:,
            standards: one_rule.get_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("one_rule", 0))
        |> or_fail_with("Expected one_rule.txt with exit code 0")
      }),
      it("shows a run that finds nothing", fn() {
        // Arrange
        let files = [#("src/price.gleam", flat_source)]

        // Act
        let output =
          get_output_and_exit_code(
            "clean",
            files:,
            standards: one_rule.get_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("clean", 0))
        |> or_fail_with("Expected clean.txt with exit code 0")
      }),
      it("shows only the error of a wrong argument", fn() {
        // Arrange
        let files = [#("src/price.gleam", flat_source)]

        // Act
        let output =
          get_run_output(
            "wrong-argument",
            arguments: ["--json"],
            files:,
            standards: one_rule.get_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("wrong_argument", 2))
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
        |> be_equal(get_expected("failed_rule_test", 1))
        |> or_fail_with("Expected failed_rule_test.txt")
      }),
      it("shows a run with no rule", fn() {
        // Arrange
        let files = [#("src/price.gleam", flat_source)]

        // Act
        let output =
          get_output_and_exit_code(
            "no-rule",
            files:,
            standards: create_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("no_rule", 2))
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
          get_output_and_exit_code(
            "team",
            files:,
            standards: get_team_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("team", 1))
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
          get_run_output(
            "team-agent",
            arguments: ["--reporter=agent"],
            files:,
            standards: get_team_standards(),
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("team_agent", 1))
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
          get_run_output(
            "team-sarif",
            arguments: ["--reporter=sarif"],
            files:,
            standards: get_team_standards(),
          )
          |> map(parse_log)

        // Assert
        output
        |> should
        |> be_equal(get_expected_log("team.sarif", 1))
        |> or_fail_with("Expected team.sarif with exit code 1")
      }),
      it("lists the exceptions of the exceptions example", fn() {
        // Arrange
        let assert Ok(source) = read("test/snippets/rules/exceptions.gleam")
        let files = [#("src/reply.gleam", source)]
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(no_error_discard())

        // Act
        let output =
          get_run_output(
            "exceptions",
            arguments: ["--exceptions"],
            files:,
            standards:,
          )

        // Assert
        output
        |> should
        |> be_equal(get_expected("exceptions", 0))
        |> or_fail_with("Expected exceptions.txt with exit code 0")
      }),
      it("shows the report of the nested case example", fn() {
        // Arrange
        let rule = no_nested_case(max_depth: 1)

        // Act
        let output = get_example_output("nested_case", rule)

        // Assert
        output
        |> should
        |> be_equal(get_expected("nested_case", 1))
        |> or_fail_with("Expected nested_case.txt with exit code 1")
      }),
      it("shows the report of the dropped reason example", fn() {
        // Arrange
        let rule = no_error_discard()

        // Act
        let output = get_example_output("error_reason_discard", rule)

        // Assert
        output
        |> should
        |> be_equal(get_expected("error_reason_discard", 1))
        |> or_fail_with("Expected error_reason_discard.txt with exit code 1")
      }),
      it("shows the report of the parameters example", fn() {
        // Arrange
        let rule = few_parameters(max_unlabelled: 2)

        // Act
        let output = get_example_output("few_parameters", rule)

        // Assert
        output
        |> should
        |> be_equal(get_expected("few_parameters", 1))
        |> or_fail_with("Expected few_parameters.txt with exit code 1")
      }),
      it("shows the report of the levels example", fn() {
        // Arrange
        let name = "shop_cart"

        // Act
        let output = get_toml_output(name)

        // Assert
        output
        |> should
        |> be_equal(get_expected("levels", 1))
        |> or_fail_with("Expected levels.txt with exit code 1")
      }),
      it("shows the report of the development dependencies example", fn() {
        // Arrange
        let name = "shop_money"

        // Act
        let output = get_toml_output(name)

        // Assert
        output
        |> should
        |> be_equal(get_expected("forbidden", 1))
        |> or_fail_with("Expected forbidden.txt with exit code 1")
      }),
      it("shows the report of a new package with a rule package", fn() {
        // Arrange
        let standards =
          create_standards() |> add_package(create_shop_standards())

        // Act
        let output = get_new_package_output("package-run", standards)

        // Assert
        output
        |> should
        |> be_equal(get_expected("package_run", 0))
        |> or_fail_with("Expected package_run.txt with exit code 0")
      }),
      it("shows the report of a team that changed a rule package", fn() {
        // Arrange
        let standards = package_changed.get_standards()

        // Act
        let output = get_new_package_output("package-changed", standards)

        // Assert
        output
        |> should
        |> be_equal(get_expected("package_changed", 0))
        |> or_fail_with("Expected package_changed.txt with exit code 0")
      }),
      it("shows the report of the module name example", fn() {
        // Arrange
        let rule = no_module_prefix()

        // Act
        let output = get_example_output("pool", rule)

        // Assert
        output
        |> should
        |> be_equal(get_expected("pool", 1))
        |> or_fail_with("Expected pool.txt with exit code 1")
      }),
    ]),
    group("the list of all rules", [
      it("has one section for each rule in src", fn() {
        // Arrange
        let names = get_rule_names_in_src()

        // Act
        let sections = get_rule_names_in_list("## ", "\n")

        // Assert
        sections
        |> should
        |> be_equal(names)
        |> or_fail_with("Expected a section in docs/rules.md for each rule")
      }),
      it("has one line of the table for each rule in src", fn() {
        // Arrange
        let names = get_rule_names_in_src()

        // Act
        let lines = get_rule_names_in_list("| [`", "`]")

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
        let names = get_rule_names_in_src()

        // Act
        let has_known_rule = map(names, list.contains(_, "Lint.NoNestedCase"))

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

fn get_example_output(
  example: String,
  rule: Rule,
) -> Result(#(Int, String), FileError) {
  use source <- try(read("test/snippets/rules/" <> example <> ".gleam"))
  get_output_and_exit_code(
    "example-" <> example,
    files: [#("src/" <> example <> ".gleam", source)],
    standards: create_standards() |> add_rule(rule),
  )
}

/// Runs the standards of the shop in a package with the gleam.toml of the
/// example.
fn get_toml_output(name: String) -> Result(#(Int, String), FileError) {
  use config <- try(read("test/snippets/rules/" <> name <> ".toml"))
  get_output_and_exit_code(
    "example-" <> name,
    files: [
      #("gleam.toml", config),
      #("src/" <> name <> ".gleam", "pub fn total() -> Int {\n  0\n}\n"),
    ],
    standards: get_shop_standards(),
  )
}

/// Runs the standards in a package as `gleam new shop` writes it.
fn get_new_package_output(
  name: String,
  standards: Standards,
) -> Result(#(Int, String), FileError) {
  get_output_and_exit_code(
    name,
    files: [
      #("src/shop.gleam", new_package_source),
      #("test/shop_test.gleam", new_package_test),
    ],
    standards:,
  )
}

const new_package_source =
  "import gleam/io

pub fn main() -> Nil {
  io.println(\"Hello from shop!\")
}
"

const new_package_test =
  "import gleeunit

pub fn main() -> Nil {
  gleeunit.main()
}

// gleeunit test functions end in `_test`
pub fn hello_world_test() {
  let name = \"Joe\"
  let greeting = \"Hello, \" <> name <> \"!\"

  assert greeting == \"Hello, Joe!\"
}
"

/// Runs the standards in a package. A user runs the command in the package
/// root, so the paths show without the folder of the test.
fn get_output_and_exit_code(
  name: String,
  files files: List(#(String, String)),
  standards standards: Standards,
) -> Result(#(Int, String), FileError) {
  get_run_output(name, arguments: [], files:, standards:)
}

fn get_run_output(
  name: String,
  arguments arguments: List(String),
  files files: List(#(String, String)),
  standards standards: Standards,
) -> Result(#(Int, String), FileError) {
  let root = create_package_with("doc-output-" <> name, files)
  let outcome = run_with(append(arguments, [root]), standards)
  Ok(#(outcome.exit_code, string.replace(outcome.output, root <> "/", "")))
}

/// The log as a value, with each time as 0, because a time differs in
/// each run.
fn parse_log(output: #(Int, String)) -> #(Int, Dynamic) {
  #(output.0, parse_sarif(output.1))
}

fn get_expected_log(
  name: String,
  exit_code: Int,
) -> Result(#(Int, Dynamic), FileError) {
  use text <- map(read("test/snippets/output/" <> name))
  #(exit_code, parse_sarif(text))
}

/// The report without the times, which change from run to run.
fn remove_times(report: String) -> String {
  let assert Ok(times) = from_string(" (\\(\\d+ms\\)|in \\d+ms)")
  report
  |> regexp.replace(each: times, in: _, with: "")
  |> trim_end
}

fn get_expected(
  name: String,
  exit_code: Int,
) -> Result(#(Int, String), FileError) {
  use text <- map(read("test/snippets/output/" <> name <> ".txt"))
  #(exit_code, trim_end(text))
}

/// The names of the optional rules, written in their modules, and the
/// names of the four rules of the exceptions, kept as constants.
fn get_rule_names_in_src() -> Result(List(String), FileError) {
  use files <- try(get_files("src/dream_quality/rules"))
  use sources <- try(try_map(files, read))
  use constants <- map(read(
    "src/dream_quality/internal/exceptions/exception_rules.gleam",
  ))
  sources
  |> flat_map(get_texts_between(_, before: "\n    name: \"", after: "\""))
  |> append(get_texts_between(constants, before: " = \"", after: "\""))
  |> filter(string.contains(_, "."))
  |> sort(compare)
}

fn get_rule_names_in_list(
  before: String,
  after: String,
) -> Result(List(String), FileError) {
  use page <- map(read("docs/rules.md"))
  page
  |> get_texts_between(before: "\n" <> before, after: after)
  |> filter(string.contains(_, "."))
  |> sort(compare)
}

fn get_texts_between(
  text: String,
  before before: String,
  after after: String,
) -> List(String) {
  text
  |> split(before)
  |> drop(1)
  |> filter_map(get_text_before(_, after))
}

fn get_text_before(text: String, after: String) -> Result(String, Nil) {
  split_once(text, after)
  |> map(get_first)
}

fn get_first(pair: #(String, String)) -> String {
  pair.0
}
