//// The fix of the order of a file: it moves each definition, with the
//// comments and attributes right above it, to the place of its part. It
//// gives no fix when the file has text between two definitions that is not
//// attached to one of them, such as a section line, because that text
//// belongs to no single definition.

import dream_quality.{type Fix, Edit, Fix, Safe}
import dream_quality/internal/syntax/byte.{
  get_line_number, get_utf8_byte_count, get_utf8_slice,
}
import glance.{type Span, Span}
import gleam/bool.{guard}
import gleam/dict.{type Dict, from_list, get}
import gleam/int.{compare, max}
import gleam/list.{all, drop, fold, index_map, map, reverse, sort, try_map, zip}
import gleam/order.{type Order}
import gleam/result.{or, try, unwrap}
import gleam/string.{split, starts_with, trim}

/// One definition of a file: its bytes, the rank of its part in the order,
/// or none for a part that can be anywhere, and whether it is an import.
pub type Placed {
  Placed(span: Span, rank: Result(Int, Nil), is_import: Bool)
}

/// A definition with the lines that belong to it.
type Chunk {
  Chunk(index: Int, start: Int, end: Int, rank: Int, is_import: Bool)
}

/// One line of the source: where it starts and its text, without the line
/// break.
type Line {
  Line(start: Int, text: String)
}

/// The fix that puts the definitions in the order of their ranks. A
/// definition with no rank goes with the next definition that has one, or
/// with the one before it at the end of the file. Definitions of the same
/// rank keep their order.
pub fn create_order_fix(
  path path: String,
  source source: String,
  definitions definitions: List(Placed),
) -> Result(Fix, Nil) {
  let lines = create_lines(source)
  let sorted = sort(definitions, compare_places)
  use ranks <- try(find_filled_ranks(sorted))
  use chunks <- try(
    zip(sorted, ranks)
    |> index_map(create_indexed_pair)
    |> try_map(create_chunk(_, source, lines)),
  )
  use <- guard(when: !has_blank_gaps(source, chunks), return: Error(Nil))
  let ordered = list.sort(chunks, compare_ranks)
  use first <- try(list.first(chunks))
  use last <- try(list.last(chunks))
  use head <- try(list.first(ordered))
  Ok(
    Fix(title: "Put the parts of the file in order", safety: Safe, edits: [
      Edit(
        path:,
        span: Span(first.start, last.end),
        text: get_text(source, head)
          <> serialize_chunks_after(
          source,
          previous: head,
          rest: drop(ordered, 1),
        ),
      ),
    ]),
  )
}

fn compare_places(a: Placed, b: Placed) -> Order {
  compare(a.span.start, b.span.start)
}

/// The sort keeps the order of two chunks of one rank.
fn compare_ranks(a: Chunk, b: Chunk) -> Order {
  compare(a.rank, b.rank)
}

fn create_indexed_pair(
  pair: #(Placed, Int),
  index: Int,
) -> #(Int, #(Placed, Int)) {
  #(index, pair)
}

/// The rank of each definition: its own, the rank of the next ranked one,
/// or at the end the rank of the ranked one before. With no rank at all,
/// there is nothing to order.
fn find_filled_ranks(sorted: List(Placed)) -> Result(List(Int), Nil) {
  let next = fold(reverse(sorted), #(Error(Nil), []), add_next_rank).1
  let previous = fold(sorted, Error(Nil), get_known_rank)
  use last <- try(previous)
  Ok(map(next, unwrap(_, last)))
}

fn add_next_rank(
  state: #(Result(Int, Nil), List(Result(Int, Nil))),
  placed: Placed,
) -> #(Result(Int, Nil), List(Result(Int, Nil))) {
  let rank = or(placed.rank, state.0)
  #(rank, [rank, ..state.1])
}

fn get_known_rank(found: Result(Int, Nil), placed: Placed) -> Result(Int, Nil) {
  or(placed.rank, found)
}

fn create_lines(source: String) -> Dict(Int, Line) {
  split(source, "\n")
  |> fold(#(0, []), add_line)
  |> get_lines
  |> reverse
  |> index_map(create_indexed_line)
  |> from_list
}

fn add_line(state: #(Int, List(Line)), text: String) -> #(Int, List(Line)) {
  #(state.0 + get_utf8_byte_count(text) + 1, [Line(state.0, text), ..state.1])
}

fn get_lines(state: #(Int, List(Line))) -> List(Line) {
  state.1
}

fn create_indexed_line(line: Line, index: Int) -> #(Int, Line) {
  #(index, line)
}

/// The bytes of the definition with the comments and the attributes right
/// above it, to the end of its last line. The line of its start holds
/// nothing before it, and its last line holds nothing after it but a
/// comment.
fn create_chunk(
  item: #(Int, #(Placed, Int)),
  source source: String,
  lines lines: Dict(Int, Line),
) -> Result(Chunk, Nil) {
  let #(index, #(placed, rank)) = item
  let first = get_line_number(source, placed.span.start) - 1
  let last = get_line_number(source, placed.span.end) - 1
  use first_line <- try(get(lines, first))
  use last_line <- try(get(lines, last))
  let before =
    slice(source, first_line.start, placed.span.start - first_line.start)
  let after_start = placed.span.end
  let after =
    slice(
      source,
      after_start,
      last_line.start + get_utf8_byte_count(last_line.text) - after_start,
    )
  case trim(before) == "", is_line_end(trim(after)) {
    True, True -> {
      let start_line = find_attached_start(lines, first)
      use start <- try(get(lines, start_line))
      Ok(Chunk(
        index:,
        start: start.start,
        end: last_line.start + get_utf8_byte_count(last_line.text),
        rank:,
        is_import: placed.is_import,
      ))
    }
    _, _ -> Error(Nil)
  }
}

fn is_line_end(text: String) -> Bool {
  text == "" || starts_with(text, "//")
}

/// The first line of the block of comments and attributes right above the
/// line. A `////` comment is about the module, so it stays.
fn find_attached_start(lines: Dict(Int, Line), line: Int) -> Int {
  case result.map(get(lines, line - 1), is_attached) {
    Ok(True) -> find_attached_start(lines, line - 1)
    Ok(False) | Error(Nil) -> line
  }
}

fn is_attached(line: Line) -> Bool {
  let text = trim(line.text)
  starts_with(text, "@") || is_item_comment(text)
}

/// A comment of an item, `//` or `///`, and not a comment of the module.
fn is_item_comment(text: String) -> Bool {
  starts_with(text, "//") && !starts_with(text, "////")
}

/// Between two definitions there is only space.
fn has_blank_gaps(source: String, chunks: List(Chunk)) -> Bool {
  all(get_gaps(source, chunks), is_blank)
}

fn get_gaps(source: String, chunks: List(Chunk)) -> List(String) {
  case chunks {
    [a, b, ..rest] -> [get_gap(source, a, b), ..get_gaps(source, [b, ..rest])]
    _ -> []
  }
}

/// The text between two chunks. A chunk ends on its own line, and the
/// lines that attach to the next chunk start after it, so none overlap.
fn get_gap(source: String, from a: Chunk, to b: Chunk) -> String {
  slice(source, a.end, max(0, b.start - a.end))
}

fn is_blank(text: String) -> Bool {
  trim(text) == ""
}

/// The text of the chunks after `previous`, in their new order. Two chunks
/// that were neighbours keep the space between them. Else two imports get a
/// line break, and other chunks a blank line.
fn serialize_chunks_after(
  source: String,
  previous previous: Chunk,
  rest rest: List(Chunk),
) -> String {
  case rest {
    [] -> ""
    [chunk, ..rest] ->
      get_separator(source, previous, chunk)
      <> get_text(source, chunk)
      <> serialize_chunks_after(source, chunk, rest)
  }
}

fn is_import_pair(previous: Chunk, chunk: Chunk) -> Bool {
  previous.is_import && chunk.is_import
}

fn get_separator(
  source: String,
  previous previous: Chunk,
  chunk chunk: Chunk,
) -> String {
  case chunk.index == previous.index + 1, is_import_pair(previous, chunk) {
    True, _ -> get_gap(source, previous, chunk)
    False, True -> "\n"
    False, False -> "\n\n"
  }
}

fn get_text(source: String, chunk: Chunk) -> String {
  slice(source, chunk.start, chunk.end - chunk.start)
}

fn slice(source: String, start start: Int, length length: Int) -> String {
  get_utf8_slice(source, start:, length:)
}
