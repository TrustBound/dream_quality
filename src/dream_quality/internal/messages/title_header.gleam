//// The parts of a title of Conventional Commits 1.0.0: the type, the
//// marks `!`, the scope, the colon and the text. The parse is loose, so a
//// title with a part out of place still parses, and each rule can name
//// the part that is wrong.

import gleam/list.{drop_while, reverse, take_while}
import gleam/option.{type Option, None, Some}
import gleam/string.{concat, contains, repeat, to_graphemes}

/// The parts of a title that has a type and a colon.
pub type Header {
  Header(
    /// The text before the first `(`, `!`, `:` or space.
    type_name: String,
    /// The count of `!` before the scope.
    marks_before: Int,
    /// The text between the parentheses, as it is, when there is a scope.
    scope: Option(String),
    /// The count of `!` after the scope, or after the type when there is
    /// no scope.
    marks_after: Int,
    /// Whether spaces stand between the type, the marks, the scope and the
    /// colon.
    spaced: Spacing,
    /// The text after the colon, as it is.
    text: String,
  )
}

/// Whether the parts before the colon have spaces between them.
pub type Spacing {
  Spaced
  Joined
}

/// Parses the title.
///
/// Returns `None` when it has no type or no colon where the form puts it.
pub fn parse_header(title: String) -> Option(Header) {
  let characters = to_graphemes(title)
  let type_characters = take_while(characters, is_type_character)
  case type_characters {
    [] -> None
    _ ->
      parse_after_type(
        drop_while(characters, is_type_character),
        concat(type_characters),
      )
  }
}

/// Writes the parts as one title, with no spaces before the colon, the
/// marks after the scope, and one space after the colon when the text
/// starts with no space.
pub fn format_header(header: Header) -> String {
  let scope = case header.scope {
    Some(scope) -> "(" <> scope <> ")"
    None -> ""
  }
  header.type_name
  <> scope
  <> repeat("!", header.marks_before + header.marks_after)
  <> ":"
  <> add_space(header.text)
}

fn parse_after_type(
  characters: List(String),
  type_name: String,
) -> Option(Header) {
  parse_after_marks(parse_marks(characters, Joined), type_name:)
}

/// The header after the marks that follow the type: a scope, or the colon.
fn parse_after_marks(
  marked: #(Int, List(String), Spacing),
  type_name type_name: String,
) -> Option(Header) {
  case marked {
    #(marks_before, ["(", ..inside], spaced) ->
      parse_scope(
        inside,
        type_name: type_name,
        marks_before: marks_before,
        spaced: spaced,
        scope: [],
      )
    #(marks_before, [":", ..text], spaced) ->
      Some(Header(
        type_name:,
        marks_before: 0,
        scope: None,
        marks_after: marks_before,
        spaced:,
        text: concat(text),
      ))
    _ -> None
  }
}

/// Reads the scope up to the first `)` that spaces, marks and a colon
/// follow, so a scope can hold `)` and `:`.
fn parse_scope(
  characters: List(String),
  type_name type_name: String,
  marks_before marks_before: Int,
  spaced spaced: Spacing,
  scope scope: List(String),
) -> Option(Header) {
  case characters {
    [] -> None
    [")", ..rest] ->
      parse_scope_end(
        parse_marks(rest, spaced),
        start: Header(
          type_name:,
          marks_before:,
          scope: None,
          marks_after: 0,
          spaced:,
          text: "",
        ),
        scope:,
        rest:,
      )
    [character, ..rest] ->
      parse_scope(rest, type_name:, marks_before:, spaced:, scope: [
        character,
        ..scope
      ])
  }
}

/// Ends the scope at a `)` that marks and a colon follow, or reads on.
fn parse_scope_end(
  marks: #(Int, List(String), Spacing),
  start start: Header,
  scope scope: List(String),
  rest rest: List(String),
) -> Option(Header) {
  case marks {
    #(marks_after, [":", ..text], spaced) ->
      Some(
        Header(
          ..start,
          scope: Some(concat(reverse(scope))),
          marks_after:,
          spaced:,
          text: concat(text),
        ),
      )
    _ ->
      parse_scope(
        rest,
        type_name: start.type_name,
        marks_before: start.marks_before,
        spaced: start.spaced,
        scope: [")", ..scope],
      )
  }
}

/// Counts the marks among spaces at the start, and notes the spaces.
/// The marks after one mark `!`, with that mark counted.
fn add_mark(
  marked: #(Int, List(String), Spacing),
) -> #(Int, List(String), Spacing) {
  let #(count, rest, spaced) = marked
  #(count + 1, rest, spaced)
}

fn parse_marks(
  characters: List(String),
  spaced: Spacing,
) -> #(Int, List(String), Spacing) {
  case characters {
    ["!", ..rest] -> add_mark(parse_marks(rest, spaced))
    [" ", ..rest] | ["\t", ..rest] -> parse_marks(rest, Spaced)
    _ -> #(0, characters, spaced)
  }
}

fn is_type_character(character: String) -> Bool {
  !contains("(!: \t", character)
}

fn add_space(text: String) -> String {
  case text {
    "" -> " "
    " " <> _ | "\t" <> _ -> text
    _ -> " " <> text
  }
}
