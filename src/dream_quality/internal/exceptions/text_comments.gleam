//// The exceptions of a text file. A Markdown file has HTML comments that
//// start a line, outside a fence. TOML, YAML, shell, a `Makefile` and a
//// `Dockerfile` have lines that start with `#`: a `#` later in a line can
//// be in a string, so it never counts. In TOML, a line that starts inside
//// a multi-line string is text of the string. The other files have no comment
//// that the tool knows, and get their exceptions in the standards.
////
//// A comment covers the next line that is not blank and not a comment. A
//// Markdown section exception covers the section of the heading above it,
//// down to the next heading of the same level or a higher one.

import dream_quality/internal/exceptions/nolint.{
  type CommentSyntax, type DefinitionLines, type RawComment, type Scan,
  DefinitionLines, HashComments, MarkdownComments, RawComment, Scan, ScanFile,
  parse_comment_list,
}
import dream_quality/internal/syntax/byte.{get_utf8_byte_count}
import dream_quality/internal/syntax/toml_strings.{get_string_lines}
import dream_quality/markdown.{type Block, Comment, Heading, parse_markdown}
import gleam/list.{any, contains, drop, filter_map, find, first, length, reverse}
import gleam/result.{map, unwrap}
import gleam/string.{ends_with, split, starts_with, trim}

/// The endings of the paths of the files whose comments start with `#`.
const hash_endings = [".toml", ".yml", ".yaml", ".sh"]

/// The names of the files whose comments start with `#`.
const hash_names = ["Makefile", "Dockerfile"]

/// One line of a file: its text, its number from 1, its first byte, and
/// whether it starts inside a multi-line string.
type SourceLine {
  SourceLine(text: String, number: Int, byte: Int, in_string: Bool)
}

/// Scans a text file for its exceptions, by the kind of the file.
pub fn parse_text_exceptions(
  source: String,
  path path: String,
  known_rules known_rules: List(String),
  strict_rules strict_rules: List(String),
) -> Scan {
  case get_syntax(path) {
    Ok(MarkdownComments) ->
      parse_markdown_exceptions(source, known_rules, strict_rules:)
    Ok(_) ->
      parse_hash_exceptions(
        source,
        known_rules,
        strict_rules:,
        string_lines: get_toml_string_lines(path, source),
      )
    Error(Nil) -> Scan(exceptions: [], problems: [])
  }
}

fn get_syntax(path: String) -> Result(CommentSyntax, Nil) {
  case ends_with(path, ".md"), is_hash_file(path) {
    True, _ -> Ok(MarkdownComments)
    False, True -> Ok(HashComments)
    False, False -> Error(Nil)
  }
}

fn get_toml_string_lines(path: String, source: String) -> List(Int) {
  case ends_with(path, ".toml") {
    True -> get_string_lines(source)
    False -> []
  }
}

fn is_hash_file(path: String) -> Bool {
  any(hash_endings, ends_with(path, _))
  || contains(hash_names, get_base_name(path))
}

fn get_base_name(path: String) -> String {
  path
  |> split("/")
  |> reverse
  |> first
  |> unwrap(path)
}

fn parse_markdown_exceptions(
  source: String,
  known_rules: List(String),
  strict_rules strict_rules: List(String),
) -> Scan {
  let lines = create_source_lines(split(source, "\n"), number: 1, byte: 0)
  let blocks = parse_markdown(source)
  parse_comment_list(
    get_markdown_comments(blocks, lines:, heading: 0),
    ScanFile(
      known_rules:,
      strict_rules:,
      definitions: get_sections(blocks, line_count: length(lines)),
      line_count: length(lines),
      syntax: MarkdownComments,
    ),
  )
}

fn parse_hash_exceptions(
  source: String,
  known_rules: List(String),
  strict_rules strict_rules: List(String),
  string_lines string_lines: List(Int),
) -> Scan {
  let lines =
    create_source_lines(split(source, "\n"), number: 1, byte: 0)
    |> list.map(mark_string_line(_, string_lines))
  parse_comment_list(
    get_hash_comments(lines),
    ScanFile(
      known_rules:,
      strict_rules:,
      definitions: [],
      line_count: length(lines),
      syntax: HashComments,
    ),
  )
}

fn mark_string_line(line: SourceLine, string_lines: List(Int)) -> SourceLine {
  SourceLine(..line, in_string: contains(string_lines, line.number))
}

fn create_source_lines(
  texts: List(String),
  number number: Int,
  byte byte: Int,
) -> List(SourceLine) {
  case texts {
    [] -> []
    [text, ..rest] -> [
      SourceLine(text:, number:, byte:, in_string: False),
      ..create_source_lines(
        rest,
        number: number + 1,
        byte: byte + get_utf8_byte_count(text) + 1,
      )
    ]
  }
}

/// The comments of a Markdown file, each with the line of the heading
/// above it.
fn get_markdown_comments(
  blocks: List(Block),
  lines lines: List(SourceLine),
  heading heading: Int,
) -> List(RawComment) {
  case blocks {
    [] -> []
    [Heading(line:, ..), ..rest] ->
      get_markdown_comments(rest, lines:, heading: line)
    [Comment(text:, line:, ..), ..rest] ->
      add_markdown_comment(text, line:, rest:, lines:, heading:)
    [_, ..rest] -> get_markdown_comments(rest, lines:, heading:)
  }
}

fn add_markdown_comment(
  text: String,
  line line: Int,
  rest rest: List(Block),
  lines lines: List(SourceLine),
  heading heading: Int,
) -> List(RawComment) {
  [
    RawComment(
      text:,
      byte: get_line_byte(lines, line),
      covered_line: get_next_block_line(rest, own: line),
      part_line: heading,
    ),
    ..get_markdown_comments(rest, lines:, heading:)
  ]
}

fn get_line_byte(lines: List(SourceLine), number: Int) -> Int {
  lines
  |> drop(number - 1)
  |> first
  |> map(get_byte)
  |> unwrap(0)
}

fn get_byte(line: SourceLine) -> Int {
  line.byte
}

/// The line of the next block that is not a comment, or the line of the
/// comment itself when no such block follows.
fn get_next_block_line(blocks: List(Block), own own: Int) -> Int {
  case blocks {
    [Comment(..), ..rest] -> get_next_block_line(rest, own:)
    [block, ..] -> block.line
    [] -> own
  }
}

/// Each section of the file: from its heading to the line before the next
/// heading of the same level or a higher one. The last section starts
/// first, so the section of a heading is the first one that holds it.
fn get_sections(
  blocks: List(Block),
  line_count line_count: Int,
) -> List(DefinitionLines) {
  blocks
  |> filter_map(get_heading)
  |> create_sections(line_count:)
  |> reverse
}

fn get_heading(block: Block) -> Result(#(Int, Int), Nil) {
  case block {
    Heading(level:, line:, ..) -> Ok(#(level, line))
    _ -> Error(Nil)
  }
}

fn create_sections(
  headings: List(#(Int, Int)),
  line_count line_count: Int,
) -> List(DefinitionLines) {
  case headings {
    [] -> []
    [#(level, line), ..rest] -> [
      DefinitionLines(
        first_line: line,
        last_line: get_section_end(rest, level:, line_count:),
        coverable: True,
      ),
      ..create_sections(rest, line_count:)
    ]
  }
}

fn get_section_end(
  headings: List(#(Int, Int)),
  level level: Int,
  line_count line_count: Int,
) -> Int {
  headings
  |> find(is_section_end(_, level))
  |> map(get_line_before)
  |> unwrap(line_count)
}

fn is_section_end(heading: #(Int, Int), level: Int) -> Bool {
  heading.0 <= level
}

fn get_line_before(heading: #(Int, Int)) -> Int {
  heading.1 - 1
}

/// The lines that start with `#`. A `#` after a space or a tab does not
/// count.
fn get_hash_comments(lines: List(SourceLine)) -> List(RawComment) {
  case lines {
    [] -> []
    [line, ..rest] -> add_hash_comment(line, rest)
  }
}

fn add_hash_comment(
  line: SourceLine,
  rest: List(SourceLine),
) -> List(RawComment) {
  case line.text, line.in_string {
    "#" <> text, False -> [
      RawComment(
        text:,
        byte: line.byte,
        covered_line: get_next_hash_line(rest, own: line.number),
        part_line: 0,
      ),
      ..get_hash_comments(rest)
    ]
    _, _ -> get_hash_comments(rest)
  }
}

fn get_next_hash_line(lines: List(SourceLine), own own: Int) -> Int {
  lines
  |> find(is_hash_code_line)
  |> map(get_number)
  |> unwrap(own)
}

fn is_hash_code_line(line: SourceLine) -> Bool {
  trim(line.text) != "" && !starts_with(line.text, "#")
}

fn get_number(line: SourceLine) -> Int {
  line.number
}
