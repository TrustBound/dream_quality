//// The lines of a TOML file that start inside a multi-line string. A `#`
//// at the start of such a line is text of the string, not a comment.

import gleam/list.{drop, reverse}
import gleam/string.{join, to_graphemes}
import tom.{type ParseError, KeyAlreadyInUse, Unexpected}

/// Where the reader is: in a comment, in one of the four kinds of string,
/// or in none.
type Place {
  /// Outside strings and comments.
  Outside
  /// After a `#`, up to the end of the line.
  InComment
  /// In a string with `"` on one line.
  InBasic
  /// In a string with `'` on one line.
  InLiteral
  /// In a string with `"""`, over lines.
  InLongBasic
  /// In a string with `'''`, over lines.
  InLongLiteral
}

/// The numbers of the lines, counted from 1, that start inside a
/// multi-line string.
pub fn get_string_lines(source: String) -> List(Int) {
  read(to_graphemes(source), place: Outside, line: 1, found: [])
}

pub fn format_parse_error(error: ParseError) -> String {
  case error {
    Unexpected(got:, expected:) ->
      "found " <> got <> " where " <> expected <> " must be"
    KeyAlreadyInUse(key:) ->
      "the key " <> join(key, ".") <> " is there two times"
  }
}

fn read(
  characters: List(String),
  place place: Place,
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case characters {
    [] -> reverse(found)
    ["\n", ..rest] | ["\r\n", ..rest] ->
      start_line(rest, place: apply_line_end(place), line: line + 1, found:)
    _ -> find_lines_in(characters, place:, line:, found:)
  }
}

/// Only a multi-line string goes on after the end of a line.
fn apply_line_end(place: Place) -> Place {
  case place {
    InLongBasic | InLongLiteral -> place
    _ -> Outside
  }
}

fn start_line(
  characters: List(String),
  place place: Place,
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case place {
    InLongBasic | InLongLiteral ->
      read(characters, place:, line:, found: [line, ..found])
    _ -> read(characters, place:, line:, found:)
  }
}

fn find_lines_in(
  characters: List(String),
  place place: Place,
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case place {
    Outside -> find_lines_outside(characters, line:, found:)
    InComment -> read(drop(characters, 1), place:, line:, found:)
    InBasic -> find_lines_in_basic(characters, line:, found:)
    InLiteral -> find_lines_in_literal(characters, line:, found:)
    InLongBasic -> find_lines_in_long_basic(characters, line:, found:)
    InLongLiteral -> find_lines_in_long_literal(characters, line:, found:)
  }
}

fn find_lines_outside(
  characters: List(String),
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case characters {
    ["#", ..rest] -> read(rest, place: InComment, line:, found:)
    ["\"", "\"", "\"", ..rest] -> read(rest, place: InLongBasic, line:, found:)
    ["\"", ..rest] -> read(rest, place: InBasic, line:, found:)
    ["'", "'", "'", ..rest] -> read(rest, place: InLongLiteral, line:, found:)
    ["'", ..rest] -> read(rest, place: InLiteral, line:, found:)
    [_, ..rest] | [] as rest -> read(rest, place: Outside, line:, found:)
  }
}

/// A backslash escapes the next character, but never the end of a line.
fn find_lines_in_basic(
  characters: List(String),
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case characters {
    ["\\", next, ..rest] if next != "\n" && next != "\r\n" ->
      read(rest, place: InBasic, line:, found:)
    ["\"", ..rest] -> read(rest, place: Outside, line:, found:)
    [_, ..rest] | [] as rest -> read(rest, place: InBasic, line:, found:)
  }
}

fn find_lines_in_literal(
  characters: List(String),
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case characters {
    ["'", ..rest] -> read(rest, place: Outside, line:, found:)
    [_, ..rest] | [] as rest -> read(rest, place: InLiteral, line:, found:)
  }
}

/// The string ends at three quotes. One or two more quotes right before
/// them are text of the string.
fn find_lines_in_long_basic(
  characters: List(String),
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case characters {
    ["\\", next, ..rest] if next != "\n" && next != "\r\n" ->
      read(rest, place: InLongBasic, line:, found:)
    ["\"", "\"", "\"", ..rest] ->
      read(trim_quotes(rest, "\""), place: Outside, line:, found:)
    [_, ..rest] | [] as rest -> read(rest, place: InLongBasic, line:, found:)
  }
}

fn find_lines_in_long_literal(
  characters: List(String),
  line line: Int,
  found found: List(Int),
) -> List(Int) {
  case characters {
    ["'", "'", "'", ..rest] ->
      read(trim_quotes(rest, "'"), place: Outside, line:, found:)
    [_, ..rest] | [] as rest -> read(rest, place: InLongLiteral, line:, found:)
  }
}

/// At most two quotes after the end of a long string.
fn trim_quotes(characters: List(String), quote: String) -> List(String) {
  case characters {
    [first, second, ..rest] if first == quote && second == quote -> rest
    [first, ..rest] if first == quote -> rest
    _ -> characters
  }
}
