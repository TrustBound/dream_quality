//// Applies the edits of fixes to the text of one file.

import dream_quality.{type Edit}
import dream_quality/internal/syntax/byte.{get_utf8_byte_count, get_utf8_slice}
import gleam/dict.{values}
import gleam/int.{compare}
import gleam/list.{any, fold, group, reverse, sort, unique}
import gleam/order.{type Order, Eq}

/// Why the edits of a file cannot be applied.
pub type EditFailure {
  /// Two edits overlap, so no order of them is certain.
  OverlappingEdits
  /// An edit has a span that is not in the text.
  EditOutsideText
}

/// The text with the edits. Two fixes can share an edit, such as the names
/// that they add to one import, so the same edit counts once. Returns an
/// error when two other edits overlap, because no order of them is
/// certain, and when an edit has a span that is not in the text.
pub fn apply_edits(
  text: String,
  edits: List(Edit),
) -> Result(String, EditFailure) {
  let sorted = sort(unique(edits), compare_edits)
  apply_checked_edits(text, sorted:, size: get_utf8_byte_count(text))
}

/// Two of the edits overlap in one file, so `apply_edits` would refuse
/// them together.
pub fn has_overlapping_edits(edits: List(Edit)) -> Bool {
  group(unique(edits), get_path)
  |> values
  |> any(has_sorted_overlap)
}

/// A span that starts before the text, ends after it, or ends before it
/// starts.
fn is_outside(edit: Edit, size: Int) -> Bool {
  edit.span.start < 0 || is_end_outside(edit, size)
}

fn is_end_outside(edit: Edit, size: Int) -> Bool {
  edit.span.end < edit.span.start || edit.span.end > size
}

fn get_path(edit: Edit) -> String {
  edit.path
}

fn has_sorted_overlap(edits: List(Edit)) -> Bool {
  has_overlap(sort(edits, compare_edits))
}

fn compare_edits(a: Edit, b: Edit) -> Order {
  case compare(a.span.start, b.span.start) {
    Eq -> compare(a.span.end, b.span.end)
    other -> other
  }
}

/// Two edits overlap when one starts before the other ends, or when both
/// change the same span, as two inserts at one place. An insert at the
/// start of a span that another edit changes is not an overlap: the insert
/// goes first, as the sort puts it first.
fn has_overlap(edits: List(Edit)) -> Bool {
  case edits {
    [a, b, ..rest] ->
      a.span.end > b.span.start || a.span == b.span || has_overlap([b, ..rest])
    _ -> False
  }
}

/// Edits from the last place to the first keep each place where it was.
fn apply_edit(text: String, edit: Edit) -> String {
  let size = get_utf8_byte_count(text)
  get_utf8_slice(text, start: 0, length: edit.span.start)
  <> edit.text
  <> get_utf8_slice(text, start: edit.span.end, length: size - edit.span.end)
}

/// Overlapping edits and an edit outside the text change nothing.
fn apply_checked_edits(
  text: String,
  sorted sorted: List(Edit),
  size size: Int,
) -> Result(String, EditFailure) {
  case has_overlap(sorted), any(sorted, is_outside(_, size)) {
    True, _ -> Error(OverlappingEdits)
    False, True -> Error(EditOutsideText)
    False, False -> Ok(fold(reverse(sorted), text, apply_edit))
  }
}
