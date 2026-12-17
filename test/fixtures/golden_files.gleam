//// The expected outputs of the reporters, as files in `test/golden/`. A
//// file ends with one line break, which the output does not have.

import gleam/list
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
