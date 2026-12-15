//// Byte-level string helpers for position derivation.
////
//// Gleam's string tools speak graphemes, but glance spans are byte
//// offsets. These two functions bridge the two: byte_size counts the UTF-8
//// bytes of a string, slice_bytes cuts it at byte boundaries.

/// The number of UTF-8 bytes in the string.
@external(erlang, "erlang", "byte_size")
pub fn count_utf8_bytes(value: String) -> Int

/// The part of the string from the byte offset `start`, `length` bytes long.
@external(erlang, "binary", "part")
pub fn slice_utf8(value: String, start: Int, length: Int) -> String
