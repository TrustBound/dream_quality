//// The anchor that GitHub makes for a heading of a Markdown file: the
//// text without inline marks, in lower case, with only letters, marks,
//// digits, `_`, `-` and spaces, and each space as `-`. The text of a code
//// span is kept as it is.

import gleam/bool.{guard}
import gleam/list.{index_map, map}
import gleam/string.{
  contains, drop_end, drop_start, join, lowercase, pop_grapheme, replace,
  reverse, split, split_once, trim,
}

const tag_starts = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ/"

/// The anchor of a heading, as "the-requestbody-type" for
/// "The `RequestBody` type". A heading that comes again gets `-1` and
/// more from the caller, which knows the earlier headings.
pub fn get_heading_slug(heading: String) -> String {
  heading
  |> trim
  |> split("`")
  |> index_map(omit_part_marks)
  |> join("")
  |> lowercase
  |> omit_non_slug_characters
  |> replace(" ", "-")
}

/// A part outside a code span loses its inline marks. A part inside one,
/// at an odd place, is kept.
fn omit_part_marks(part: String, index: Int) -> String {
  case index % 2 {
    0 -> remove_inline_marks(part)
    _ -> part
  }
}

/// Removes each character that is not a letter, a combining mark, a
/// decimal digit, an underscore, a space or a hyphen, in any script.
@external(erlang, "dream_quality_fix", "omit_non_slug_characters")
fn omit_non_slug_characters(text: String) -> String

fn remove_inline_marks(text: String) -> String {
  text
  |> remove_html_tags
  |> omit_link_addresses
  |> split(" ")
  |> map(remove_emphasis_underscores)
  |> join(" ")
}

/// Removes each `<tag ...>` and `</tag>`. A `<` that does not start a tag,
/// as in `a < b`, is kept.
fn remove_html_tags(text: String) -> String {
  text
  |> split("<")
  |> index_map(omit_tag)
  |> join("")
}

/// The first part comes before any `<`, so it has no tag.
fn omit_tag(part: String, index: Int) -> String {
  use <- guard(index == 0, part)
  case is_tag_start(part), split_once(part, ">") {
    True, Ok(#(_tag, after)) -> after
    _, _ -> "<" <> part
  }
}

fn is_tag_start(text: String) -> Bool {
  case pop_grapheme(text) {
    Ok(#(first, _)) -> contains(tag_starts, first)
    Error(Nil) -> False
  }
}

/// Changes each `[text](address)` to `[text`. The `[` goes later, with
/// the other marks.
fn omit_link_addresses(text: String) -> String {
  text
  |> split("](")
  |> index_map(omit_address)
  |> join("")
}

/// The first part comes before any `](`, so it has no address.
fn omit_address(part: String, index: Int) -> String {
  use <- guard(index == 0, part)
  case split_once(part, ")") {
    Ok(#(_address, after)) -> after
    Error(Nil) -> "](" <> part
  }
}

/// A word without the `_` of emphasis at its start and its end.
fn remove_emphasis_underscores(word: String) -> String {
  let without_leading = drop_start(word, count_leading(word, 0))
  drop_end(without_leading, count_leading(reverse(without_leading), 0))
}

fn count_leading(text: String, count: Int) -> Int {
  case pop_grapheme(text) {
    Ok(#("_", rest)) -> count_leading(rest, count + 1)
    Ok(_) | Error(Nil) -> count
  }
}
