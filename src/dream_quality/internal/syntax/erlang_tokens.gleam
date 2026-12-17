//// The tokens of an Erlang file, as much as a rule needs: the words, the
//// marks and the end of each form. Comments are left out. A string, a
//// quoted atom and a character become one mark each, so that no text in
//// them looks like code.

import gleam/list.{reverse}
import gleam/order.{Gt}
import gleam/string.{compare, contains, to_graphemes}

/// One token of an Erlang file, with its line.
pub type Token {
  /// An atom, a variable, a keyword or a number, as `fun` or `Loop`.
  Word(text: String, line: Int)
  /// Any other sign, as `(` or `-`. A string, a quoted atom and a character
  /// are the mark `quoted`.
  Mark(text: String, line: Int)
  /// The `.` that ends a form.
  End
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
pub fn tokenize_erlang(source: String) -> List(Token) {
  read_tokens(to_graphemes(source), 1, [])
}

/// Splits the tokens into forms, at each `End`.
///
/// Returns the tokens of each form, in order, with no empty form.
pub fn get_form_starts(tokens: List(Token)) -> List(List(Token)) {
  split_forms(tokens, [], [])
}

fn split_forms(
  tokens: List(Token),
  form: List(Token),
  forms: List(List(Token)),
) -> List(List(Token)) {
  case tokens, form {
    [], [] -> reverse(forms)
    [], _ -> reverse([reverse(form), ..forms])
    [End, ..rest], [] -> split_forms(rest, [], forms)
    [End, ..rest], _ -> split_forms(rest, [], [reverse(form), ..forms])
    [token, ..rest], _ -> split_forms(rest, [token, ..form], forms)
  }
}

fn read_tokens(
  characters: List(String),
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case characters {
    [] -> reverse(tokens)
    ["\"", "\"", "\"", ..] -> reverse(tokens)
    ["~", ..] -> reverse(tokens)
    ["%", ..rest] -> skip_comment(rest, line, tokens)
    ["\"", ..rest] -> skip_quoted(rest, "\"", line, tokens)
    ["'", ..rest] -> skip_quoted(rest, "'", line, tokens)
    ["$", "\\", character, ..rest] ->
      read_tokens(rest, line + count_lines(character), [
        Mark("quoted", line),
        ..tokens
      ])
    ["$", character, ..rest] ->
      read_tokens(rest, line + count_lines(character), [
        Mark("quoted", line),
        ..tokens
      ])
    [".", ..rest] -> read_dot(rest, line, tokens)
    [character, ..rest] -> read_character(character, rest, line, tokens)
  }
}

/// A `.` ends a form when white space, a comment or the end of the file
/// follows. Otherwise it is a mark, as in `1.5` or `Order#order.id`.
fn read_dot(
  characters: List(String),
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case characters {
    [] -> reverse([End, ..tokens])
    [next, ..] -> read_dot_before(next, characters, line, tokens)
  }
}

fn read_dot_before(
  next: String,
  characters: List(String),
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case is_space(next) || next == "%" {
    True -> read_tokens(characters, line, [End, ..tokens])
    False -> read_tokens(characters, line, [Mark(".", line), ..tokens])
  }
}

fn read_character(
  character: String,
  rest: List(String),
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case is_word_character(character), is_space(character) {
    True, _ -> read_word(rest, character, line, tokens)
    False, True -> read_tokens(rest, line + count_lines(character), tokens)
    False, False -> read_tokens(rest, line, [Mark(character, line), ..tokens])
  }
}

fn read_word(
  characters: List(String),
  word: String,
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case characters {
    [character, ..rest] ->
      read_word_character(character, rest, word, line, tokens)
    [] -> reverse([Word(word, line), ..tokens])
  }
}

fn read_word_character(
  character: String,
  rest: List(String),
  word: String,
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case is_word_character(character) {
    True -> read_word(rest, word <> character, line, tokens)
    False ->
      read_tokens([character, ..rest], line, [Word(word, line), ..tokens])
  }
}

fn skip_comment(
  characters: List(String),
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case characters {
    [] -> reverse(tokens)
    ["\n", ..] | ["\r\n", ..] -> read_tokens(characters, line, tokens)
    [_, ..rest] -> skip_comment(rest, line, tokens)
  }
}

/// Skips a string or a quoted atom up to its closing quote. A backslash
/// escapes the next character.
fn skip_quoted(
  characters: List(String),
  quote: String,
  line: Int,
  tokens: List(Token),
) -> List(Token) {
  case characters {
    [] -> reverse(tokens)
    ["\\", character, ..rest] ->
      skip_quoted(rest, quote, line + count_lines(character), tokens)
    [character, ..rest] if character == quote ->
      read_tokens(rest, line, [Mark("quoted", line), ..tokens])
    [character, ..rest] ->
      skip_quoted(rest, quote, line + count_lines(character), tokens)
  }
}

fn count_lines(character: String) -> Int {
  case character {
    "\n" | "\r\n" -> 1
    _ -> 0
  }
}

fn is_space(character: String) -> Bool {
  contains(space_characters, character)
}

/// A letter, a digit, `_` or `@`, or a code point above 160, which is a
/// letter in an atom.
fn is_word_character(character: String) -> Bool {
  compare(character, "\u{A0}") == Gt || contains(word_characters, character)
}
