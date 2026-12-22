//// `numbers <folder>`: measures the commit that Git checked out, and adds
//// its line to `<folder>/history.jsonl`, then writes `<folder>/README.md`
//// again from the whole history. The folder is a checkout of the branch
//// `standards-reports`. A commit that already has a line changes nothing,
//// so a job that runs again does no harm. A run that stops, such as on
//// code that does not compile, adds a line with no rule: "Not measured".

import dream_quality/internal/baseline/branch.{
  type BranchError, find_repository, format_branch_error, no_git_flags,
  run_in_repository,
}
import dream_quality/internal/report/history.{
  type HistoryError, type HistoryLine, HistoryLine, create_measured_line,
  format_history_error, format_line, format_page, parse_history,
}
import dream_quality/internal/report/numbers.{get_counted_numbers}
import dream_quality/result.{type Diagnostic, type RunResult, get_diagnostics}
import dream_quality/standards.{type Standards}
import gleam/list.{any, append}
import gleam/result.{map_error, try} as _
import gleam/string.{ends_with, slice, trim}
import simplifile.{
  type FileError, Enoent, describe_error, is_directory, read, write,
}

/// The answer of `numbers`: the exit code and the text to print.
pub type NumbersAnswer {
  /// Exit code 0 and what changed, or exit code 2 and why nothing could
  /// change.
  NumbersAnswer(exit_code: Int, output: String)
}

/// What prevented the command from recording the measurement.
type NumbersError {
  InvalidArguments
  MissingFolder(folder: String)
  FolderReadFailed(folder: String, cause: FileError)
  ReadFailed(path: String, cause: FileError)
  WriteFailed(path: String, cause: FileError)
  CommitFailed(cause: BranchError)
  HistoryFailed(path: String, cause: HistoryError)
}

/// The words after `numbers`.
type NumbersRequest {
  NumbersRequest(folder: String, branch: String)
}

/// The commit that Git checked out.
type Commit {
  Commit(name: String, date: String)
}

const usage =
  "numbers takes the folder of history.jsonl and README.md, and can take --branch=<name> for the heading of its page, such as numbers ../numbers --branch=main"

/// Measures the commit with `measure`, and saves its line and the page in
/// the folder that `words` names.
pub fn run_numbers_command(
  words: List(String),
  standards: Standards,
  measure measure: fn(Standards) -> RunResult,
) -> NumbersAnswer {
  case save_numbers(words, standards, measure:) {
    Ok(output) -> NumbersAnswer(exit_code: 0, output:)
    Error(reason) ->
      NumbersAnswer(exit_code: 2, output: format_numbers_error(reason))
  }
}

fn format_numbers_error(error: NumbersError) -> String {
  case error {
    InvalidArguments -> usage
    MissingFolder(folder:) ->
      "numbers cannot find the folder "
      <> folder
      <> ": make the folder first, with the files of the branch standards-reports when it has them"
    FolderReadFailed(folder:, cause:) ->
      "numbers cannot read the folder "
      <> folder
      <> ": "
      <> describe_error(cause)
    ReadFailed(path:, cause:) ->
      "numbers cannot read " <> path <> ": " <> describe_error(cause)
    WriteFailed(path:, cause:) ->
      "numbers cannot write " <> path <> ": " <> describe_error(cause)
    CommitFailed(cause:) -> format_branch_error(cause)
    HistoryFailed(path:, cause:) ->
      "numbers cannot read " <> path <> ": " <> format_history_error(cause)
  }
}

fn save_numbers(
  words: List(String),
  standards: Standards,
  measure measure: fn(Standards) -> RunResult,
) -> Result(String, NumbersError) {
  use request <- try(parse_request(words))
  use Nil <- try(validate_folder(request.folder))
  use commit <- try(load_commit(standards.get_root(standards)))
  let file = request.folder <> "/history.jsonl"
  use text <- try(load_history_text(file))
  use lines <- try(
    parse_history(text)
    |> map_error(HistoryFailed(file, _)),
  )
  case any(lines, is_commit(_, commit.name)) {
    True ->
      Ok(
        file
        <> " already has commit "
        <> get_short(commit.name)
        <> ", so numbers changed nothing.",
      )
    False ->
      measure(standards)
      |> create_line(commit)
      |> save_history_line(request:, text:, lines:)
  }
}

fn parse_request(words: List(String)) -> Result(NumbersRequest, NumbersError) {
  case words {
    [folder] -> Ok(NumbersRequest(folder:, branch: "main"))
    [folder, "--branch=" <> branch] if branch != "" ->
      Ok(NumbersRequest(folder:, branch:))
    _ -> Error(InvalidArguments)
  }
}

fn validate_folder(folder: String) -> Result(Nil, NumbersError) {
  case is_directory(folder) {
    Error(error) -> Error(FolderReadFailed(folder, error))
    Ok(True) -> Ok(Nil)
    Ok(False) -> Error(MissingFolder(folder))
  }
}

fn load_commit(root: String) -> Result(Commit, NumbersError) {
  use repository <- try(
    find_repository(root, given: no_git_flags, who: "numbers")
    |> map_error(CommitFailed),
  )
  use name <- try(
    run_in_repository(repository, ["rev-parse", "HEAD"])
    |> map_error(CommitFailed),
  )
  use date <- try(
    run_in_repository(repository, ["log", "-1", "--format=%cs", "HEAD"])
    |> map_error(CommitFailed),
  )
  Ok(Commit(name: trim(name), date: trim(date)))
}

/// The history so far, or no text when the file is not there yet.
fn load_history_text(file: String) -> Result(String, NumbersError) {
  case read(file) {
    Ok(text) -> Ok(text)
    Error(Enoent) -> Ok("")
    Error(error) -> Error(ReadFailed(file, error))
  }
}

fn is_commit(line: HistoryLine, name: String) -> Bool {
  line.commit == name
}

/// The line of the run, with no rule when the run stopped.
fn create_line(run: RunResult, commit: Commit) -> #(HistoryLine, String) {
  case get_diagnostics(run) {
    [] -> #(
      create_measured_line(
        commit: commit.name,
        date: commit.date,
        counted: get_counted_numbers(run),
      ),
      "",
    )
    [first, ..] -> #(
      HistoryLine(commit: commit.name, date: commit.date, rules: []),
      format_stop(first),
    )
  }
}

fn format_stop(diagnostic: Diagnostic) -> String {
  " as not measured, because the run stopped: " <> diagnostic.message
}

fn save_history_line(
  created: #(HistoryLine, String),
  request request: NumbersRequest,
  text text: String,
  lines lines: List(HistoryLine),
) -> Result(String, NumbersError) {
  let #(line, why) = created
  let history = request.folder <> "/history.jsonl"
  let page = request.folder <> "/README.md"
  // The page goes first: when the history cannot be written, the next
  // run measures the commit again and writes both.
  use Nil <- try(save_file(
    page,
    format_page(append(lines, [line]), branch: request.branch),
  ))
  use Nil <- try(save_file(
    history,
    add_line_break(text) <> format_line(line) <> "\n",
  ))
  Ok(
    "numbers added commit "
    <> get_short(line.commit)
    <> why
    <> ". It wrote "
    <> history
    <> " and "
    <> page
    <> ".",
  )
}

fn add_line_break(text: String) -> String {
  case is_line_ended(text) {
    True -> text
    False -> text <> "\n"
  }
}

/// Whether the text is empty, or ends with a line break.
fn is_line_ended(text: String) -> Bool {
  text == "" || ends_with(text, "\n")
}

fn save_file(path: String, text: String) -> Result(Nil, NumbersError) {
  write(path, text) |> map_error(WriteFailed(path, _))
}

fn get_short(commit: String) -> String {
  slice(commit, 0, 7)
}
