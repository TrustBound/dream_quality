//// The output of the examples of the docs: each runs the standards in
//// a package, as a user runs the command in its root.

import dream_quality.{type Rule}
import dream_quality/reporter.{type Reporter, create_terminal_reporter}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_root,
}
import fixtures/commands.{type TestStandards, run_in_vm}
import fixtures/golden_files.{parse_sarif}
import fixtures/projects.{create_package_with}
import fixtures/standards_runs.{run_with_reporter}
import gleam/dynamic.{type Dynamic}
import gleam/list.{append, drop, filter, filter_map, flat_map, sort, try_map}
import gleam/regexp.{from_string}
import gleam/result.{map, try}
import gleam/string.{compare, contains, split, split_once, trim_end}
import simplifile.{type FileError, get_files, read}
import snippets/rules/dependencies.{get_hex_standards}
import snippets/rules/levels.{get_shop_standards}
import snippets/rules/markdown_rules.{get_docs_standards}

pub const new_package_test =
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

pub const new_package_source =
  "import gleam/io

pub fn main() -> Nil {
  io.println(\"Hello from shop!\")
}
"

/// Runs `rule` on the example of test/snippets/rules, and gives the exit
/// code and the output.
pub fn run_example_output(
  example: String,
  rule: Rule,
) -> Result(#(Int, String), FileError) {
  use source <- try(read("test/snippets/rules/" <> example <> ".gleam"))
  run_package_output(
    "example-" <> example,
    files: [#("src/" <> example <> ".gleam", source)],
    standards: create_standards() |> add_rule(rule),
  )
}

/// Runs the standards of the shop in a package with the gleam.toml of the
/// example.
pub fn run_toml_output(name: String) -> Result(#(Int, String), FileError) {
  use config <- try(read("test/snippets/rules/" <> name <> ".toml"))
  run_package_output(
    "example-" <> name,
    files: [
      #("gleam.toml", config),
      #("src/" <> name <> ".gleam", "pub fn total() -> Int {\n  0\n}\n"),
    ],
    standards: get_shop_standards(),
  )
}

/// Runs the standards of a package on Hex in a package with the
/// gleam.toml of shop_web.
pub fn run_dependencies_output() -> Result(#(Int, String), FileError) {
  use config <- try(read("test/snippets/rules/shop_web.toml"))
  run_package_output(
    "example-dependencies",
    files: [
      #("gleam.toml", config),
      #("src/shop_web.gleam", "pub fn total() -> Int {\n  0\n}\n"),
    ],
    standards: get_hex_standards(),
  )
}

/// Runs the standards of the docs of a shop in a package with the README
/// of the example, one guide and one release note.
pub fn run_docs_output() -> Result(#(Int, String), FileError) {
  use readme <- try(read("test/snippets/rules/shop_readme.md"))
  run_package_output(
    "example-docs",
    files: [
      #("README.md", readme),
      #("releases/release-1.0.0.md", "## Key Highlights\n\n## What's New\n"),
      #(
        "docs/guides/checkout.md",
        "# Checkout\n\n```gleam\nlet total = shop.total()\n```\n",
      ),
      #(
        "docs/guides/returns.md",
        "# Returns\n\n- [Ask for a refund](#ask-for-a-refund)\n\n## Ask for a refund\n\nWrite to the shop.\n",
      ),
      #("src/shop.gleam", "pub fn total() -> Int {\n  0\n}\n"),
    ],
    standards: get_docs_standards(),
  )
}

/// Runs the standards in a package as `gleam new shop` writes it.
pub fn run_new_package_output(
  name: String,
  standards: Standards,
) -> Result(#(Int, String), FileError) {
  run_package_output(
    name,
    files: [
      #("src/shop.gleam", new_package_source),
      #("test/shop_test.gleam", new_package_test),
    ],
    standards:,
  )
}

/// Runs the standards in a package. A user runs the command in the package
/// root, so the paths show without the folder of the test.
pub fn run_package_output(
  name: String,
  files files: List(#(String, String)),
  standards standards: Standards,
) -> Result(#(Int, String), FileError) {
  run_reporter_output(
    name,
    reporter: create_terminal_reporter(),
    files:,
    standards:,
  )
}

/// Runs the standards in a package, and gives the exit code and the text of
/// `reporter`, with the paths relative to the package.
pub fn run_reporter_output(
  name: String,
  reporter reporter: Reporter,
  files files: List(#(String, String)),
  standards standards: Standards,
) -> Result(#(Int, String), FileError) {
  let root = create_package_with("doc-output-" <> name, files)
  let outcome = run_with_reporter(standards |> set_root(root), reporter)
  Ok(#(outcome.exit_code, string.replace(outcome.output, root <> "/", "")))
}

/// Runs the command in a new BEAM over the arguments and the package, as a
/// user runs it in the package root.
pub fn run_command_output(
  name: String,
  arguments arguments: List(String),
  files files: List(#(String, String)),
  standards standards: TestStandards,
) -> Result(#(Int, String), FileError) {
  let root = create_package_with("doc-output-" <> name, files)
  let outcome = run_in_vm(arguments: append(arguments, [root]), standards:)
  Ok(#(outcome.exit_code, string.replace(outcome.output, root <> "/", "")))
}

/// The log as a value, with each time as 0, because a time differs in
/// each run.
pub fn parse_log(output: #(Int, String)) -> #(Int, Dynamic) {
  #(output.0, parse_sarif(output.1))
}

/// The exit code and the SARIF log of test/snippets/output/<name>.
pub fn load_expected_log(
  name: String,
  exit_code: Int,
) -> Result(#(Int, Dynamic), FileError) {
  use text <- map(read("test/snippets/output/" <> name))
  #(exit_code, parse_sarif(text))
}

/// The report without the times, which change from run to run.
pub fn remove_times(report: String) -> String {
  let assert Ok(times) = from_string(" (\\(\\d+ms\\)|in \\d+ms)")
  report
  |> regexp.replace(each: times, in: _, with: "")
  |> trim_end
}

/// The exit code and the text of test/snippets/output/<name>.txt.
pub fn load_expected(
  name: String,
  exit_code: Int,
) -> Result(#(Int, String), FileError) {
  use text <- map(read("test/snippets/output/" <> name <> ".txt"))
  #(exit_code, trim_end(text))
}

/// The names of the optional rules, written in their modules or in a
/// constant whose name ends in `_rule_name`, and the names of the four
/// rules of the exceptions, kept as constants.
pub fn load_rule_names_in_src() -> Result(List(String), FileError) {
  use files <- try(get_files("src/dream_quality/rules"))
  use sources <- try(try_map(files, read))
  use constants <- map(read(
    "src/dream_quality/internal/exceptions/exception_rules.gleam",
  ))
  sources
  |> flat_map(get_texts_between(_, before: "\n    name: \"", after: "\""))
  |> append(
    flat_map(sources, get_texts_between(
      _,
      before: "_rule_name = \"",
      after: "\"",
    )),
  )
  |> append(get_texts_between(constants, before: " = \"", after: "\""))
  |> filter(contains(_, "."))
  |> sort(compare)
}

/// The rule names of docs/rules.md, each between `before` and `after`.
pub fn load_rule_names_in_list(
  before: String,
  after: String,
) -> Result(List(String), FileError) {
  use page <- map(read("docs/rules.md"))
  page
  |> get_texts_between(before: "\n" <> before, after: after)
  |> filter(contains(_, "."))
  |> sort(compare)
}

/// Each text between `before` and the next `after`.
pub fn get_texts_between(
  text: String,
  before before: String,
  after after: String,
) -> List(String) {
  text
  |> split(before)
  |> drop(1)
  |> filter_map(get_text_before(_, after))
}

/// The text before `after`.
pub fn get_text_before(text: String, after: String) -> Result(String, Nil) {
  split_once(text, after)
  |> map(get_first)
}

/// The first part of a pair.
pub fn get_first(pair: #(String, String)) -> String {
  pair.0
}
