//// The result that a full run or `check` saves for a Git hook, with
//// `--hook-lines=<file>`. Only a saved result is an answer: a run that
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
//// checklist pull-request
//// ```
////
//// The line `checklist pull-request` says that the checklist is in the
//// pull request, so the `pre-push` hook reminds the author of it. The line
//// `checklist commit` says that the run of `message` failed only for the
//// checklist, so the `commit-msg` hook can ask the author.

import dream_quality/internal/checklist/checklist_place.{get_template_path}
import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/standards.{
  type Standards, get_agent_document, get_baseline, get_document, get_root,
}
import gleam/list.{append, filter_map, map}
import gleam/option.{type Option, None, Some, to_result}
import gleam/result.{map_error}
import gleam/string.{concat}
import simplifile.{type FileError, describe_error, write}

/// Saves the result of a run that ended with `exit_code` in `file`, when
/// the run is an answer: its exit code is 0 or 1. `asked` is true when the
/// checklist of a commit alone failed the run.
///
/// Returns the message of a file that cannot be written.
pub fn save_hook_lines(
  file: Option(String),
  exit_code exit_code: Int,
  standards standards: Standards,
  asked asked: Bool,
) -> Result(Nil, String) {
  case file, exit_code < 2 {
    Some(path), True -> write_result(path, standards:, asked:)
    _, _ -> Ok(Nil)
  }
}

fn write_result(
  path: String,
  standards standards: Standards,
  asked asked: Bool,
) -> Result(Nil, String) {
  write(path, format_result(standards, asked:))
  |> map_error(create_write_message(_, path))
}

fn format_result(standards: Standards, asked asked: Bool) -> String {
  let files =
    [
      get_document(standards),
      get_agent_document(standards),
      get_template_path(standards),
      get_baseline(standards),
    ]
    |> filter_map(to_result(_, Nil))
    |> map(format_file_line(_, root: get_root(standards)))
  ["dream_quality result\n", ..files]
  |> append(get_checklist_lines(standards, asked:))
  |> concat
}

fn get_checklist_lines(
  standards: Standards,
  asked asked: Bool,
) -> List(String) {
  [
    #(get_template_path(standards) != None, "checklist pull-request\n"),
    #(asked, "checklist commit\n"),
  ]
  |> filter_map(keep_line)
}

fn keep_line(line: #(Bool, String)) -> Result(String, Nil) {
  case line.0 {
    True -> Ok(line.1)
    False -> Error(Nil)
  }
}

fn format_file_line(path: String, root root: String) -> String {
  "file " <> join_root(root, path) <> "\n"
}

fn create_write_message(error: FileError, path: String) -> String {
  "--hook-lines cannot write " <> path <> ": " <> describe_error(error)
}
