//// The test kit and the command give the same problems on the same files.
//// Each case writes the sample to a package, runs the command on it with
//// standards that hold only the rule, and compares each problem line with
//// the problems of the kit. A rule can never pass its tests and fail in use.

import dream_quality.{
  type Problem, type Rule, set_exclude, set_include, set_name,
}
import dream_quality/internal/cli/command_line.{run_with}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/imports.{
  dependency_levels, forbidden_development_dependencies,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{
  type Sample, add_file, create_sample, format_mismatch, get_problems, run_rule,
  validate_problems,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/packages.{create_package_with}
import fixtures/rule_sets.{create_standards_with}
import fixtures/rules.{every_module_rule, unimported_module_rule}
import gleam/int.{parse, to_string}
import gleam/list.{any, append, filter, find, fold, sort}
import gleam/order.{Eq}
import gleam/result.{map_error, replace_error, unwrap}
import gleam/string.{contains, replace, split, starts_with}

/// One case: a name for the package, the files, and the rule.
type Case {
  Case(name: String, files: List(#(String, String)), rule: Rule)
}

pub fn tests() -> TestSuite {
  describe(
    "the test kit and the command",
    list.map(get_cases(), create_parity_test)
      |> append([
        it("gives the same text for a file that does not parse", fn() {
          // Arrange
          let files = [
            #("src/shop/cart.gleam", "pub fn cart_total() { 1 }\n"),
            #("src/broken.gleam", "pub fn broken( {\n"),
          ]
          let command =
            run_command("parity-broken", files:, rule: no_module_prefix())

          // Act
          let kit =
            create_files_sample(files)
            |> run_rule(no_module_prefix())
            |> validate_problems([])
            |> map_error(format_mismatch)

          // Assert
          kit
          |> should
          |> be_equal(Error(
            "The rule did not run: "
            <> get_line_of(command, "src/broken.gleam:"),
          ))
          |> or_fail_with("Expected the diagnostic of the command")
        }),
        it("compares cases that have problems", fn() {
          // Arrange
          let cases = get_cases()

          // Act
          let empty = filter(cases, has_no_kit_problem)

          // Assert
          empty
          |> list.map(get_case_name)
          |> should
          |> be_equal([])
          |> or_fail_with(
            "Expected each case to give the kit problems to compare",
          )
        }),
      ]),
  )
}

fn get_cases() -> List(Case) {
  let prefix_files = [
    #(
      "src/shop/cart.gleam",
      "pub fn cart_total() { 1 }\npub fn get_tax() { 2 }\n",
    ),
    #("src/old/cart.gleam", "/// café 日本\npub fn cart_sum() { 1 }\n"),
    #("test/cart_test.gleam", "pub fn cart_total_test() { 1 }\n"),
  ]
  let config_files = [
    #(
      "gleam.toml",
      "name = \"shop_money\"\n\n[dependencies]\nshop_cart = \"1.0.0\"\n\n[dev-dependencies]\nshop_checks = \"1.0.0\"\n",
    ),
    #("src/shop_money.gleam", "pub fn get_total() { 1 }\n"),
  ]
  [
    Case(
      "parity-levels",
      config_files,
      dependency_levels(from_lowest: [["shop_money"], ["shop_cart"]]),
    ),
    Case(
      "parity-forbidden",
      config_files,
      forbidden_development_dependencies(for_packages: [
        #("shop_money", ["shop_checks"]),
      ]),
    ),
    Case("parity-prefix", prefix_files, no_module_prefix()),
    Case(
      "parity-include",
      prefix_files,
      no_module_prefix() |> set_include(["src/old/**"]),
    ),
    Case(
      "parity-exclude",
      prefix_files,
      no_module_prefix() |> set_exclude(["src/old/**"]),
    ),
    Case(
      "parity-copy",
      prefix_files,
      no_module_prefix() |> set_name("Team.NoCartPrefix"),
    ),
    Case(
      "parity-nested",
      [
        #(
          "src/shop/score.gleam",
          "pub fn get_score(a, b) {\n  // é ü\n  case a {\n    1 -> case b { _ -> 1 }\n    _ -> case b { 2 -> case a { _ -> 3 } _ -> 0 }\n  }\n}\n",
        ),
      ],
      no_nested_case(max_depth: 1),
    ),
    Case(
      "parity-discard",
      [
        #(
          "src/shop/read.gleam",
          "pub fn read(x) {\n  case load(x) {\n    Ok(v) -> v\n    Error(_) -> 0\n  }\n}\n\nfn load(x) { Ok(x) }\n",
        ),
      ],
      no_error_discard(),
    ),
    Case(
      "parity-parameters",
      [#("src/shop/total.gleam", "pub fn get_total(a, b, c) { a + b + c }\n")],
      few_parameters(max_unlabelled: 2),
    ),
    Case(
      "parity-exceptions",
      [
        #(
          "src/shop/cart.gleam",
          "// nolint:Naming.NoModulePrefix -- callers use the old name\npub fn cart_total() { 1 }\n// nolint:Naming.NoModulePrefix -- covers nothing\npub fn get_tax() { 2 }\n// nolint:Naming.NoModulePrefix\npub fn cart_sum() { 3 }\n// nolint:Team.Unknown -- no such rule\npub fn get_fee() { 4 }\npub fn cart_fee() { 5 } // nolint:Naming.NoModulePrefix -- one // nolint:Naming.NoModulePrefix -- two\n",
        ),
      ],
      no_module_prefix(),
    ),
    Case(
      "parity-all-files",
      [
        #(
          "src/shop/cart.gleam",
          "import shop/tax\npub fn get_total() { tax.get_tax() }\n",
        ),
        #("src/shop/tax.gleam", "pub fn get_tax() { 1 }\n"),
        #("test/cart_test.gleam", "pub fn total_test() { 1 }\n"),
      ],
      unimported_module_rule(),
    ),
    Case(
      "parity-every-module",
      [
        #("src/a.gleam", "pub fn a() { 1 }\n"),
        #("dev/b.gleam", "pub fn b() { 1 }\n"),
        #("test/c.gleam", "pub fn c() { 1 }\n"),
      ],
      every_module_rule() |> set_exclude(["dev/**"]),
    ),
  ]
}

fn create_parity_test(case_: Case) {
  it("gives the same problems for " <> case_.name, fn() {
    // Arrange
    let command = run_command(case_.name, files: case_.files, rule: case_.rule)

    // Act
    let kit = get_kit_lines(case_)

    // Assert
    kit
    |> should
    |> be_equal(Ok(get_problem_lines(command, case_.files)))
    |> or_fail_with("Expected the problems of the command")
  })
}

fn run_command(
  name: String,
  files files: List(#(String, String)),
  rule rule: Rule,
) -> String {
  let root = create_package_with(name, files)
  run_with([root], create_standards_with([rule])).output
  |> replace(root <> "/", "")
}

fn create_files_sample(files: List(#(String, String))) -> Sample {
  case files {
    [#(path, source), ..rest] ->
      fold(rest, create_sample(path:, source:), add_sample_file)
    [] -> create_sample(path: "src/empty.gleam", source: "")
  }
}

fn add_sample_file(sample: Sample, file: #(String, String)) -> Sample {
  add_file(sample, path: file.0, source: file.1)
}

fn get_kit_lines(case_: Case) -> Result(List(String), Nil) {
  create_files_sample(case_.files)
  |> run_rule(case_.rule)
  |> result.map(get_problems)
  |> result.map(list.map(_, format_problem))
  |> replace_error(Nil)
}

fn has_no_kit_problem(case_: Case) -> Bool {
  get_kit_lines(case_) == Ok([])
}

fn get_case_name(case_: Case) -> String {
  case_.name
}

fn format_problem(problem: Problem) -> String {
  problem.path
  <> ":"
  <> to_string(problem.line)
  <> ":"
  <> to_string(problem.column)
  <> ": ["
  <> problem.rule
  <> "] "
  <> problem.message
}

/// The problem lines of the command, in the order of the kit: by path, then
/// line, then column.
fn get_problem_lines(
  output: String,
  files: List(#(String, String)),
) -> List(String) {
  output
  |> split("\n")
  |> filter(is_problem_line(_, files))
  |> sort(compare_problem_lines)
}

fn is_problem_line(line: String, files: List(#(String, String))) -> Bool {
  contains(line, ": [") && any(files, starts_with_path(line, _))
}

fn starts_with_path(line: String, file: #(String, String)) -> Bool {
  starts_with(line, file.0 <> ":")
}

fn compare_problem_lines(a: String, b: String) {
  get_line_key(a)
  |> compare_keys(get_line_key(b))
}

fn get_line_key(line: String) -> #(String, Int, Int) {
  case split(line, ":") {
    [path, line_number, column, ..] -> #(
      path,
      parse_number(line_number),
      parse_number(column),
    )
    _ -> #(line, 0, 0)
  }
}

fn parse_number(text: String) -> Int {
  parse(text) |> unwrap(0)
}

fn compare_keys(a: #(String, Int, Int), b: #(String, Int, Int)) {
  string.compare(a.0, b.0)
  |> order_then(int.compare(a.1, b.1))
  |> order_then(int.compare(a.2, b.2))
}

fn order_then(first, second) {
  case first {
    Eq -> second
    _ -> first
  }
}

fn get_line_of(output: String, start: String) -> String {
  output
  |> split("\n")
  |> find(starts_with(_, start))
  |> unwrap("")
}
