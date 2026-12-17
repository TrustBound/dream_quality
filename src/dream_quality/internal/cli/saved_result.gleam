//// The result that a full run or `check` saves for a Git hook, with
//// `--save-result=<file>`. Only a saved result is an answer: a run that
//// stopped, or that crashed, saves nothing, so the hook does not take its
//// exit code for a judgement of the code.
////
//// The file has one line for each file that the run can write, relative
//// to the folder where the run started, so that the hook can put them in
//// the commit:
////
//// ```text illustration
//// dream_quality result
//// file STANDARDS.md
//// file standards_baseline
//// ```

import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/standards.{
  type Standards, get_baseline, get_document, get_root, get_short_document,
}
import gleam/list.{filter_map, map, prepend}
import gleam/option.{type Option, Some, to_result}
import gleam/result.{map_error}
import gleam/string.{concat}
import simplifile.{type FileError, describe_error, write}

/// Saves the result of a run that ended with `exit_code` in `file`, when
/// the run is an answer: its exit code is 0 or 1.
///
/// Returns the message of a file that cannot be written.
pub fn save_result(
  file: Option(String),
  exit_code exit_code: Int,
  standards standards: Standards,
) -> Result(Nil, String) {
  case file, exit_code < 2 {
    Some(path), True -> write_result(path, standards)
    _, _ -> Ok(Nil)
  }
}

fn write_result(path: String, standards: Standards) -> Result(Nil, String) {
  write(path, format_result(standards))
  |> map_error(create_write_message(_, path))
}

fn format_result(standards: Standards) -> String {
  [
    get_document(standards),
    get_short_document(standards),
    get_baseline(standards),
  ]
  |> filter_map(to_result(_, Nil))
  |> map(format_file_line(_, root: get_root(standards)))
  |> prepend("dream_quality result\n")
  |> concat
}

fn format_file_line(path: String, root root: String) -> String {
  "file " <> join_root(root, path) <> "\n"
}

fn create_write_message(error: FileError, path: String) -> String {
  "--save-result cannot write " <> path <> ": " <> describe_error(error)
}
