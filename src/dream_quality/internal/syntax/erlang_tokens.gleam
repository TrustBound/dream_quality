//// The tokens of an Erlang file, as much as a rule needs: the words, the
//// marks and the end of each form. Comments are left out. A string, a
//// quoted atom and a character become one mark each, so that no text in
//// them looks like code.

import dream_quality/internal/syntax/byte.{
  count_line_breaks, get_utf8_byte_count,
}
import gleam/list.{reverse}
import gleam/order.{Gt}
import gleam/string.{compare, contains, to_graphemes}

/// One token of an Erlang file, with its line. A word also has the byte
/// where it starts.
pub type Token {
  /// An atom, a variable, a keyword or a number, as `fun` or `Loop`.
  Word(text: String, line: Int, start: Int)
  /// Any other sign, as `(` or `-`. A string, a quoted atom and a character
  /// are the mark `quoted`.
  Mark(text: String, line: Int)
  /// The `.` that ends a form.
  End
}

/// What the reader has read so far: the line that it is on, the byte that
/// it is at, and the tokens in reverse.
type Reader {
  Reader(line: Int, offset: Int, tokens: List(Token))
}

/// The characters of an atom, a variable or a number. A code point above
/// 160 is a letter too, because an atom can have one.
const word_characters =
  "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@"

/// White space of Erlang: the code points up to the space, and 128 to 160.
/// A Windows line end is one grapheme, so it is here too.
const space_characters =
  "\r\n\u{0}\u{1}\u{2}\u{3}\u{4}\u{5}\u{6}\u{7}\u{8}\u{9}\u{A}\u{B}\u{C}\u{D}\u{E}\u{F}\u{10}\u{11}\u{12}\u{13}\u{14}\u{15}\u{16}\u{17}\u{18}\u{19}\u{1A}\u{1B}\u{1C}\u{1D}\u{1E}\u{1F}\u{20}\u{80}\u{81}\u{82}\u{83}\u{84}\u{85}\u{86}\u{87}\u{88}\u{89}\u{8A}\u{8B}\u{8C}\u{8D}\u{8E}\u{8F}\u{90}\u{91}\u{92}\u{93}\u{94}\u{95}\u{96}\u{97}\u{98}\u{99}\u{9A}\u{9B}\u{9C}\u{9D}\u{9E}\u{9F}\u{A0}"

/// Reads the tokens of an Erlang file.
///
/// Returns the tokens in order. At the first sigil, as `~"..."`, or
/// triple-quoted string, the tokens stop, because their text can hold any
/// character.
pub fn parse_erlang_tokens(source: String) -> List(Token) {
  parse_tokens(to_graphemes(source), Reader(line: 1, offset: 0, tokens: []))
}

/// Splits the tokens into forms, at each `End`.
///
/// Returns the tokens of each form, in order, with no empty form.
pub fn get_form_starts(tokens: List(Token)) -> List(List(Token)) {
  split_forms(tokens, [], forms: [])
}

fn split_forms(
  tokens: List(Token),
  form: List(Token),
  forms forms: List(List(Token)),
) -> List(List(Token)) {
  case tokens, form {
    [], [] -> reverse(forms)
    [], _ -> reverse([reverse(form), ..forms])
    [End, ..rest], [] -> split_forms(rest, [], forms:)
    [End, ..rest], _ -> split_forms(rest, [], forms: [reverse(form), ..forms])
    [token, ..rest], _ -> split_forms(rest, [token, ..form], forms:)
  }
}

fn parse_tokens(characters: List(String), reader: Reader) -> List(Token) {
  case characters {
    [] -> reverse(reader.tokens)
    ["\"", "\"", "\"", ..] -> reverse(reader.tokens)
    ["~", ..] -> reverse(reader.tokens)
    ["%", ..rest] -> parse_comment(rest, move(reader, "%"))
    ["\"", ..rest] -> parse_quoted(rest, move(reader, "\""), quote: "\"")
    ["'", ..rest] -> parse_quoted(rest, move(reader, "'"), quote: "'")
    ["$", "\\", character, ..rest] ->
      parse_tokens(rest, add_quoted(move(reader, "$\\"), character))
    ["$", character, ..rest] ->
      parse_tokens(rest, add_quoted(move(reader, "$"), character))
    [".", ..rest] -> parse_dot(rest, move(reader, "."))
    [character, ..rest] -> parse_character(rest, reader, character:)
  }
}

/// Adds the mark of a character, and moves on a line when the character is
/// a line end.
fn add_quoted(reader: Reader, character: String) -> Reader {
  move(add_token(reader, Mark("quoted", reader.line)), character)
}

fn add_token(reader: Reader, token: Token) -> Reader {
  Reader(..reader, tokens: [token, ..reader.tokens])
}

/// Moves the reader past the characters: to the next line at a line end,
/// and on by their bytes.
fn move(reader: Reader, characters: String) -> Reader {
  Reader(
    ..reader,
    line: reader.line + count_lines(characters),
    offset: reader.offset + get_utf8_byte_count(characters),
  )
}

/// A `.` ends a form when white space, a comment or the end of the file
/// follows. Otherwise it is a mark, as in `1.5` or `Order#order.id`.
fn parse_dot(characters: List(String), reader: Reader) -> List(Token) {
  case characters {
    [] -> reverse([End, ..reader.tokens])
    [next, ..] -> parse_dot_before(characters, reader, next:)
  }
}

fn parse_dot_before(
  characters: List(String),
  reader: Reader,
  next next: String,
) -> List(Token) {
  case is_end_after_dot(next) {
    True -> parse_tokens(characters, add_token(reader, End))
    False -> parse_tokens(characters, add_token(reader, Mark(".", reader.line)))
  }
}

/// Whether the character after a dot makes the dot the end of a form: a
/// space, or the start of a comment.
fn is_end_after_dot(next: String) -> Bool {
  is_space(next) || next == "%"
}

fn parse_character(
  rest: List(String),
  reader: Reader,
  character character: String,
) -> List(Token) {
  case is_space(character), is_word_character(character) {
    True, _ -> parse_tokens(rest, move(reader, character))
    False, True ->
      parse_word(
        rest,
        move(reader, character),
        word: Word(character, reader.line, reader.offset),
      )
    False, False ->
      parse_tokens(
        rest,
        move(add_token(reader, Mark(character, reader.line)), character),
      )
  }
}

fn parse_word(
  characters: List(String),
  reader: Reader,
  word word: Token,
) -> List(Token) {
  case characters {
    [character, ..rest] -> parse_word_character(rest, reader, word:, character:)
    [] -> reverse([word, ..reader.tokens])
  }
}

fn parse_word_character(
  rest: List(String),
  reader: Reader,
  word word: Token,
  character character: String,
) -> List(Token) {
  case is_word_character(character), word {
    True, Word(text, line, start) ->
      parse_word(
        rest,
        move(reader, character),
        word: Word(text <> character, line, start),
      )
    _, _ -> parse_tokens([character, ..rest], add_token(reader, word))
  }
}

fn parse_comment(characters: List(String), reader: Reader) -> List(Token) {
  case characters {
    [] -> reverse(reader.tokens)
    ["\n", ..] | ["\r\n", ..] -> parse_tokens(characters, reader)
    [character, ..rest] -> parse_comment(rest, move(reader, character))
  }
}

/// Skips a string or a quoted atom up to its closing quote. A backslash
/// escapes the next character.
fn parse_quoted(
  characters: List(String),
  reader: Reader,
  quote quote: String,
) -> List(Token) {
  case characters {
    [] -> reverse(reader.tokens)
    ["\\", character, ..rest] ->
      parse_quoted(rest, move(reader, "\\" <> character), quote:)
    [character, ..rest] if character == quote ->
      parse_tokens(
        rest,
        move(add_token(reader, Mark("quoted", reader.line)), character),
      )
    [character, ..rest] -> parse_quoted(rest, move(reader, character), quote:)
  }
}

fn count_lines(characters: String) -> Int {
  count_line_breaks(characters)
}

fn is_space(character: String) -> Bool {
  contains(space_characters, character)
}

/// A letter, a digit, `_` or `@`, or a code point above 160, which is a
/// letter in an atom.
fn is_word_character(character: String) -> Bool {
  compare(character, "\u{A0}") == Gt || contains(word_characters, character)
}
