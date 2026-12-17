//// Byte-level string helpers for position derivation.
////
//// Gleam's string tools speak graphemes, but glance spans are byte
//// offsets. These two functions bridge the two: byte_size counts the UTF-8
//// bytes of a string, slice_bytes cuts it at byte boundaries.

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
