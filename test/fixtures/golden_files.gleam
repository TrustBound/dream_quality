//// The expected outputs of the reporters, as files in `test/golden/`. A
//// file ends with one line break, which the output does not have.

import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import gleam/string
import simplifile

/// The text of a file in `test/golden/`, without its last line break, or a
/// text that names the file and the reason when it cannot be read.
pub fn read_golden(name: String) -> String {
  let path = "test/golden/" <> name <> ".txt"
  case simplifile.read(path) {
    Ok(text) -> drop_last_line_break(text)
    Error(error) ->
      "could not read " <> path <> ": " <> simplifile.describe_error(error)
  }
}

fn drop_last_line_break(text: String) -> String {
  case string.ends_with(text, "\n") {
    True -> string.drop_end(text, 1)
    False -> text
  }
}

/// The output with each time of `--times` as `#`, because a time is not the
/// same in two runs. A time line is `  Rule: 1.2 ms, 3 files`.
pub fn mask_times(output: String) -> String {
  output
  |> string.split("\n")
  |> list.map(mask_time_line)
  |> string.join("\n")
}

fn mask_time_line(line: String) -> String {
  case string.split_once(line, " ms, ") {
    Ok(#(before, after)) -> mask_time(before) <> " ms, " <> after
    Error(Nil) -> line
  }
}

fn mask_time(before: String) -> String {
  case string.split_once(before, ": ") {
    Ok(#(name, _time)) -> name <> ": #"
    Error(Nil) -> before
  }
}

/// A SARIF log as a value, with each `microseconds` as 0, or the text when
/// it is not JSON, so that a test fails with the text in its message.
pub fn parse_sarif(text: String) -> Dynamic {
  let masked = mask_microseconds(text)
  json.parse(masked, decode.dynamic)
  |> result.unwrap(dynamic.string(masked))
}

/// The SARIF log in `test/golden/<name>.sarif`, as a value.
pub fn read_golden_sarif(name: String) -> Dynamic {
  let path = "test/golden/" <> name <> ".sarif"
  case simplifile.read(path) {
    Ok(text) -> parse_sarif(text)
    Error(error) ->
      dynamic.string(
        "could not read " <> path <> ": " <> simplifile.describe_error(error),
      )
  }
}

fn mask_microseconds(text: String) -> String {
  case string.split(text, "\"microseconds\":") {
    [first, ..rest] ->
      string.join([first, ..list.map(rest, drop_number)], "\"microseconds\":")
    [] -> text
  }
}

/// The part after a key, with the number at its start, and any space
/// before it, as 0.
fn drop_number(part: String) -> String {
  "0" <> drop_digits(string.trim_start(part))
}

fn drop_digits(text: String) -> String {
  case string.pop_grapheme(text) {
    Ok(#(first, rest)) -> drop_digit(first:, rest:, text:)
    Error(Nil) -> text
  }
}

fn drop_digit(
  first first: String,
  rest rest: String,
  text text: String,
) -> String {
  case string.contains("0123456789", first) {
    True -> drop_digits(rest)
    False -> text
  }
}
