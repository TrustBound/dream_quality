//// The proof for a safe fix of a file that is not a Gleam module. The
//// proof of the same compiled code does not see such a file, so the tool
//// must know by the kind of the file that the fix cannot change the
//// package. It knows this for Markdown outside its code, and for no other
//// kind of file.

import dream_quality/markdown.{
  type Block, Comment, Fence, OtherBlock, parse_markdown,
}
import gleam/list.{drop, filter_map, last, sort, take}
import gleam/result.{unwrap}
import gleam/string.{compare, ends_with, join, split}

/// Why a safe fix of a text file is refused.
pub type TextRefusal {
  /// `gleam.toml` or `manifest.toml`: they set how the package builds.
  BuildFile
  /// A fence, indented code, an HTML block or a comment of the Markdown
  /// changed. Code in a fence can be a tested snippet, and an HTML block
  /// can change the page.
  CodeChanged
  /// A file of a kind that the tool cannot prove a fix of.
  UnknownKind
}

/// Gleam modules have their own proofs.
pub fn is_module_path(path: String) -> Bool {
  ends_with(path, ".gleam")
}

/// A safe fix that changed `path` from `before` to `after` keeps the
/// package the same.
pub fn validate_text(
  path: String,
  before before: String,
  after after: String,
) -> Result(Nil, TextRefusal) {
  case is_build_file(path), ends_with(path, ".md") {
    True, _ -> Error(BuildFile)
    False, True -> validate_markdown(before, after)
    False, False -> Error(UnknownKind)
  }
}

/// The message for a person.
pub fn format_text_refusal(path: String, refusal: TextRefusal) -> String {
  case refusal {
    BuildFile ->
      "a safe fix changes "
      <> path
      <> ", which sets how the package builds, so the fix must be unsafe"
    CodeChanged ->
      "a safe fix changes code, HTML or a comment in "
      <> path
      <> ". A safe fix of Markdown changes only the text outside them"
    UnknownKind ->
      "a safe fix changes "
      <> path
      <> ". The tool can prove a safe fix of a Gleam module or of Markdown only, so the fix must be unsafe"
  }
}

fn is_build_file(path: String) -> Bool {
  let name = last(split(path, "/")) |> unwrap(path)
  name == "gleam.toml" || name == "manifest.toml"
}

/// The fences, indented code, HTML blocks and comments are the same, each
/// byte for byte. Their order and their lines can change, as when a fix
/// moves a section with its code.
fn validate_markdown(
  before: String,
  after: String,
) -> Result(Nil, TextRefusal) {
  case get_kept_blocks(before) == get_kept_blocks(after) {
    True -> Ok(Nil)
    False -> Error(CodeChanged)
  }
}

fn get_kept_blocks(text: String) -> List(String) {
  let lines = split(text, "\n")
  filter_map(parse_markdown(text), get_block_text(_, lines))
  |> sort(compare)
}

fn get_block_text(block: Block, lines: List(String)) -> Result(String, Nil) {
  case block {
    Fence(line:, last_line:, ..)
    | OtherBlock(line:, last_line:)
    | Comment(line:, last_line:, ..) ->
      Ok(get_lines(lines, from: line, to: last_line))
    _ -> Error(Nil)
  }
}

/// The lines from `first` to `last`, counted from 1, with their markers.
fn get_lines(lines: List(String), from first: Int, to last: Int) -> String {
  lines
  |> drop(first - 1)
  |> take(last - first + 1)
  |> join("\n")
}
