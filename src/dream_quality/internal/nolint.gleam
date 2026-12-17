//// The nolint scanner: comment tokens in, exceptions out. glance discards
//// comments, but the lexer beneath it, glexer, does not, and its positions
//// are byte offsets, the same units as glance spans. So an exception
//// anchors to a line without a second coordinate system, and exceptions
//// inside strings never count, because the scanner works on tokens, not on
//// blind line search.
////
//// A directive covers one line of code. A comment on its own line covers
//// the next line that holds code, past blank lines, other comments and doc
//// comments: that is the place `gleam format` leaves alone. A comment after
//// code covers the line that it shares with the code.

import dream_quality/internal/byte
import gleam/int
import gleam/list
import gleam/string
import glexer
import glexer/token.{type Token, CommentDoc, CommentModule, CommentNormal, Space}

/// One parsed nolint directive: the rule it covers, the byte the
/// comment starts at, the line of code it covers, and the reason that must
/// accompany it.
pub type ExceptionComment {
  ExceptionComment(byte: Int, line: Int, rule: String, reason: String)
}

/// A wrong exception: an unknown rule name, a missing reason, or a
/// second exception of one rule for the same line. Each is a problem of
/// its own rule.
pub type CommentProblem {
  CommentProblem(
    byte: Int,
    line: Int,
    kind: CommentProblemKind,
    message: String,
  )
}

/// What is wrong with an exception. Each kind has a rule of its own, so a
/// report names one thing.
pub type CommentProblemKind {
  /// The exception names a rule that the run does not have.
  UnknownRule
  /// The exception has no reason after `--`.
  NoReason
  /// The exception repeats one for the same rule and line.
  Repeated
}

/// The scan result: the valid exceptions and the problems, in source
/// order.
pub type Scan {
  Scan(exceptions: List(ExceptionComment), problems: List(CommentProblem))
}

/// One normal comment: its text, the byte it starts at, and the line of
/// code that it covers.
type RawComment {
  RawComment(text: String, byte: Int, covered_line: Int)
}

/// Where the token walk is: the line the next token starts on, the byte the
/// line count has reached, and the last line that held code, 0 before any.
type Cursor {
  Cursor(line: Int, byte: Int, last_code_line: Int)
}

/// Scan the source's comment tokens for nolint directives. The known rule
/// names decide which directives are valid; anything else is a problem. One
/// comment can carry several directives: `// nolint:A -- x nolint:B -- y`
/// covers both rules, and a repeated rule in one comment is a duplicate.
pub fn parse_exceptions(source: String, known_rules: List(String)) -> Scan {
  let tokens = glexer.lex(glexer.new(source))
  let comments =
    get_comments(source, tokens, Cursor(line: 1, byte: 0, last_code_line: 0))
  parse_comments(comments, known_rules, Scan(exceptions: [], problems: []))
}

fn parse_comments(
  comments comments: List(RawComment),
  known_rules known_rules: List(String),
  scan scan: Scan,
) -> Scan {
  case comments {
    [] -> scan
    [comment, ..rest] ->
      parse_comments(
        rest,
        known_rules,
        parse_comment(comment, known_rules, scan),
      )
  }
}

/// The first segment is what precedes the first directive; the rest are the
/// directives. A comment with no directive drops to an empty list.
fn parse_comment(
  comment comment: RawComment,
  known_rules known_rules: List(String),
  scan scan: Scan,
) -> Scan {
  let segments = list.drop(string.split(comment.text, "nolint:"), 1)
  parse_segments(segments, comment, known_rules, scan)
}

fn parse_segments(
  segments segments: List(String),
  comment comment: RawComment,
  known_rules known_rules: List(String),
  scan scan: Scan,
) -> Scan {
  case segments {
    [] -> scan
    [segment, ..rest] ->
      parse_segments(
        rest,
        comment,
        known_rules,
        add_directive(scan, known_rules, segment, comment),
      )
  }
}

/// The normal comments in the source, each with the line of code that it
/// covers. Doc comments and module comments are not nolint sites; the
/// syntax is `//`.
fn get_comments(
  source source: String,
  tokens tokens: List(#(Token, glexer.Position)),
  cursor cursor: Cursor,
) -> List(RawComment) {
  case tokens {
    [] -> []
    [#(token, glexer.Position(byte_offset:)), ..rest] -> {
      let here = set_cursor(source, cursor, byte_offset)
      add_token(source, token, byte_offset, rest, here)
    }
  }
}

fn add_token(
  source source: String,
  token token: Token,
  byte_offset byte_offset: Int,
  rest rest: List(#(Token, glexer.Position)),
  cursor cursor: Cursor,
) -> List(RawComment) {
  case token {
    CommentNormal(text) -> [
      RawComment(
        text: text,
        byte: byte_offset,
        covered_line: get_covered_line(source, rest, cursor),
      ),
      ..get_comments(source, rest, cursor)
    ]
    _ ->
      get_comments(source, rest, set_cursor_after_token(source, token, cursor))
  }
}

/// A comment after code covers its own line. A comment on its own line
/// covers the next line with code, or its own line when no code follows.
fn get_covered_line(
  source source: String,
  rest rest: List(#(Token, glexer.Position)),
  cursor cursor: Cursor,
) -> Int {
  case cursor.last_code_line == cursor.line {
    True -> cursor.line
    False -> get_next_code_line(source, rest, cursor, cursor.line)
  }
}

fn get_next_code_line(
  source source: String,
  tokens tokens: List(#(Token, glexer.Position)),
  cursor cursor: Cursor,
  fallback fallback: Int,
) -> Int {
  case tokens {
    [] -> fallback
    [#(token, glexer.Position(byte_offset:)), ..rest] ->
      get_code_line_or_next(
        source,
        token,
        rest,
        set_cursor(source, cursor, byte_offset),
        fallback,
      )
  }
}

fn get_code_line_or_next(
  source source: String,
  token token: Token,
  rest rest: List(#(Token, glexer.Position)),
  cursor cursor: Cursor,
  fallback fallback: Int,
) -> Int {
  case is_code(token) {
    True -> cursor.line
    False -> get_next_code_line(source, rest, cursor, fallback)
  }
}

/// The cursor moved to a token's first byte: the line count grows by the
/// newlines between the last position and the token.
fn set_cursor(
  source source: String,
  cursor cursor: Cursor,
  byte_offset byte_offset: Int,
) -> Cursor {
  let between =
    byte.get_utf8_slice(source, cursor.byte, byte_offset - cursor.byte)
  Cursor(
    ..cursor,
    line: cursor.line + get_newline_count(between),
    byte: byte_offset,
  )
}

/// The cursor after a token that is not a comment. A token of code marks the
/// line it ends on as a line with code, so a comment after a string of
/// several lines trails code.
fn set_cursor_after_token(
  source source: String,
  token token: Token,
  cursor cursor: Cursor,
) -> Cursor {
  let after = cursor.byte + byte.get_utf8_byte_count(token.to_source(token))
  let moved = set_cursor(source, cursor, after)
  case is_code(token) {
    True -> Cursor(..moved, last_code_line: moved.line)
    False -> moved
  }
}

fn get_newline_count(text: String) -> Int {
  list.length(string.split(text, "\n")) - 1
}

/// Whitespace and comments of every kind are not code.
fn is_code(token: Token) -> Bool {
  case token {
    Space(_) | CommentNormal(_) | CommentDoc(_) | CommentModule(_) -> False
    _ -> True
  }
}

fn add_directive(
  scan scan: Scan,
  known_rules known_rules: List(String),
  segment segment: String,
  comment comment: RawComment,
) -> Scan {
  let #(rule, reason) = parse_reason(segment)
  case list.contains(known_rules, rule) {
    False ->
      add_problem(
        scan,
        CommentProblem(
          byte: comment.byte,
          line: comment.covered_line,
          kind: UnknownRule,
          message: "this exception names "
            <> rule
            <> ", which is not a rule of the run: correct the name, or remove the exception",
        ),
      )
    True -> add_reasoned_directive(scan, comment, rule, reason)
  }
}

fn add_reasoned_directive(
  scan scan: Scan,
  comment comment: RawComment,
  rule rule: String,
  reason reason: String,
) -> Scan {
  case reason {
    "" ->
      add_problem(
        scan,
        CommentProblem(
          byte: comment.byte,
          line: comment.covered_line,
          kind: NoReason,
          message: "this exception for "
            <> rule
            <> " has no reason: write why after --, such as // nolint:"
            <> rule
            <> " -- the reason",
        ),
      )
    _ ->
      add_exception(
        scan,
        ExceptionComment(
          byte: comment.byte,
          line: comment.covered_line,
          rule: rule,
          reason: reason,
        ),
      )
  }
}

fn add_exception(scan: Scan, exception: ExceptionComment) -> Scan {
  case has_exception(scan.exceptions, exception) {
    True ->
      add_problem(
        scan,
        CommentProblem(
          byte: exception.byte,
          line: exception.line,
          kind: Repeated,
          message: "this exception repeats one for "
            <> exception.rule
            <> " on line "
            <> int.to_string(exception.line)
            <> ": remove one of them",
        ),
      )
    False ->
      Scan(
        exceptions: list.append(scan.exceptions, [exception]),
        problems: scan.problems,
      )
  }
}

/// An exception for the same rule and the same covered line is already
/// there.
fn has_exception(
  exceptions: List(ExceptionComment),
  exception: ExceptionComment,
) -> Bool {
  case exceptions {
    [] -> False
    [first, ..rest] ->
      { first.line == exception.line && first.rule == exception.rule }
      || has_exception(rest, exception)
  }
}

fn add_problem(scan: Scan, problem: CommentProblem) -> Scan {
  Scan(
    exceptions: scan.exceptions,
    problems: list.append(scan.problems, [problem]),
  )
}

/// The directive body splits at the first `--`: the rule before it, the
/// reason after. No `--` means no reason, which is a problem, not a rule
/// named the whole rest.
fn parse_reason(segment: String) -> #(String, String) {
  case string.split_once(segment, "--") {
    Ok(#(rule_part, reason_part)) -> #(
      string.trim(rule_part),
      string.trim(reason_part),
    )
    Error(Nil) -> #(string.trim(segment), "")
  }
}
