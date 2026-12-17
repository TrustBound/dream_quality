//// The folder of the baseline: `rules.jsonl`, and one small file for each
//// source file with a problem or an exception. The small file of
//// `src/shop/cart.gleam` is `src/shop/cart.gleam.jsonl`, with one line in
//// JSON for each problem and each exception.

import dream_quality/internal/files/line_ends.{is_same_text}
import dream_quality/result.{type Diagnostic, Diagnostic} as _run_result
import gleam/dict.{type Dict, from_list, has_key, keys, to_list}
import gleam/dynamic/decode.{type Decoder, at, field, one_of}
import gleam/int.{to_string}
import gleam/json.{object, parse}
import gleam/list.{
  any, append, drop, filter, index_map, map, reverse, sort, try_map,
}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order, break_tie}
import gleam/pair
import gleam/result.{
  map as map_result, map_error, replace, replace_error, try, unwrap,
}
import gleam/string.{
  compare, drop_end, drop_start, ends_with, join, length, split, starts_with,
}
import simplifile.{
  type FileError, Enoent, create_directory_all, delete, describe_error,
  get_files, read, write,
}

/// One line of a small file: a problem that the team accepted, or an
/// exception with its reason.
pub type BaselineLine {
  /// A problem, with the text of its line.
  ProblemLine(place: String, rule: String, code: String)
  /// An exception, with its reason.
  ExceptionLine(place: String, rule: String, reason: String)
}

/// The name of the file with the rules that are on.
pub const rules_file = "rules.jsonl"

/// The marks that Git puts in a file with a conflict. The lines of both
/// sides stay, and the next full run writes the correct lines.
const conflict_marks = ["<<<<<<<", "=======", ">>>>>>>", "|||||||"]

/// The lines of each source file, by its path. A folder that is not there
/// has no lines.
pub fn read_baseline(
  folder: String,
) -> Result(Dict(String, List(BaselineLine)), Diagnostic) {
  case get_files(folder) {
    Ok(files) -> read_line_files(folder, files)
    Error(Enoent) -> Ok(dict.new())
    Error(error) -> Error(create_file_diagnostic(folder, error))
  }
}

/// The source path of each small file in `folder` with a conflict sign of
/// Git at the start of a line, such as `<<<<<<<`. A full run reads both
/// sides of the conflict, and writes the file again without the signs.
pub fn find_conflicted_files(folder: String) -> List(String) {
  get_files(folder)
  |> unwrap([])
  |> filter(is_line_file(_, folder))
  |> filter(has_conflict_signs)
  |> map(get_source_path(_, folder))
  |> sort(compare)
}

/// Writes the small file of each path of `lines`, deletes the small file
/// of each path of `old` that has no line now, and writes `rules_text`
/// into `rules.jsonl`. With no `rules_text`, `rules.jsonl` stays as it is.
/// Gives whether a file changed.
pub fn write_baseline(
  folder: String,
  old old: Dict(String, List(BaselineLine)),
  lines lines: Dict(String, List(BaselineLine)),
  rules_text rules_text: Option(String),
) -> Result(Bool, Diagnostic) {
  use deleted <- try(
    try_map(filter(keys(old), is_left_out(_, lines)), delete_file(_, folder)),
  )
  use written <- try(try_map(
    append(
      get_rules_files(rules_text, folder),
      map(to_list(lines), create_line_file(_, folder)),
    ),
    write_if_changed,
  ))
  Ok(deleted != [] || any(written, is_true))
}

/// The line at another place.
pub fn set_line_place(line: BaselineLine, place: String) -> BaselineLine {
  case line {
    ProblemLine(..) -> ProblemLine(..line, place:)
    ExceptionLine(..) -> ExceptionLine(..line, place:)
  }
}

/// The text of the lines of one source file, in a fixed order.
pub fn format_lines(lines: List(BaselineLine)) -> String {
  lines
  |> sort(compare_lines)
  |> map(format_line)
  |> join("")
}

fn has_conflict_signs(file: String) -> Bool {
  read(file)
  |> map_result(split(_, "\n"))
  |> unwrap([])
  |> any(is_conflict_line)
}

fn is_conflict_line(line: String) -> Bool {
  any(conflict_marks, starts_with(line, _))
}

fn read_line_files(
  folder: String,
  files: List(String),
) -> Result(Dict(String, List(BaselineLine)), Diagnostic) {
  files
  |> filter(is_line_file(_, folder))
  |> try_map(read_line_file(_, folder))
  |> map_result(from_list)
}

fn read_line_file(
  file: String,
  folder: String,
) -> Result(#(String, List(BaselineLine)), Diagnostic) {
  use text <- try(read(file) |> map_error(create_file_diagnostic(file, _)))
  parse_line_file(text, file)
  |> map_result(pair.new(get_source_path(file, folder), _))
}

fn parse_line_file(
  text: String,
  file: String,
) -> Result(List(BaselineLine), Diagnostic) {
  split(text, "\n")
  |> index_map(create_numbered)
  |> filter(is_content_line)
  |> try_map(parse_line(_, file))
}

fn create_numbered(line: String, index: Int) -> #(Int, String) {
  #(index + 1, line)
}

fn is_content_line(numbered: #(Int, String)) -> Bool {
  numbered.1 != "" && !is_conflict_line(numbered.1)
}

fn parse_line(
  numbered: #(Int, String),
  file: String,
) -> Result(BaselineLine, Diagnostic) {
  parse(numbered.1, line_decoder())
  |> replace_error(Diagnostic(
    path: file <> ":" <> to_string(numbered.0),
    place: None,
    message: "this line is not a line of the baseline: correct it, or remove it and run the standards again",
  ))
}

fn line_decoder() -> Decoder(BaselineLine) {
  use place <- field("in", decode.string)
  use rule <- field("rule", decode.string)
  one_of(
    at(["code"], decode.string)
      |> decode.map(ProblemLine(place, rule, _)),
    [
      at(["exception"], decode.string)
      |> decode.map(ExceptionLine(place, rule, _)),
    ],
  )
}

fn format_line(line: BaselineLine) -> String {
  let last = case line {
    ProblemLine(code:, ..) -> #("code", json.string(code))
    ExceptionLine(reason:, ..) -> #("exception", json.string(reason))
  }
  object([
    #("in", json.string(line.place)),
    #("rule", json.string(line.rule)),
    last,
  ])
  |> json.to_string
  <> "\n"
}

fn compare_lines(a: BaselineLine, b: BaselineLine) -> Order {
  compare(a.place, b.place)
  |> break_tie(compare(a.rule, b.rule))
  |> break_tie(compare(format_line(a), format_line(b)))
}

fn is_line_file(file: String, folder: String) -> Bool {
  ends_with(file, ".jsonl") && file != folder <> "/" <> rules_file
}

fn get_source_path(file: String, folder: String) -> String {
  file
  |> drop_start(length(folder) + 1)
  |> drop_end(length(".jsonl"))
}

fn is_left_out(path: String, lines: Dict(String, List(BaselineLine))) -> Bool {
  !has_key(lines, path)
}

fn create_line_file(
  entry: #(String, List(BaselineLine)),
  folder: String,
) -> #(String, String) {
  #(folder <> "/" <> entry.0 <> ".jsonl", format_lines(entry.1))
}

fn delete_file(path: String, folder: String) -> Result(Nil, Diagnostic) {
  let file = folder <> "/" <> path <> ".jsonl"
  delete(file) |> map_error(create_file_diagnostic(file, _))
}

/// Writes the text when the file has another text, and gives whether it
/// wrote.
fn write_if_changed(file_text: #(String, String)) -> Result(Bool, Diagnostic) {
  case
    read(file_text.0) |> map_result(is_same_text(_, file_text.1)) == Ok(True)
  {
    True -> Ok(False)
    False -> save_file(file_text.0, file_text.1)
  }
}

fn save_file(file: String, text: String) -> Result(Bool, Diagnostic) {
  use _ <- try(
    create_directory_all(get_folder(file))
    |> map_error(create_file_diagnostic(file, _)),
  )
  write(to: file, contents: text)
  |> map_error(create_file_diagnostic(file, _))
  |> replace(True)
}

fn get_folder(file: String) -> String {
  split(file, "/")
  |> reverse
  |> drop(1)
  |> reverse
  |> join("/")
}

fn get_rules_files(
  rules_text: Option(String),
  folder: String,
) -> List(#(String, String)) {
  case rules_text {
    Some(text) -> [#(folder <> "/" <> rules_file, text)]
    None -> []
  }
}

fn is_true(value: Bool) -> Bool {
  value
}

fn create_file_diagnostic(path: String, error: FileError) -> Diagnostic {
  Diagnostic(
    path:,
    place: None,
    message: "the run cannot read or write the baseline here: "
      <> describe_error(error),
  )
}
