//// The patterns of the tool for a title or a scope: plain text, `*` for
//// any text, `{a,b}` for one of some texts, `{digits}` and `{word}`, and
//// `{*}`, `{{}` and `{}}` for a literal `*`, `{` and `}`. A pattern
//// matches the whole text. Braces do not nest. The search remembers each
//// place that failed, so a pattern with many stars ends fast.

import gleam/list.{append, drop, flat_map, length, map, reverse}
import gleam/result.{try}
import gleam/set.{type Set, insert, new}
import gleam/string.{concat, contains, split, to_graphemes}

/// A pattern that parsed.
pub opaque type TextPattern {
  TextPattern(parts: List(Part))
}

type Part {
  Literal(characters: List(String))
  AnyText
  OneOf(options: List(List(String)))
  Digits
  Word
}

/// Why a pattern does not parse, at a column counted in characters from 1.
pub type PatternFault {
  /// A `{` with no `}` after it.
  UnclosedBrace(column: Int)
  /// A `}` with no `{` before it.
  UnopenedBrace(column: Int)
  /// `{}`, which holds nothing.
  EmptyBraces(column: Int)
  /// A name in braces that is not `digits` or `word`.
  UnknownName(column: Int, name: String)
  /// A `{` inside braces.
  NestedBraces(column: Int)
}

/// A state of the search: the parts left and the characters left, with
/// their counts.
type Search {
  Search(
    parts: List(Part),
    part_count: Int,
    characters: List(String),
    character_count: Int,
  )
}

/// Parses a pattern.
pub fn parse_pattern(pattern: String) -> Result(TextPattern, PatternFault) {
  parse_parts(to_graphemes(pattern), column: 1, parts: [])
}

/// Whether the pattern matches the whole text.
pub fn is_pattern_match(pattern: TextPattern, text: String) -> Bool {
  let characters = to_graphemes(text)
  match_parts(
    Search(
      parts: pattern.parts,
      part_count: length(pattern.parts),
      characters:,
      character_count: length(characters),
    ),
    new(),
  ).0
}

fn parse_parts(
  characters: List(String),
  column column: Int,
  parts parts: List(Part),
) -> Result(TextPattern, PatternFault) {
  case characters {
    [] -> Ok(TextPattern(reverse(parts)))
    ["{", "{", "}", ..rest] ->
      parse_parts(rest, column: column + 3, parts: add_literal(parts, "{"))
    ["{", "}", "}", ..rest] ->
      parse_parts(rest, column: column + 3, parts: add_literal(parts, "}"))
    ["{", "*", "}", ..rest] ->
      parse_parts(rest, column: column + 3, parts: add_literal(parts, "*"))
    ["{", ..rest] -> parse_braces(rest, column:, parts:, inside: [])
    ["}", ..] -> Error(UnopenedBrace(column))
    ["*", ..rest] ->
      parse_parts(rest, column: column + 1, parts: [AnyText, ..parts])
    [character, ..rest] ->
      parse_parts(
        rest,
        column: column + 1,
        parts: add_literal(parts, character),
      )
  }
}

/// Reads the text between a `{` at `column` and its `}`.
fn parse_braces(
  characters: List(String),
  column column: Int,
  parts parts: List(Part),
  inside inside: List(String),
) -> Result(TextPattern, PatternFault) {
  case characters {
    [] -> Error(UnclosedBrace(column))
    ["{", ..] -> Error(NestedBraces(column + 1 + length(inside)))
    ["}", ..rest] -> parse_after_braces(rest, column:, parts:, inside:)
    [character, ..rest] ->
      parse_braces(rest, column:, parts:, inside: [character, ..inside])
  }
}

/// The part of the text in the braces, then the parts after them.
fn parse_after_braces(
  rest: List(String),
  column column: Int,
  parts parts: List(Part),
  inside inside: List(String),
) -> Result(TextPattern, PatternFault) {
  use part <- try(parse_brace_text(concat(reverse(inside)), column))
  parse_parts(rest, column: column + 2 + length(inside), parts: [part, ..parts])
}

fn parse_brace_text(text: String, column: Int) -> Result(Part, PatternFault) {
  case text, contains(text, ",") {
    "", _ -> Error(EmptyBraces(column))
    "digits", _ -> Ok(Digits)
    "word", _ -> Ok(Word)
    _, True -> Ok(OneOf(map(split(text, ","), to_graphemes)))
    name, False -> Error(UnknownName(column:, name:))
  }
}

fn add_literal(parts: List(Part), character: String) -> List(Part) {
  case parts {
    [Literal(characters), ..rest] -> [
      Literal(append(characters, [character])),
      ..rest
    ]
    _ -> [Literal([character]), ..parts]
  }
}

/// Matches the parts on the characters. `failed` holds the counts of parts
/// and characters left of each state that did not match.
fn match_parts(
  search: Search,
  failed: Set(#(Int, Int)),
) -> #(Bool, Set(#(Int, Int))) {
  let state = #(search.part_count, search.character_count)
  case set.contains(failed, state) {
    True -> #(False, failed)
    False -> add_failure(match_first_part(search, failed), state)
  }
}

fn add_failure(
  outcome: #(Bool, Set(#(Int, Int))),
  state: #(Int, Int),
) -> #(Bool, Set(#(Int, Int))) {
  case outcome {
    #(True, _) -> outcome
    #(False, failed) -> #(False, insert(failed, state))
  }
}

fn match_first_part(
  search: Search,
  failed: Set(#(Int, Int)),
) -> #(Bool, Set(#(Int, Int))) {
  case search.parts {
    [] -> #(search.character_count == 0, failed)
    [part, ..rest] ->
      match_takes(
        get_takes(part, search),
        search: Search(..search, parts: rest, part_count: search.part_count - 1),
        failed: failed,
      )
  }
}

/// Tries the rest of the parts after each count of characters that the
/// first part can take.
fn match_takes(
  takes: List(Int),
  search search: Search,
  failed failed: Set(#(Int, Int)),
) -> #(Bool, Set(#(Int, Int))) {
  case takes {
    [] -> #(False, failed)
    [take, ..rest] ->
      match_next_take(
        match_parts(advance(search, take), failed),
        takes: rest,
        search: search,
      )
  }
}

fn match_next_take(
  outcome: #(Bool, Set(#(Int, Int))),
  takes takes: List(Int),
  search search: Search,
) -> #(Bool, Set(#(Int, Int))) {
  case outcome {
    #(True, _) -> outcome
    #(False, failed) -> match_takes(takes, search:, failed:)
  }
}

fn advance(search: Search, take: Int) -> Search {
  Search(
    ..search,
    characters: drop(search.characters, take),
    character_count: search.character_count - take,
  )
}

/// The counts of characters at the start of the text that a part matches.
fn get_takes(part: Part, search: Search) -> List(Int) {
  case part {
    Literal(literal) -> get_literal_takes(literal, search.characters)
    AnyText -> count_up(0, to: search.character_count)
    OneOf(options) -> flat_map(options, get_literal_takes(_, search.characters))
    Digits -> get_run_takes(search.characters, is_digit, count: 0)
    Word -> get_run_takes(search.characters, is_word_character, count: 0)
  }
}

fn get_literal_takes(
  literal: List(String),
  characters: List(String),
) -> List(Int) {
  case has_prefix_characters(characters, literal) {
    True -> [length(literal)]
    False -> []
  }
}

fn has_prefix_characters(
  characters: List(String),
  start: List(String),
) -> Bool {
  case start, characters {
    [], _ -> True
    [first, ..rest], [character, ..others] if first == character ->
      has_prefix_characters(others, rest)
    _, _ -> False
  }
}

/// Each count from 1 up to the length of the run of matching characters.
fn get_run_takes(
  characters: List(String),
  is_match: fn(String) -> Bool,
  count count: Int,
) -> List(Int) {
  case characters {
    [character, ..rest] ->
      find_more_takes(is_match(character), rest, is_match:, count: count + 1)
    [] -> []
  }
}

fn find_more_takes(
  matched: Bool,
  characters: List(String),
  is_match is_match: fn(String) -> Bool,
  count count: Int,
) -> List(Int) {
  case matched {
    True -> [count, ..get_run_takes(characters, is_match, count:)]
    False -> []
  }
}

fn is_digit(character: String) -> Bool {
  contains("0123456789", character) && character != ""
}

fn is_word_character(character: String) -> Bool {
  contains(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-",
    character,
  )
  && character != ""
}

/// The counts from `from` up to `to`, both in.
fn count_up(from: Int, to to: Int) -> List(Int) {
  case from > to {
    True -> []
    False -> [from, ..count_up(from + 1, to:)]
  }
}
