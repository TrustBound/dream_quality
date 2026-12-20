//// The footers of a commit message, as Conventional Commits 1.0.0 (items
//// 8 to 10, 16) defines them: the last paragraph of the body, when its
//// first line is a footer. A footer is a token, then `: ` or ` #`, then a
//// value that is not blank. A token has no spaces, with a `-` in their
//// place, except `BREAKING CHANGE`. A line that is not a footer goes on
//// the value of the footer above it. The words `breaking change` in
//// another case count as a token too, so a rule can name them.

import dream_quality.{type BodyLine, BodyLine}
import gleam/list.{all, drop_while, reverse, take_while}
import gleam/result.{try}
import gleam/string.{contains, lowercase, split_once, to_graphemes, trim}

/// One footer, at the line of its token.
pub type Footer {
  Footer(token: String, value: String, line: Int)
}

/// The footers of the body, in order. A body whose last paragraph does not
/// start with a footer has none.
pub fn get_footers(lines: List(BodyLine)) -> List(Footer) {
  case get_last_paragraph(lines) {
    [BodyLine(text:, line:), ..rest] ->
      start_footers(parse_footer(text, line), rest)
    [] -> []
  }
}

/// The lines after the last empty line.
pub fn get_last_paragraph(lines: List(BodyLine)) -> List(BodyLine) {
  lines
  |> reverse
  |> drop_while(is_blank_line)
  |> take_while(is_text_line)
  |> reverse
}

/// A footer with `: `, or else with ` #`, of one line.
pub fn parse_footer(text: String, line: Int) -> Result(Footer, Nil) {
  case parse_footer_with(text, ": ", line) {
    Ok(footer) -> Ok(footer)
    Error(Nil) -> parse_footer_with(text, " #", line)
  }
}

fn start_footers(
  first: Result(Footer, Nil),
  rest: List(BodyLine),
) -> List(Footer) {
  case first {
    Ok(footer) -> parse_footers(rest, [footer])
    Error(Nil) -> []
  }
}

fn is_blank_line(line: BodyLine) -> Bool {
  trim(line.text) == ""
}

fn is_text_line(line: BodyLine) -> Bool {
  !is_blank_line(line)
}

fn parse_footers(lines: List(BodyLine), footers: List(Footer)) -> List(Footer) {
  case lines, footers {
    [], _ -> reverse(footers)
    [BodyLine(text:, line:), ..rest], [last, ..others] ->
      parse_footers(
        rest,
        add_line(parse_footer(text, line), text, last, others),
      )
    [_, ..rest], [] -> parse_footers(rest, [])
  }
}

/// A new footer, or the line on the value of the last one.
fn add_line(
  footer: Result(Footer, Nil),
  text text: String,
  last last: Footer,
  others others: List(Footer),
) -> List(Footer) {
  case footer {
    Ok(footer) -> [footer, last, ..others]
    Error(Nil) -> [Footer(..last, value: last.value <> "\n" <> text), ..others]
  }
}

fn parse_footer_with(
  text: String,
  separator separator: String,
  line line: Int,
) -> Result(Footer, Nil) {
  use #(token, value) <- try(split_once(text, separator))
  create_footer(token, value, line)
}

fn create_footer(
  token: String,
  value value: String,
  line line: Int,
) -> Result(Footer, Nil) {
  case is_footer_text(token, value:) {
    True -> Ok(Footer(token:, value:, line:))
    False -> Error(Nil)
  }
}

/// Whether the token is a token, and the value has text.
fn is_footer_text(token: String, value value: String) -> Bool {
  is_token(token) && trim(value) != ""
}

fn is_token(token: String) -> Bool {
  lowercase(token) == "breaking change" || is_plain_token(token)
}

fn is_plain_token(token: String) -> Bool {
  token != "" && all(to_graphemes(token), is_token_character)
}

fn is_token_character(character: String) -> Bool {
  character != ""
  && contains(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-",
    character,
  )
}
