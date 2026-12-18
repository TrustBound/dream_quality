//// Runs one rule on the example files of its section in docs/rules.md,
//// the same way as the command, and reads the report that the docs show.

import dream_quality.{type Rule}
import dream_quality/standards.{add_rule, create_standards, set_root}
import fixtures/packages.{get_current_directory, save_file}
import fixtures/projects.{create_package_with}
import fixtures/standards_runs.{run_with_terminal}
import gleam/list.{try_map}
import gleam/result.{map, try}
import gleam/string.{replace, trim_end}
import simplifile.{type FileError, read}

/// Runs the rule on the example files, each one at the path of the run.
/// Each pair is the path in the run and the file in `test/snippets/rules/`.
///
/// Returns the exit code and the report, with the paths of the run.
pub fn get_example_report(
  name: String,
  files files: List(#(String, String)),
  rule rule: Rule,
) -> Result(#(Int, String), FileError) {
  use sources <- try(try_map(files, read_example_file))
  let root = create_package_with("rule-example-" <> name, sources)
  let outcome =
    run_with_terminal(create_standards() |> add_rule(rule) |> set_root(root))
  Ok(#(outcome.exit_code, replace(outcome.output, root <> "/", "")))
}

/// Runs a rule that reads types on the example files, as
/// `get_example_report` does. The package has the name `shop`, which the
/// compiler accepts, and the standard library of this project.
pub fn get_typed_example_report(
  name: String,
  files files: List(#(String, String)),
  rule rule: Rule,
) -> Result(#(Int, String), FileError) {
  use sources <- try(try_map(files, read_example_file))
  let root = create_package_with("rule-example-" <> name, sources)
  save_file(
    root <> "/gleam.toml",
    "name = \"shop\"\n\n[dependencies]\ngleam_stdlib = { path = \""
      <> get_current_directory()
      <> "/build/packages/gleam_stdlib\" }\n",
  )
  let outcome =
    run_with_terminal(create_standards() |> add_rule(rule) |> set_root(root))
  Ok(#(outcome.exit_code, replace(outcome.output, root <> "/", "")))
}

/// The report that the docs show for the example, with the exit code of
/// the run.
pub fn load_shown_report(
  name: String,
  exit_code: Int,
) -> Result(#(Int, String), FileError) {
  use text <- map(read("test/snippets/output/" <> name <> ".txt"))
  #(exit_code, trim_end(text))
}

fn read_example_file(
  file: #(String, String),
) -> Result(#(String, String), FileError) {
  use source <- map(read("test/snippets/rules/" <> file.1))
  #(file.0, source)
}
