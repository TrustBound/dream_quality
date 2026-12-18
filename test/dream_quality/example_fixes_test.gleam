//// The fix of the bad example of each rule with a fix gives a file with
//// no problem of that rule. The list below names every such rule: a rule
//// with a fix that is not on it fails the second or the third test.

import dream_quality.{type Problem, type Rule, get_name}
import dream_quality/rules/code.{no_echo}
import dream_quality/rules/docs.{guide_contents, readme_section_order}
import dream_quality/rules/modules.{
  Imports, PrivateFunctions, PublicFunctions, Types, no_needless_qualification,
  order_in_file,
}
import dream_quality/sample.{
  type SampleError, type SampleRun, create_sample, get_fixed_source, get_fixes,
  get_problems, run_rule,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/list.{
  filter, filter_map, flat_map, length, map, sort, try_map, unique,
}
import gleam/result.{map_error, replace_error, try}
import gleam/string.{compare, contains, ends_with, inspect, split, split_once}
import simplifile.{type FileError, read, read_directory}

/// A rule with a fix, and its bad example: the file at `path` with the
/// text of `example`, a file of the folder of snippets.
type FixedExample {
  FixedExample(rule: Rule, path: String, example: String)
}

pub fn tests() -> TestSuite {
  describe("the fixes of the bad examples", [
    it("leaves no problem of its rule after the fix of each example", fn() {
      // Arrange
      let examples = get_fixed_examples()

      // Act
      let left = try_map(examples, count_left_problems)

      // Assert
      left
      |> should
      |> be_equal(Ok(map(examples, name_with_none)))
      |> or_fail_with("Expected a fix in each example, and no problem after it")
    }),
    it("names each rule with a fix in the column Fix of the rules", fn() {
      // Arrange
      let names = get_listed_names()

      // Act
      let in_column = read_fix_column_names()

      // Assert
      in_column
      |> should
      |> be_equal(Ok(names))
      |> or_fail_with(
        "Expected the rules with Safe or Unsafe in docs/rules.md and the list of this test to be the same",
      )
    }),
    it("lists each rule whose example output has a fix", fn() {
      // Arrange
      let names = get_listed_names()

      // Act
      let missing =
        read_fixed_output_rules()
        |> result.map(filter(_, is_not_in(_, names)))

      // Assert
      missing
      |> should
      |> be_equal(Ok([]))
      |> or_fail_with("Expected each rule with a fix in an output on the list")
    }),
  ])
}

const snippets = "test/snippets/"

fn get_fixed_examples() -> List(FixedExample) {
  [
    FixedExample(
      rule: order_in_file(order: [
        Imports,
        Types,
        PublicFunctions,
        PrivateFunctions,
      ]),
      path: "src/order_in_file.gleam",
      example: "rules/order_in_file.gleam",
    ),
    FixedExample(
      rule: no_needless_qualification(),
      path: "src/no_needless_qualification.gleam",
      example: "rules/no_needless_qualification.gleam",
    ),
    FixedExample(
      rule: no_echo(),
      path: "src/no_echo.gleam",
      example: "rules/no_echo.gleam.txt",
    ),
    FixedExample(
      rule: guide_contents(["docs/guides/*.md"]),
      path: "docs/guides/checkout.md",
      example: "rules/guide_no_contents.md",
    ),
    FixedExample(
      rule: readme_section_order([
        "What is *?",
        "Features",
        "Installation",
        "License",
      ]),
      path: "README.md",
      example: "rules/shop_readme.md",
    ),
  ]
}

fn name_with_none(example: FixedExample) -> #(String, Int, Int) {
  #(get_name(example.rule), 1, 0)
}

fn get_listed_names() -> List(String) {
  get_fixed_examples()
  |> map(get_example_name)
  |> sort(compare)
}

fn get_example_name(example: FixedExample) -> String {
  get_name(example.rule)
}

fn is_not_in(name: String, names: List(String)) -> Bool {
  !list.contains(names, name)
}

/// The rule, 1 when the example has at least one fix, and the problems of
/// the rule after the fixes.
fn count_left_problems(
  example: FixedExample,
) -> Result(#(String, Int, Int), String) {
  use source <- try(read_snippet(example.example))
  use before <- try(run_on(example, source))
  use fixed <- try(
    get_fixed_source(before, path: example.path)
    |> map_error(format_sample_error),
  )
  use after <- try(run_on(example, fixed))
  Ok(#(
    get_name(example.rule),
    int_min(length(get_fixes(before)), 1),
    length(filter(get_problems(after), has_rule(_, get_name(example.rule)))),
  ))
}

fn run_on(example: FixedExample, source: String) -> Result(SampleRun, String) {
  create_sample(path: example.path, source:)
  |> run_rule(example.rule)
  |> map_error(format_sample_error)
}

fn has_rule(problem: Problem, name: String) -> Bool {
  problem.rule == name
}

fn int_min(a: Int, b: Int) -> Int {
  case a < b {
    True -> a
    False -> b
  }
}

fn format_sample_error(error: SampleError) -> String {
  inspect(error)
}

fn read_snippet(path: String) -> Result(String, String) {
  read(snippets <> path) |> replace_error("cannot read " <> path)
}

/// The rules of the tables of docs/rules.md whose column Fix is Safe or
/// Unsafe.
fn read_fix_column_names() -> Result(List(String), FileError) {
  use text <- result.map(read("docs/rules.md"))
  split(text, "\n")
  |> filter_map(get_fixed_row_name)
  |> sort(compare)
}

fn get_fixed_row_name(line: String) -> Result(String, Nil) {
  case is_fixed_row(line), split_once(line, "| [`") {
    True, Ok(#("", rest)) -> split_once(rest, "`]") |> result.map(get_first)
    _, _ -> Error(Nil)
  }
}

fn get_first(pair: #(String, String)) -> String {
  pair.0
}

/// The rule of each output snippet that reports one rule and has a line
/// `Fixes:`.
fn read_fixed_output_rules() -> Result(List(String), FileError) {
  use names <- try(read_directory(snippets <> "output"))
  use texts <- result.map(
    names
    |> filter(ends_with(_, ".txt"))
    |> try_map(read_output),
  )
  texts
  |> filter(contains(_, "\nFixes:"))
  |> flat_map(get_single_rule)
  |> unique
  |> sort(compare)
}

fn read_output(name: String) -> Result(String, FileError) {
  read(snippets <> "output/" <> name)
}

/// The rule of an output with the header of one rule, such as
/// `Lint.NoEcho, 1 error`.
fn get_single_rule(text: String) -> List(String) {
  case filter_map(split(text, "\n"), get_header_rule) {
    [name] -> [name]
    _ -> []
  }
}

/// Whether the row of the table names a fix that is safe or unsafe.
fn is_fixed_row(line: String) -> Bool {
  ends_with(line, "| Safe |") || ends_with(line, "| Unsafe |")
}

fn get_header_rule(line: String) -> Result(String, Nil) {
  use #(name, count) <- try(split_once(line, ", "))
  get_counted_rule(name, count:)
}

/// The name of the rule, when the name is a rule and the count counts
/// errors or warnings.
fn get_counted_rule(name: String, count count: String) -> Result(String, Nil) {
  case is_rule_name(name), is_problem_count(count) {
    True, True -> Ok(name)
    _, _ -> Error(Nil)
  }
}

fn is_rule_name(name: String) -> Bool {
  contains(name, ".") && !contains(name, " ")
}

fn is_problem_count(count: String) -> Bool {
  is_error_count(count) || is_warning_count(count)
}

fn is_error_count(count: String) -> Bool {
  ends_with(count, " error") || ends_with(count, " errors")
}

fn is_warning_count(count: String) -> Bool {
  ends_with(count, " warning") || ends_with(count, " warnings")
}
