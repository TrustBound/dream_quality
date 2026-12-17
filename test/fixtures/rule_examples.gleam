//// Runs one rule on the example files of its section in docs/rules.md,
//// the same way as the command, and reads the report that the docs show.

import dream_quality.{type Rule}
import dream_quality/internal/cli/command_line
import dream_quality/standards.{add_rule, create_standards}
import fixtures/packages.{create_package_with}
import gleam/list
import gleam/result.{map, try}
import gleam/string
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
  use sources <- try(list.try_map(files, read_example_file))
  let root = create_package_with("rule-example-" <> name, sources)
  let outcome =
    command_line.run_with([root], create_standards() |> add_rule(rule))
  Ok(#(outcome.exit_code, string.replace(outcome.output, root <> "/", "")))
}

fn read_example_file(
  file: #(String, String),
) -> Result(#(String, String), FileError) {
  use source <- map(read("test/snippets/rules/" <> file.1))
  #(file.0, source)
}

/// The report that the docs show for the example, with the exit code of
/// the run.
pub fn get_shown_report(
  name: String,
  exit_code: Int,
) -> Result(#(Int, String), FileError) {
  use text <- map(read("test/snippets/output/" <> name <> ".txt"))
  #(exit_code, string.trim_end(text))
}
