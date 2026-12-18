//// The problems of the test kit and of `run_standards` on the same files,
//// in one order, so that a test can compare them.

import dream_quality.{type Problem, type Rule, Problem}
import dream_quality/command.{run_standards}
import dream_quality/result
import dream_quality/sample.{
  type Sample, type SampleError, add_file, create_sample, get_problems, run_rule,
}
import dream_quality/standards.{set_root}
import fixtures/packages.{create_package_with}
import fixtures/rule_sets.{create_standards_with}
import fixtures/standards_runs.{run_with_terminal}
import gleam/int
import gleam/list.{find, fold, map, sort}
import gleam/order.{type Order, break_tie}
import gleam/result.{unwrap} as gleam_result
import gleam/string.{drop_start, length, replace, split, starts_with}

/// The problems of the test kit for `rule` on the files, in the order of
/// their places.
pub fn run_kit_problems(
  files: List(#(String, String)),
  rule rule: Rule,
) -> Result(List(Problem), SampleError) {
  create_files_sample(files)
  |> run_rule(rule)
  |> gleam_result.map(get_problems)
  |> gleam_result.map(sort(_, compare_places))
}

/// The problems of `run_standards` with only `rule`, on a package with the
/// files under build/test-cli-<name>. Each path is relative to the package,
/// as in the test kit, and the problems are in the order of their places.
pub fn run_command_problems(
  name: String,
  files files: List(#(String, String)),
  rule rule: Rule,
) -> List(Problem) {
  let root = create_package_with(name, files)
  create_standards_with([rule])
  |> set_root(root)
  |> run_standards
  |> result.get_problems
  |> map(remove_root(_, root))
  |> sort(compare_places)
}

/// The text of the terminal reporter for `rule` on a package with the files,
/// with the paths relative to the package.
pub fn run_command_text(
  name: String,
  files files: List(#(String, String)),
  rule rule: Rule,
) -> String {
  let root = create_package_with(name, files)
  run_with_terminal(create_standards_with([rule]) |> set_root(root)).output
  |> replace(root <> "/", "")
}

/// The first line of the text that starts with `start`, or the empty text.
pub fn get_line_of(output: String, start: String) -> String {
  output
  |> split("\n")
  |> find(starts_with(_, start))
  |> unwrap("")
}

/// A sample of the test kit with the files, in their order.
pub fn create_files_sample(files: List(#(String, String))) -> Sample {
  case files {
    [#(path, source), ..rest] ->
      fold(rest, create_sample(path:, source:), add_sample_file)
    [] -> create_sample(path: "src/empty.gleam", source: "")
  }
}

fn add_sample_file(sample: Sample, file: #(String, String)) -> Sample {
  add_file(sample, path: file.0, source: file.1)
}

fn remove_root(problem: Problem, root: String) -> Problem {
  Problem(..problem, path: drop_start(problem.path, length(root) + 1))
}

fn compare_places(a: Problem, b: Problem) -> Order {
  string.compare(a.path, b.path)
  |> break_tie(int.compare(a.line, b.line))
  |> break_tie(int.compare(a.column, b.column))
}
