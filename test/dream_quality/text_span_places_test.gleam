//// A rule that reports bytes that are no place in its text: past the end,
//// an end before the start, or a start or an end inside a UTF-8
//// character. The run gives an error that names the rule, the file and
//// the bytes, and never stops on it.

import dream_quality.{
  type Rule, OnTexts, PlaceOutsideFile, ReportedBytes, SourceFile, create_rule,
  create_text_span_finding, get_text_files, run_rules_on_sources,
}
import dream_quality/sample.{add_file, create_sample, run_rule}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/sample_checks.{get_mismatch_text}
import fixtures/text_rules_words.{get_error_cause}
import fixtures/valid_rules.{create_valid_rules}
import glance.{Span}
import gleam/list.{map}
import gleam/option.{None, Some}

pub fn tests() -> TestSuite {
  describe("the bytes of a text that are no place in it", [
    it("refuses a span that starts inside a character", fn() {
      // Act
      let causes = run_span("é€", start: 1, end: 2)

      // Assert
      causes
      |> should
      |> be_equal([Some(outside(start: 1, end: 2))])
      |> or_fail_with("Expected the start inside é to be refused")
    }),
    it("refuses a span that ends inside a character", fn() {
      // Act
      let causes = run_span("a€b", start: 0, end: 2)

      // Assert
      causes
      |> should
      |> be_equal([Some(outside(start: 0, end: 2))])
      |> or_fail_with("Expected the end inside € to be refused")
    }),
    it("refuses a span that ends inside a character of four bytes", fn() {
      // Act
      let causes = run_span("🛒", start: 0, end: 3)

      // Assert
      causes
      |> should
      |> be_equal([Some(outside(start: 0, end: 3))])
      |> or_fail_with("Expected the end inside the emoji to be refused")
    }),
    it("refuses a span past the end", fn() {
      // Act
      let causes = run_span("ab", start: 1, end: 3)

      // Assert
      causes
      |> should
      |> be_equal([Some(outside(start: 1, end: 3))])
      |> or_fail_with("Expected the span past the end to be refused")
    }),
    it("refuses an end before the start", fn() {
      // Act
      let causes = run_span("abc", start: 2, end: 1)

      // Assert
      causes
      |> should
      |> be_equal([Some(outside(start: 2, end: 1))])
      |> or_fail_with("Expected the end before the start to be refused")
    }),
    it("refuses a span in an empty text", fn() {
      // Act
      let causes = run_span("", start: 0, end: 1)

      // Assert
      causes
      |> should
      |> be_equal([Some(outside(start: 0, end: 1))])
      |> or_fail_with("Expected the span in an empty text to be refused")
    }),
    it("accepts an empty span at the end of an empty text", fn() {
      // Act
      let causes = run_span("", start: 0, end: 0)

      // Assert
      causes
      |> should
      |> be_equal([None])
      |> or_fail_with("Expected the empty span to be a place")
    }),
    it(
      "accepts a span from one character to the next after letters outside ASCII",
      fn() {
        // Act
        let causes = run_span("é€🛒x", start: 2, end: 9)

        // Assert
        causes
        |> should
        |> be_equal([None])
        |> or_fail_with("Expected the span of € and the emoji to be a place")
      },
    ),
    it("names the bytes of a wrong span in the message of the error", fn() {
      // Act
      let text =
        create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }")
        |> add_file(path: "README.md", source: "é")
        |> run_rule(span_rule(start: 1, end: 2))
        |> get_mismatch_text([])

      // Assert
      text
      |> should
      |> be_equal(Error(
        "The rule did not run: README.md: Test.TextSpan reported the bytes 1 to 2, which is not a place in the file: correct the check of the rule",
      ))
      |> or_fail_with("Expected the bytes in the message")
    }),
    it("checks the other texts when one text has a wrong span", fn() {
      // Arrange
      let files = [
        SourceFile(path: "README.md", source: "é", skipped_rules: []),
        SourceFile(path: "NOTES.md", source: "ab", skipped_rules: []),
      ]

      // Act
      let causes =
        run_rules_on_sources(
          files,
          create_valid_rules([span_rule(start: 1, end: 2)]),
        )
        |> map(get_error_cause)

      // Assert
      causes
      |> should
      |> be_equal([
        Some(PlaceOutsideFile(
          path: "README.md",
          rule: "Test.TextSpan",
          place: ReportedBytes(start: 1, end: 2),
        )),
        None,
      ])
      |> or_fail_with("Expected the second text to be checked")
    }),
  ])
}

fn run_span(source: String, start start: Int, end end: Int) {
  [SourceFile(path: "README.md", source:, skipped_rules: [])]
  |> run_rules_on_sources(create_valid_rules([span_rule(start:, end:)]))
  |> map(get_error_cause)
}

fn outside(start start: Int, end end: Int) {
  PlaceOutsideFile(
    path: "README.md",
    rule: "Test.TextSpan",
    place: ReportedBytes(start:, end:),
  )
}

/// A rule that reports the same bytes in each text.
fn span_rule(start start: Int, end end: Int) -> Rule {
  create_rule(
    name: "Test.TextSpan",
    description: "Reports fixed bytes.",
    check: OnTexts(paths: ["*.md"], find: fn(texts, _settings) {
      map(get_text_files(texts), create_text_span_finding(
        _,
        at: Span(start:, end:),
        message: "bytes",
      ))
    }),
  )
}
