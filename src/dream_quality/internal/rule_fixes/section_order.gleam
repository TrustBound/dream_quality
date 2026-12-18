//// The safe fix of `Docs.ReadmeSectionOrder`: the sections of the list go
//// to the order of the list. A section is a `##` heading at the top of
//// the document and each line after it, to the next such heading. The
//// sections that the list does not name stay where they are, and the
//// listed sections take the places that listed sections had. The text
//// before the first section stays.

import dream_quality.{
  type Edit, type Fix, type TextFile, Edit, Fix, Safe, get_text, get_text_path,
}
import glance.{Span}
import gleam/bit_array.{byte_size, from_string, slice, to_string}
import gleam/int.{compare}
import gleam/list.{append, drop, filter_map, first, map, map_fold, sort, zip}
import gleam/order.{type Order}
import gleam/result.{try, unwrap}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, length, split,
}

/// A `##` section at its first line, with its place in the list, when the
/// list names it.
pub type RankedLine {
  RankedLine(line: Int, rank: Result(Int, Nil))
}

/// A section with its text, from its heading to the next section.
type Chunk {
  Chunk(rank: Result(Int, Nil), text: String)
}

/// The fix that puts the listed sections in the order of the list, when
/// they are not in it.
pub fn get_order_fix(file: TextFile, sections: List(RankedLine)) -> Fix {
  let text = get_text(file)
  let line_end = get_line_end(text)
  let starts = get_line_starts(text)
  let offsets = map(sections, get_section_start(_, starts))
  let start = first(offsets) |> unwrap(0)
  let size = byte_size(from_string(text))
  let ordered =
    zip(sections, get_chunk_texts(text, offsets:, size:))
    |> map(create_chunk)
    |> reorder
    |> map(get_chunk_text)
    |> join(line_end <> line_end)
  Fix(title: "Put the sections in the order of the list", safety: Safe, edits: [
    create_edit(file, start:, size:, text: ordered <> get_tail(text)),
  ])
}

pub fn get_line_end(text: String) -> String {
  case contains(text, "\r\n") {
    True -> "\r\n"
    False -> "\n"
  }
}

/// The byte where each line starts, from line 1.
pub fn get_line_starts(text: String) -> List(Int) {
  let #(_end, starts) = map_fold(split(text, "\n"), 0, add_line_start)
  starts
}

pub fn add_line_start(start: Int, line: String) -> #(Int, Int) {
  #(start + byte_size(from_string(line)) + 1, start)
}

/// The line ends at the end of the text, which stay at its end.
fn get_tail(text: String) -> String {
  drop_start(text, length(trim_line_ends(text)))
}

/// The text with no line end or blank line at its end. A section ends
/// with its last line that has text, and one blank line goes between two
/// sections.
fn trim_line_ends(text: String) -> String {
  case is_line_end_last(text) {
    True -> trim_line_ends(drop_end(text, 1))
    False -> text
  }
}

/// Whether the text ends with a line feed or a carriage return.
fn is_line_end_last(text: String) -> Bool {
  ends_with(text, "\n") || ends_with(text, "\r")
}

fn create_edit(
  file: TextFile,
  start start: Int,
  size size: Int,
  text text: String,
) -> Edit {
  Edit(path: get_text_path(file), span: Span(start, size), text:)
}

fn create_chunk(pair: #(RankedLine, String)) -> Chunk {
  let #(section, text) = pair
  Chunk(rank: section.rank, text: trim_line_ends(text))
}

fn get_chunk_text(chunk: Chunk) -> String {
  chunk.text
}

/// The listed chunks, sorted by their rank and in their order for one
/// rank, in the places of the listed chunks. The other chunks stay.
fn reorder(chunks: List(Chunk)) -> List(Chunk) {
  let listed = sort(filter_map(chunks, get_listed), compare_rank)
  let #(_rest, ordered) = map_fold(chunks, listed, place_chunk)
  ordered
}

fn get_listed(chunk: Chunk) -> Result(#(Int, Chunk), Nil) {
  result.map(chunk.rank, pair_chunk(_, chunk))
}

fn pair_chunk(rank: Int, chunk: Chunk) -> #(Int, Chunk) {
  #(rank, chunk)
}

/// `sort` keeps the order of two chunks with the same rank.
fn compare_rank(a: #(Int, Chunk), b: #(Int, Chunk)) -> Order {
  compare(a.0, b.0)
}

fn place_chunk(
  listed: List(#(Int, Chunk)),
  chunk: Chunk,
) -> #(List(#(Int, Chunk)), Chunk) {
  case chunk.rank, listed {
    Ok(_), [#(_, next), ..rest] -> #(rest, next)
    _, _ -> #(listed, chunk)
  }
}

/// The text of each section: from its start to the start of the next one,
/// and the last one to the end of the text.
fn get_chunk_texts(
  text: String,
  offsets offsets: List(Int),
  size size: Int,
) -> List(String) {
  let ends = append(drop(offsets, 1), [size])
  map(zip(offsets, ends), get_bytes(text, _))
}

fn get_bytes(text: String, span: #(Int, Int)) -> String {
  slice(from_string(text), span.0, span.1 - span.0)
  |> try(to_string)
  |> unwrap("")
}

fn get_section_start(section: RankedLine, starts: List(Int)) -> Int {
  first(drop(starts, section.line - 1)) |> unwrap(0)
}
