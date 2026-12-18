//// The nolint scanner: comment tokens in, exceptions out. glance discards
//// comments, but the lexer beneath it, glexer, does not, and its positions
//// are byte offsets, the same units as glance spans. So an exception
//// anchors to a line without a second coordinate system, and exceptions
//// inside strings never count, because the scanner works on tokens, not on
//// blind line search.
////
//// An exception has one of three levels. `nolint:` covers one line of code,
//// `nolint-definition:` covers one function, type or constant, and
//// `nolint-file:` covers the whole file. A comment on its own line covers
//// the next line that holds code, past blank lines, other comments and doc
//// comments: that is the place `gleam format` leaves alone. A comment after
//// code covers the line that it shares with the code. A definition
//// exception covers the definition that starts on that line, or after the
//// attributes that start on it.

import dream_quality/internal/syntax/byte.{get_utf8_byte_count, get_utf8_slice}
import gleam/int.{compare, to_string}
import gleam/list.{
  append, contains, drop, filter, find, first, length, reverse, sort,
}
import gleam/order.{type Order}
import gleam/string.{split, split_once, trim}
import glexer.{type Position, Position, lex, new}
import glexer/token.{type Token, CommentDoc, CommentModule, CommentNormal, Space}

/// How much of the file an exception covers.
pub type ExceptionLevel {
  /// `nolint:`: one line of code.
  OneLine
  /// `nolint-definition:`: one function, type or constant.
  OneDefinition
  /// `nolint-file:`: the whole file.
  OneFile
}

/// One parsed nolint directive: the rule it covers, the byte the comment
/// starts at, its level, the first and the last line that it covers, and
/// the reason that must accompany it.
pub type ExceptionComment {
  ExceptionComment(
    byte: Int,
    level: ExceptionLevel,
    first_line: Int,
    last_line: Int,
    rule: String,
    reason: String,
  )
}

/// The lines of one top-level definition of the module. A function, a type
/// and a constant can have a definition exception. An import cannot.
pub type DefinitionLines {
  DefinitionLines(first_line: Int, last_line: Int, coverable: Bool)
}

/// A wrong exception: an unknown rule name, a missing reason, a second
/// exception of one rule for the same lines, or a definition exception with
/// no definition. Each is a problem of its own rule.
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
  /// The exception covers a line that another exception of the same rule
  /// already covers.
  Repeated
  /// A definition exception that is not before a function, type or
  /// constant, so it covers nothing.
  NoDefinition
}

/// The scan result: the valid exceptions and the problems, in source
/// order.
pub type Scan {
  Scan(exceptions: List(ExceptionComment), problems: List(CommentProblem))
}

/// What the scan knows about the file: the rule names of the run, the
/// definitions of the module or the sections of a Markdown file, the
/// number of its lines, and how its comments are written.
pub type ScanFile {
  ScanFile(
    known_rules: List(String),
    strict_rules: List(String),
    definitions: List(DefinitionLines),
    line_count: Int,
    syntax: CommentSyntax,
  )
}

/// How the comments of a file are written, which says the words of its
/// exceptions and how a message shows one.
pub type CommentSyntax {
  /// `// nolint:`, `// nolint-definition:` and `// nolint-file:`.
  GleamComments
  /// `<!-- nolint: -->`, `<!-- nolint-section: -->` and
  /// `<!-- nolint-file: -->`.
  MarkdownComments
  /// `# nolint:` and `# nolint-file:`, in TOML, YAML, shell, a Makefile
  /// and a Dockerfile.
  HashComments
  /// `Nolint: Rule -- reason`, a line of a commit message or a pull
  /// request. It covers the whole message.
  MessageTrailers
}

/// One comment of a file: its text, the byte it starts at, the line that
/// it covers, and the first line of the part that it covers. In Gleam the
/// part starts on the covered line. In Markdown it is the heading above
/// the comment, or 0 when no heading is above it.
pub type RawComment {
  RawComment(text: String, byte: Int, covered_line: Int, part_line: Int)
}

/// One directive of a comment: its level and the text after its `:`.
type Directive {
  Directive(level: ExceptionLevel, body: String)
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
pub fn parse_exceptions(source: String, file: ScanFile) -> Scan {
  let tokens = lex(new(source))
  get_comments(source, tokens, Cursor(line: 1, byte: 0, last_code_line: 0))
  |> parse_comment_list(file)
}

/// Scan the comments of any file for nolint directives, as
/// `parse_exceptions` does for the comments of a Gleam module.
pub fn parse_comment_list(comments: List(RawComment), file: ScanFile) -> Scan {
  parse_comments(comments, Scan(exceptions: [], problems: []), file)
}

fn parse_comments(
  comments: List(RawComment),
  scan scan: Scan,
  file file: ScanFile,
) -> Scan {
  case comments {
    [] -> scan
    [comment, ..rest] ->
      parse_comments(rest, parse_comment(scan, comment, file), file)
  }
}

/// The text before the first `nolint` is not a directive. A later word
/// `nolint` with no directive after it stays in the reason before it.
fn parse_comment(
  scan: Scan,
  comment comment: RawComment,
  file file: ScanFile,
) -> Scan {
  split(comment.text, "nolint")
  |> drop(1)
  |> add_segments(syntax: file.syntax, directives: [])
  |> add_directives(scan, comment, file)
}

fn add_directives(
  directives: List(Directive),
  scan scan: Scan,
  comment comment: RawComment,
  file file: ScanFile,
) -> Scan {
  case directives {
    [] -> scan
    [directive, ..rest] ->
      add_directives(
        rest,
        add_directive(scan, directive, comment, file),
        comment,
        file,
      )
  }
}

fn add_segments(
  segments: List(String),
  syntax syntax: CommentSyntax,
  directives directives: List(Directive),
) -> List(Directive) {
  case segments {
    [] -> reverse(directives)
    [segment, ..rest] ->
      add_segments(
        rest,
        syntax:,
        directives: add_segment(directives, segment:, syntax:),
      )
  }
}

fn add_segment(
  directives: List(Directive),
  segment segment: String,
  syntax syntax: CommentSyntax,
) -> List(Directive) {
  case get_directive(segment, syntax), directives {
    Ok(directive), _ -> [directive, ..directives]
    Error(Nil), [last, ..rest] -> [
      Directive(..last, body: last.body <> "nolint" <> segment),
      ..rest
    ]
    Error(Nil), [] -> []
  }
}

/// The level of a segment after the word `nolint`, from the text that
/// follows the word. A Gleam module has definitions, a Markdown file has
/// sections, and the other files have neither.
fn get_directive(
  segment: String,
  syntax: CommentSyntax,
) -> Result(Directive, Nil) {
  case segment, syntax {
    ":" <> body, _ -> Ok(Directive(level: OneLine, body:))
    "-definition:" <> body, GleamComments ->
      Ok(Directive(level: OneDefinition, body:))
    "-section:" <> body, MarkdownComments ->
      Ok(Directive(level: OneDefinition, body:))
    "-file:" <> body, _ -> Ok(Directive(level: OneFile, body:))
    _, _ -> Error(Nil)
  }
}

/// The normal comments in the source, each with the line of code that it
/// covers. Doc comments and module comments are not nolint sites; the
/// syntax is `//`.
fn get_comments(
  source source: String,
  tokens tokens: List(#(Token, Position)),
  cursor cursor: Cursor,
) -> List(RawComment) {
  case tokens {
    [] -> []
    [#(token, Position(byte_offset:)), ..rest] -> {
      let here = set_cursor(source, cursor, byte_offset)
      add_token(source, token, byte_offset, rest, here)
    }
  }
}

fn add_token(
  source source: String,
  token token: Token,
  byte_offset byte_offset: Int,
  rest rest: List(#(Token, Position)),
  cursor cursor: Cursor,
) -> List(RawComment) {
  case token {
    CommentNormal(text) -> {
      let covered_line = get_covered_line(source, rest, cursor)
      [
        RawComment(
          text: text,
          byte: byte_offset,
          covered_line:,
          part_line: covered_line,
        ),
        ..get_comments(source, rest, cursor)
      ]
    }
    _ ->
      get_comments(source, rest, set_cursor_after_token(source, token, cursor))
  }
}

/// A comment after code covers its own line. A comment on its own line
/// covers the next line with code, or its own line when no code follows.
fn get_covered_line(
  source source: String,
  rest rest: List(#(Token, Position)),
  cursor cursor: Cursor,
) -> Int {
  case cursor.last_code_line == cursor.line {
    True -> cursor.line
    False -> get_next_code_line(source, rest, cursor, cursor.line)
  }
}

fn get_next_code_line(
  source source: String,
  tokens tokens: List(#(Token, Position)),
  cursor cursor: Cursor,
  fallback fallback: Int,
) -> Int {
  case tokens {
    [] -> fallback
    [#(token, Position(byte_offset:)), ..rest] ->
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
  rest rest: List(#(Token, Position)),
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
  let between = get_utf8_slice(source, cursor.byte, byte_offset - cursor.byte)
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
  let after = cursor.byte + get_utf8_byte_count(token.to_source(token))
  let moved = set_cursor(source, cursor, after)
  case is_code(token) {
    True -> Cursor(..moved, last_code_line: moved.line)
    False -> moved
  }
}

fn get_newline_count(text: String) -> Int {
  length(split(text, "\n")) - 1
}

/// Whitespace and comments of every kind are not code.
fn is_code(token: Token) -> Bool {
  case token {
    Space(_) | CommentNormal(_) | CommentDoc(_) | CommentModule(_) -> False
    _ -> True
  }
}

fn add_directive(
  scan: Scan,
  directive directive: Directive,
  comment comment: RawComment,
  file file: ScanFile,
) -> Scan {
  let #(rule, reason) = parse_reason(directive.body)
  case contains(file.known_rules, rule) {
    False -> add_problem(scan, comment, UnknownRule, get_unknown_message(rule))
    True -> add_reasoned_directive(scan, directive, comment, rule, reason, file)
  }
}

fn get_unknown_message(rule: String) -> String {
  "this exception names "
  <> rule
  <> ", which is not a rule of the run: correct the name, or remove the exception"
}

fn add_reasoned_directive(
  scan: Scan,
  directive directive: Directive,
  comment comment: RawComment,
  rule rule: String,
  reason reason: String,
  file file: ScanFile,
) -> Scan {
  case reason {
    "" ->
      add_problem(
        scan,
        comment,
        NoReason,
        get_no_reason_message(rule, level: directive.level, syntax: file.syntax),
      )
    _ -> add_placed_directive(scan, directive, comment, rule, reason, file)
  }
}

fn get_no_reason_message(
  rule: String,
  level level: ExceptionLevel,
  syntax syntax: CommentSyntax,
) -> String {
  "this exception for "
  <> rule
  <> " has no reason: write why after --, such as "
  <> get_comment_example(get_directive_word(level, syntax) <> rule, syntax)
}

fn get_comment_example(directive: String, syntax: CommentSyntax) -> String {
  case syntax {
    GleamComments -> "// " <> directive <> " -- the reason"
    MarkdownComments -> "<!-- " <> directive <> " -- the reason -->"
    HashComments -> "# " <> directive <> " -- the reason"
    MessageTrailers -> directive <> " -- the reason"
  }
}

fn get_directive_word(level: ExceptionLevel, syntax: CommentSyntax) -> String {
  case level, syntax {
    _, MessageTrailers -> "Nolint: "
    OneLine, _ -> "nolint:"
    OneDefinition, MarkdownComments -> "nolint-section:"
    OneDefinition, _ -> "nolint-definition:"
    OneFile, _ -> "nolint-file:"
  }
}

fn add_placed_directive(
  scan: Scan,
  directive directive: Directive,
  comment comment: RawComment,
  rule rule: String,
  reason reason: String,
  file file: ScanFile,
) -> Scan {
  case get_covered_lines(directive.level, comment:, file:) {
    Ok(#(first_line, last_line)) ->
      add_exception(
        scan,
        ExceptionComment(
          byte: comment.byte,
          level: directive.level,
          first_line:,
          last_line:,
          rule:,
          reason:,
        ),
        strict_rules: file.strict_rules,
      )
    Error(Nil) ->
      add_problem(
        scan,
        comment,
        NoDefinition,
        get_no_definition_message(rule, file.syntax),
      )
  }
}

fn get_no_definition_message(rule: String, syntax: CommentSyntax) -> String {
  case syntax {
    MarkdownComments ->
      "this exception for "
      <> rule
      <> " is not under a heading, so it covers nothing: put it under the heading of its section, or use nolint: for one line"
    _ ->
      "this exception for "
      <> rule
      <> " is not before a function, type or constant, so it covers nothing: put it on the line before the definition, or use nolint: for one line"
  }
}

/// The first and the last line that an exception of this level covers.
fn get_covered_lines(
  level: ExceptionLevel,
  comment comment: RawComment,
  file file: ScanFile,
) -> Result(#(Int, Int), Nil) {
  case level {
    OneLine -> Ok(#(comment.covered_line, comment.covered_line))
    OneDefinition -> get_part_lines(file.definitions, comment.part_line)
    OneFile -> Ok(#(1, file.line_count))
  }
}

/// A part line of 0 is a Markdown comment with no heading above it, so it
/// is in no section.
fn get_part_lines(
  definitions: List(DefinitionLines),
  line: Int,
) -> Result(#(Int, Int), Nil) {
  case line {
    0 -> Error(Nil)
    _ -> get_definition_lines(definitions, line)
  }
}

/// The definition that starts on the line, or the first one after it when
/// the line is not inside a definition. Only attributes are between
/// top-level definitions, so a definition that starts later is the one that
/// the attributes on the line belong to.
fn get_definition_lines(
  definitions: List(DefinitionLines),
  line: Int,
) -> Result(#(Int, Int), Nil) {
  case find(definitions, is_inside(_, line)) {
    Ok(definition) -> get_started_lines(definition, line)
    Error(Nil) -> get_next_lines(definitions, line)
  }
}

fn is_inside(definition: DefinitionLines, line: Int) -> Bool {
  definition.first_line <= line && line <= definition.last_line
}

fn get_started_lines(
  definition: DefinitionLines,
  line: Int,
) -> Result(#(Int, Int), Nil) {
  case definition.first_line == line {
    True -> get_coverable_lines(definition)
    False -> Error(Nil)
  }
}

fn get_next_lines(
  definitions: List(DefinitionLines),
  line: Int,
) -> Result(#(Int, Int), Nil) {
  definitions
  |> filter(is_after(_, line))
  |> sort(compare_first_lines)
  |> first
  |> result_try(get_coverable_lines)
}

fn is_after(definition: DefinitionLines, line: Int) -> Bool {
  definition.first_line > line
}

fn compare_first_lines(a: DefinitionLines, b: DefinitionLines) -> Order {
  compare(a.first_line, b.first_line)
}

fn result_try(
  found: Result(DefinitionLines, Nil),
  next: fn(DefinitionLines) -> Result(#(Int, Int), Nil),
) -> Result(#(Int, Int), Nil) {
  case found {
    Ok(definition) -> next(definition)
    Error(Nil) -> Error(Nil)
  }
}

fn get_coverable_lines(
  definition: DefinitionLines,
) -> Result(#(Int, Int), Nil) {
  case definition.coverable {
    True -> Ok(#(definition.first_line, definition.last_line))
    False -> Error(Nil)
  }
}

/// A comment for a rule that allows no exception covers nothing, so it
/// repeats nothing: each one stays, and the rule reports each one.
fn add_exception(
  scan: Scan,
  exception: ExceptionComment,
  strict_rules strict_rules: List(String),
) -> Scan {
  case contains(strict_rules, exception.rule) {
    True -> Scan(..scan, exceptions: append(scan.exceptions, [exception]))
    False -> add_allowed_exception(scan, exception)
  }
}

fn add_allowed_exception(scan: Scan, exception: ExceptionComment) -> Scan {
  case find(scan.exceptions, is_overlapping(_, exception)) {
    Ok(earlier) ->
      Scan(
        ..scan,
        problems: append(scan.problems, [
          CommentProblem(
            byte: exception.byte,
            line: exception.first_line,
            kind: Repeated,
            message: "this exception repeats one for "
              <> exception.rule
              <> " on line "
              <> to_string(earlier.first_line)
              <> ": remove one of them",
          ),
        ]),
      )
    Error(Nil) -> Scan(..scan, exceptions: append(scan.exceptions, [exception]))
  }
}

/// An exception for the same rule already covers one of the lines.
fn is_overlapping(
  earlier: ExceptionComment,
  exception: ExceptionComment,
) -> Bool {
  earlier.rule == exception.rule && is_sharing_a_line(earlier, exception)
}

fn is_sharing_a_line(
  earlier: ExceptionComment,
  exception: ExceptionComment,
) -> Bool {
  earlier.first_line <= exception.last_line
  && exception.first_line <= earlier.last_line
}

fn add_problem(
  scan: Scan,
  comment comment: RawComment,
  kind kind: CommentProblemKind,
  message message: String,
) -> Scan {
  Scan(
    ..scan,
    problems: append(scan.problems, [
      CommentProblem(
        byte: comment.byte,
        line: comment.covered_line,
        kind:,
        message:,
      ),
    ]),
  )
}

/// The directive body splits at the first `--`: the rule before it, the
/// reason after. No `--` means no reason, which is a problem, not a rule
/// named the whole rest.
fn parse_reason(segment: String) -> #(String, String) {
  case split_once(segment, "--") {
    Ok(#(rule_part, reason_part)) -> #(trim(rule_part), trim(reason_part))
    Error(Nil) -> #(trim(segment), "")
  }
}
