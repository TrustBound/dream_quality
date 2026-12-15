//// The position contract: byte line boundaries, a byte-sliced line prefix,
//// and a grapheme column. Every edge the plan named gets a fixture.

import dream_standards
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}

pub fn tests() -> TestSuite {
  describe("convert_byte_to_position", [
    it("reports the first byte as line 1 column 1", fn() {
      // Arrange
      let source = "abc"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 0)

      // Assert
      position
      |> should
      |> be_equal(#(1, 1))
      |> or_fail_with("Expected line 1 column 1")
    }),
    it("counts ASCII columns in the first line", fn() {
      // Arrange
      let source = "abc"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 2)

      // Assert
      position
      |> should
      |> be_equal(#(1, 3))
      |> or_fail_with("Expected line 1 column 3")
    }),
    it("reports a byte after a newline as the next line", fn() {
      // Arrange
      let source = "ab\ncd"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 3)

      // Assert
      position
      |> should
      |> be_equal(#(2, 1))
      |> or_fail_with("Expected line 2 column 1")
    }),
    it("reports a byte deep in the third line", fn() {
      // Arrange
      let source = "ab\ncd\nef"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 7)

      // Assert
      position
      |> should
      |> be_equal(#(3, 2))
      |> or_fail_with("Expected line 3 column 2")
    }),
    it("counts a two-byte accent as one column", fn() {
      // Arrange: café x, the x starts at byte 6 because é is two bytes.
      let source = "café x"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 6)

      // Assert
      position
      |> should
      |> be_equal(#(1, 6))
      |> or_fail_with("Expected line 1 column 6")
    }),
    it("counts a four-byte emoji as one column", fn() {
      // Arrange: the rocket is four bytes, the x starts at byte 4.
      let source = "🚀x"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 4)

      // Assert
      position
      |> should
      |> be_equal(#(1, 2))
      |> or_fail_with("Expected line 1 column 2")
    }),
    it("counts a combining mark as part of its base letter", fn() {
      // Arrange: e plus a combining acute is one grapheme, three bytes.
      let source = "e\u{301}x"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 3)

      // Assert
      position
      |> should
      |> be_equal(#(1, 2))
      |> or_fail_with("Expected line 1 column 2")
    }),
    it("counts a tab as one column", fn() {
      // Arrange
      let source = "\tx"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 1)

      // Assert
      position
      |> should
      |> be_equal(#(1, 2))
      |> or_fail_with("Expected line 1 column 2")
    }),
    it("reports a CRLF file's next line after the carriage return", fn() {
      // Arrange: a, b, carriage return, line feed, c, d.
      let source = "ab\r\ncd"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 4)

      // Assert
      position
      |> should
      |> be_equal(#(2, 1))
      |> or_fail_with("Expected line 2 column 1")
    }),
    it("reports the start of an empty line", fn() {
      // Arrange: the empty line between the two newlines starts at byte 2.
      let source = "a\n\nb"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 2)

      // Assert
      position
      |> should
      |> be_equal(#(2, 1))
      |> or_fail_with("Expected line 2 column 1")
    }),
    it("reports the start of the line after an empty line", fn() {
      // Arrange
      let source = "a\n\nb"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 3)

      // Assert
      position
      |> should
      |> be_equal(#(3, 1))
      |> or_fail_with("Expected line 3 column 1")
    }),
    it("reports the byte at the end of the source", fn() {
      // Arrange: two bytes of source, the offset just past the end.
      let source = "ab"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 2)

      // Assert
      position
      |> should
      |> be_equal(#(1, 3))
      |> or_fail_with("Expected line 1 column 3")
    }),
    it("reports a byte past the end of the source on the last line", fn() {
      // Arrange: five into a two-byte source.
      let source = "ab"

      // Act
      let position = dream_standards.convert_byte_to_position(source, 5)

      // Assert
      position
      |> should
      |> be_equal(#(2, 3))
      |> or_fail_with("Expected line 2 column 3")
    }),
  ])
}
