//// The glob language: literal segments, `*` within one segment, `**` across
//// segments. Every branch of the matcher has a fixture here.

import dream_standards/internal/glob
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}

pub fn tests() -> TestSuite {
  describe("internal/glob", [
    it("matches an empty pattern against an empty path", fn() {
      // Act
      let matched = glob.matches("", "")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected an empty pattern to match an empty path")
    }),
    it("matches an empty pattern segment against any segment", fn() {
      // Act
      let matched = glob.matches("", "src")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected an empty pattern to match anything")
    }),
    it("matches an identical literal path", fn() {
      // Act
      let matched = glob.matches("src/main.gleam", "src/main.gleam")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the literal path to match itself")
    }),
    it("rejects a different literal path", fn() {
      // Act
      let matched = glob.matches("src/main.gleam", "src/test.gleam")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected a different segment to fail")
    }),
    it("rejects a pattern longer than the path", fn() {
      // Act
      let matched = glob.matches("a/b", "a")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected a longer pattern to fail on a short path")
    }),
    it("matches a star within one segment", fn() {
      // Act
      let matched = glob.matches("src/*.gleam", "src/main.gleam")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the star to match main")
    }),
    it("keeps the star inside one segment", fn() {
      // Act
      let matched = glob.matches("src/*.gleam", "src/deep/main.gleam")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected the star not to cross a slash")
    }),
    it("matches a star-only segment against anything", fn() {
      // Act
      let matched = glob.matches("*", "anything")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the bare star to match")
    }),
    it("matches multiple stars in one segment, in order", fn() {
      // Act
      let matched = glob.matches("a*b*c", "axxbxxc")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the ordered stars to match")
    }),
    it("requires the stars in order", fn() {
      // Act: c comes before b in the segment, so a*b*c cannot match.
      let matched = glob.matches("a*b*c", "acb")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected out-of-order parts to fail")
    }),
    it("fails when a part never occurs", fn() {
      // Act
      let matched = glob.matches("a*b", "axx")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected the missing part to fail")
    }),
    it("matches a double star across segments", fn() {
      // Act
      let matched = glob.matches("test/fixtures/**", "test/fixtures/a/b.gleam")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected ** to span the remaining segments")
    }),
    it("rejects a path outside the double star prefix", fn() {
      // Act
      let matched = glob.matches("test/fixtures/**", "test/other.gleam")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected the literal prefix to still apply")
    }),
    it("matches a leading double star at any depth", fn() {
      // Act
      let matched = glob.matches("**/test.gleam", "src/test.gleam")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the leading ** to match src")
    }),
    it("matches a leading double star at the root", fn() {
      // Act
      let matched = glob.matches("**/test.gleam", "test.gleam")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the leading ** to match zero segments")
    }),
    it("matches a bare double star against any path", fn() {
      // Act
      let matched = glob.matches("**", "a/b/c")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected ** alone to match everything")
    }),
    it("matches a double star spanning zero segments", fn() {
      // Act
      let matched = glob.matches("a/**/b", "a/b")

      // Assert
      matched
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected ** to match zero segments")
    }),
    it("rejects a double star pattern when the path runs out", fn() {
      // Act: the path has no second segment for the trailing x.
      let matched = glob.matches("**/x", "a")

      // Assert
      matched
      |> should
      |> be_equal(False)
      |> or_fail_with("Expected the exhausted path to fail, not loop")
    }),
  ])
}
