//// `report <file>`: shows a run again from the SARIF log that
//// `--save-result` saved, with the reporter that `--reporter` names. It
//// runs no rule and reads no source file, so it works in a CI job that
//// cannot run the code, and on a log of an older commit.

import dream_quality/internal/files/root_paths.{get_folder}
import dream_quality/internal/report/sarif_read.{
  format_sarif_read_error, parse_sarif,
}
import dream_quality/reporter.{
  type Reporter, create_sarif_reporter, format_result,
}
import dream_quality/result.{type RunResult, get_exit_code, set_settings_listed}
import gleam/option.{type Option, None, Some, unwrap}
import gleam/result.{map_error, try} as _
import simplifile.{
  type FileError, create_directory_all, describe_error, read, write,
}

/// The answer of `report`: the exit code and the text to print.
pub type ReportAnswer {
  /// The exit code of the run in the log, and the text of the reporter, or
  /// exit code 2 and the reason when the log cannot be shown.
  ReportAnswer(exit_code: Int, output: String)
}

/// The words after `report`, and the reporter that a name gives.
type ReportRequest {
  ReportRequest(file: String, reporter: String, settings: Bool)
}

/// The words after `report` as they are read: each can come one time, in
/// any order.
type ReportWords {
  ReportWords(file: Option(String), reporter: Option(String), settings: Bool)
}

const usage =
  "report takes the file of a saved result, and can take --reporter=<name> and --config, such as report build/standards.sarif --reporter=agent"

/// Shows the log in `words` with the reporter that `find` gives for its
/// name.
pub fn run_report(
  words: List(String),
  find find: fn(String) -> Result(Reporter, Nil),
) -> ReportAnswer {
  case run_report_steps(words, find) {
    Ok(answer) -> answer
    Error(reason) -> ReportAnswer(exit_code: 2, output: reason)
  }
}

/// Writes the SARIF log of `run` to `file`, and its folder when it is not
/// there, for `--save-result`. With no file it writes nothing.
///
/// Returns the message of a file that cannot be written.
pub fn save_log(
  file: Option(String),
  run run: RunResult,
) -> Result(Nil, String) {
  case file {
    Some(path) ->
      save_log_file(path, format_result(create_sarif_reporter(), run))
      |> map_error(create_write_message(_, path))
    None -> Ok(Nil)
  }
}

fn save_log_file(path: String, text: String) -> Result(Nil, FileError) {
  use Nil <- try(create_directory_all(get_folder(path)))
  write(path, text)
}

fn create_write_message(error: FileError, path: String) -> String {
  "--save-result cannot write " <> path <> ": " <> describe_error(error)
}

fn run_report_steps(
  words: List(String),
  find: fn(String) -> Result(Reporter, Nil),
) -> Result(ReportAnswer, String) {
  use request <- try(parse_report(words))
  use chosen <- try(
    find(request.reporter)
    |> map_error(create_unknown_message(_, request.reporter)),
  )
  use text <- try(
    read(request.file)
    |> map_error(create_read_message(_, request.file)),
  )
  use run <- try(
    parse_sarif(text)
    |> map_error(format_sarif_read_error)
    |> map_error(create_log_message(_, request.file)),
  )
  let shown = set_settings_listed(run, request.settings)
  Ok(ReportAnswer(
    exit_code: get_exit_code(shown),
    output: format_result(chosen, shown),
  ))
}

fn parse_report(words: List(String)) -> Result(ReportRequest, String) {
  use read <- try(parse_words(
    words,
    ReportWords(file: None, reporter: None, settings: False),
  ))
  case read.file {
    Some(file) ->
      Ok(ReportRequest(
        file:,
        reporter: unwrap(read.reporter, "terminal"),
        settings: read.settings,
      ))
    None -> Error(usage)
  }
}

/// Reads each word. A flag or a file that comes two times, a reporter with
/// no name, and an unknown flag are a wrong use of `report`.
fn parse_words(
  words: List(String),
  read: ReportWords,
) -> Result(ReportWords, String) {
  case words, read {
    [], _ -> Ok(read)
    ["--config", ..rest], ReportWords(settings: False, ..) ->
      parse_words(rest, ReportWords(..read, settings: True))
    ["--reporter=" <> name, ..rest], ReportWords(reporter: None, ..)
      if name != ""
    -> parse_words(rest, ReportWords(..read, reporter: Some(name)))
    ["--" <> _, ..], _ -> Error(usage)
    [file, ..rest], ReportWords(file: None, ..) ->
      parse_words(rest, ReportWords(..read, file: Some(file)))
    [_, ..], _ -> Error(usage)
  }
}

fn create_unknown_message(_: Nil, name: String) -> String {
  "report knows no reporter " <> name <> ". Add --help to see the options"
}

fn create_read_message(error: FileError, file: String) -> String {
  "report cannot read " <> file <> ": " <> describe_error(error)
}

fn create_log_message(reason: String, file: String) -> String {
  "report cannot show " <> file <> ": " <> reason
}
