//// Byte-level string helpers for position derivation.
////
//// Gleam's string tools speak graphemes, but glance spans are byte
//// offsets. These functions bridge the two: they count the UTF-8 bytes of
//// a string, cut it at byte boundaries, and count its line breaks.

import gleam/int.{clamp}
import gleam/list

/// The number of UTF-8 bytes in the string.
@external(erlang, "erlang", "byte_size")
pub fn get_utf8_byte_count(value: String) -> Int

/// The part of the string from the byte offset `start`, `length` bytes long.
@external(erlang, "binary", "part")
pub fn get_utf8_slice(
  value value: String,
  start start: Int,
  length length: Int,
) -> String

/// The line of a byte of the source, from 1. A byte past the end is on the
/// last line.
pub fn get_line_number(source: String, byte: Int) -> Int {
  let length = clamp(byte, min: 0, max: get_utf8_byte_count(source))
  count_line_breaks(get_utf8_slice(source, start: 0, length:)) + 1
}

/// The number of line breaks in the string, without a copy of it.
pub fn count_line_breaks(value: String) -> Int {
  list.length(get_matches(value, "\n"))
}

@external(erlang, "binary", "matches")
fn get_matches(value: String, pattern: String) -> List(#(Int, Int))
