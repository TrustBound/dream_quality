//// The safe fix of `Docs.GuideContents`: a list of contents with a link
//// to each `##` section of the guide. The anchors are the anchors that
//// GitHub makes, the same as `dream_snippets` gives them, so the links of
//// the list are the links that the tested docs of Dream use.

import dream_quality.{
  type Edit, type Fix, type TextFile, Edit, Fix, Safe, get_text, get_text_path,
}
import dream_quality/internal/rule_fixes/heading_slug.{get_heading_slug}
import dream_quality/markdown.{
  type Block, Comment, Definition, Fence, Heading, OtherBlock, get_plain_text,
  parse_markdown,
}
import glance.{Span}
import gleam/bit_array.{byte_size, from_string}
import gleam/bool.{guard}
import gleam/int.{to_string}
import gleam/list.{
  any, count, drop, filter, filter_map, find, first, flatten, map, map_fold,
  partition,
}
import gleam/result.{try, unwrap}
import gleam/string.{contains, join, lowercase, replace, split, trim}

/// A heading of the guide with the anchor that GitHub gives it.
type Anchored {
  Anchored(line: Int, level: Int, text: String, top: Bool, anchor: String)
}

/// Where the list goes: before the first section, under a new heading, or
/// in place of the text under a `## Contents` heading that has no link.
type Place {
  BeforeSection(line: Int)
  UnderHeading(first_line: Int, end_line: Result(Int, Nil))
}

/// The fix that writes the list of contents, when the guide has a `##`
/// section to list, and when the text under a `## Contents` heading is
/// only prose, which the list can take the place of.
pub fn get_contents_fix(file: TextFile) -> Result(Fix, Nil) {
  let text = get_text(file)
  let blocks = parse_markdown(text)
  let headings = filter_map(blocks, get_heading)
  use place <- try(choose_place(headings, blocks))
  let anchored = number_anchors(add_new_heading(headings, place))
  let sections = filter(anchored, is_section)
  use <- guard(sections == [], Error(Nil))
  let line_end = get_line_end(text)
  let items = map(sections, format_item) |> join(line_end)
  Ok(
    Fix(title: "Add a list of contents", safety: Safe, edits: [
      create_edit(file, text:, place:, items:, line_end:),
    ]),
  )
}

fn get_heading(block: Block) -> Result(Anchored, Nil) {
  case block {
    Heading(line:, level:, text:, in_container:) ->
      Ok(Anchored(line:, level:, text:, top: !in_container, anchor: ""))
    _ -> Error(Nil)
  }
}

/// A `## Contents` heading takes the list under it. Else the list goes
/// before the first section, under a new heading.
fn choose_place(
  headings: List(Anchored),
  blocks: List(Block),
) -> Result(Place, Nil) {
  case find(headings, is_contents_heading), find(headings, is_section) {
    Ok(contents), _ -> choose_under_heading(contents, headings:, blocks:)
    Error(Nil), Ok(section) -> Ok(BeforeSection(section.line))
    Error(Nil), Error(Nil) -> Error(Nil)
  }
}

/// The text from the line after the heading to the next heading must hold
/// no code, HTML, comment or link definition, so that the list can take
/// its place.
fn choose_under_heading(
  contents: Anchored,
  headings headings: List(Anchored),
  blocks blocks: List(Block),
) -> Result(Place, Nil) {
  let end_line =
    find(headings, is_after(_, contents.line))
    |> result.map(get_anchored_line)
  case any(blocks, is_kept_block_in(_, after: contents.line, end: end_line)) {
    True -> Error(Nil)
    False -> Ok(UnderHeading(first_line: contents.line + 1, end_line:))
  }
}

fn is_after(heading: Anchored, line: Int) -> Bool {
  heading.line > line
}

fn is_before(heading: Anchored, line: Int) -> Bool {
  heading.line < line
}

fn get_anchored_line(heading: Anchored) -> Int {
  heading.line
}

fn is_kept_block_in(
  block: Block,
  after after: Int,
  end end: Result(Int, Nil),
) -> Bool {
  case block {
    Fence(line:, ..)
    | OtherBlock(line:, ..)
    | Comment(line:, ..)
    | Definition(line:, ..) -> line > after && is_before_end(line, end)
    _ -> False
  }
}

fn is_before_end(line: Int, end: Result(Int, Nil)) -> Bool {
  case end {
    Ok(end) -> line < end
    Error(Nil) -> True
  }
}

fn is_contents_heading(heading: Anchored) -> Bool {
  is_top_heading(heading)
  && lowercase(trim(get_plain_text(heading.text))) == "contents"
}

/// Whether the heading is a heading of level 2 at the top of the file,
/// not in a block.
fn is_top_heading(heading: Anchored) -> Bool {
  heading.level == 2 && heading.top
}

/// A `##` heading at the top of the document, other than the contents.
fn is_section(heading: Anchored) -> Bool {
  is_top_heading(heading) && !is_contents_heading(heading)
}

/// The new `## Contents` heading counts for the numbers of the anchors of
/// the headings after it.
fn add_new_heading(headings: List(Anchored), place: Place) -> List(Anchored) {
  case place {
    UnderHeading(..) -> headings
    BeforeSection(line:) -> {
      let new =
        Anchored(line:, level: 2, text: "Contents", top: True, anchor: "")
      let #(before, after) = partition(headings, is_before(_, line))
      flatten([before, [new], after])
    }
  }
}

/// The anchor of each heading. When an earlier heading has the same
/// anchor, the second gets `-1`, the third `-2`, as GitHub makes them.
fn number_anchors(headings: List(Anchored)) -> List(Anchored) {
  let #(_seen, numbered) = map_fold(headings, [], add_anchor)
  numbered
}

fn add_anchor(
  seen: List(String),
  heading: Anchored,
) -> #(List(String), Anchored) {
  let slug = get_heading_slug(heading.text)
  let anchor = case count(seen, is_same(_, slug)) {
    0 -> slug
    earlier -> slug <> "-" <> to_string(earlier)
  }
  #([slug, ..seen], Anchored(..heading, anchor:))
}

fn is_same(earlier: String, slug: String) -> Bool {
  earlier == slug
}

/// `- [Text](#anchor)`, with the text as a reader sees it, and each
/// bracket escaped so that the link stays one link.
fn format_item(section: Anchored) -> String {
  let name =
    get_plain_text(section.text)
    |> replace("\\", "\\\\")
    |> replace("[", "\\[")
    |> replace("]", "\\]")
  "- [" <> name <> "](#" <> section.anchor <> ")"
}

fn get_line_end(text: String) -> String {
  case contains(text, "\r\n") {
    True -> "\r\n"
    False -> "\n"
  }
}

fn create_edit(
  file: TextFile,
  text text: String,
  place place: Place,
  items items: String,
  line_end line_end: String,
) -> Edit {
  let starts = get_line_starts(text)
  case place {
    BeforeSection(line:) -> {
      let start = get_line_start(starts, line)
      Edit(
        path: get_text_path(file),
        span: Span(start, start),
        text: "## Contents"
          <> line_end
          <> line_end
          <> items
          <> line_end
          <> line_end,
      )
    }
    UnderHeading(first_line:, end_line:) -> {
      let start = get_line_start(starts, first_line)
      let #(end, after) = get_list_end(end_line, starts:, text:, line_end:)
      Edit(
        path: get_text_path(file),
        span: Span(start, end),
        text: line_end <> items <> line_end <> after,
      )
    }
  }
}

/// The byte where the text under the heading ends, and the line end
/// that keeps a blank line before the next heading.
fn get_list_end(
  end_line: Result(Int, Nil),
  starts starts: List(Int),
  text text: String,
  line_end line_end: String,
) -> #(Int, String) {
  case end_line {
    Ok(line) -> #(get_line_start(starts, line), line_end)
    Error(Nil) -> #(byte_size(from_string(text)), "")
  }
}

/// The byte where each line starts, from line 1, and the byte after the
/// text.
fn get_line_starts(text: String) -> List(Int) {
  let #(_end, starts) = map_fold(split(text, "\n"), 0, add_line_start)
  starts
}

fn add_line_start(start: Int, line: String) -> #(Int, Int) {
  #(start + byte_size(from_string(line)) + 1, start)
}

fn get_line_start(starts: List(Int), line: Int) -> Int {
  first(drop(starts, line - 1)) |> unwrap(0)
}
