//// The two Error-discard rules. Lint.NoErrorDiscard is the narrow,
//// dangerous shape: an unbound Error payload with a Nil body, the failure
//// swallowed whole. Lint.NoErrorReasonDiscard covers recovering while
//// throwing away the reason, Error(_) -> default_value. The clause body
//// decides which rule a discard belongs to.

import dream_standards
import dream_test/matchers.{
  be_empty, be_equal, have_length, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/golden
import fixtures/kitchen_sink
import fixtures/snapshots
import matchers/lint_with.{lint_with}
import matchers/offense_messages.{offense_messages}

pub fn tests() -> TestSuite {
  describe("Error discards", [
    group("Lint.NoErrorDiscard", [
      it("reports Error(_) -> Nil", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the discard to be reported")
      }),
      it("reports Error(_reason) -> Nil", fn() {
        // Arrange
        // a named discard is still a discard.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_reason) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the named discard to be reported")
      }),
      it("reports the Nil-body discard with the standard message", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_discard()])

        // Assert
        offenses
        |> offense_messages()
        |> be_equal([golden.nil_discard_message])
        |> or_fail_with("Expected the Nil-body message")
      }),
      it("passes a value body, the reason rule's shape", fn() {
        // Arrange
        // Error(_) -> 0 recovers with a value; the Nil rule stays
        // quiet, the reason rule takes it.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the value body to belong to the reason rule")
      }),
    ]),
    group("Lint.NoErrorReasonDiscard", [
      it("reports the docs' own example, Error(_) -> 0", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the discard to be reported")
      }),
      it("reports the discard with the standard message", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> offense_messages()
        |> be_equal([golden.discard_message])
        |> or_fail_with("Expected the rule's standard message")
      }),
      it("reports the discard even when the body re-throws", fn() {
        // Arrange
        // the reason is still lost between the pattern and the body.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Result(Int, String) {",
            "  case result {",
            "    Error(_) -> Error(InternalServerError(\"Database error\"))",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the discard to be reported")
      }),
      it("reports a qualified result.Error(_) discard", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: result.Result(Int, String)) -> Int {",
            "  case result {",
            "    result.Error(_) -> 0",
            "    result.Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the qualified discard to be reported")
      }),
      it("reports a discard inside a tuple pattern", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(pair: #(Result(Int, String), Int)) -> Int {",
            "  case pair {",
            "    #(Error(_), _) -> 0",
            "    #(Ok(value), _) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the tuple discard to be reported")
      }),
      it("reports a discard inside a list pattern", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(results: List(Result(Int, String))) -> Int {",
            "  case results {",
            "    [Error(_), ..rest] -> 0",
            "    [Ok(value)] -> value",
            "    [] -> 0",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the list discard to be reported")
      }),
      it("reports a discard inside an as pattern", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) as error -> 0",
            "    Ok(value) as ok -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the as-pattern discard to be reported")
      }),
      it("reports a discard inside a constant's case", fn() {
        // Arrange
        // a module with no functions at all.
        let snapshot =
          snapshots.create_snapshot([
            "pub const count = case 1 {",
            "  Error(_) -> 0",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the constant discard to be reported")
      }),
      it("passes a bound payload", fn() {
        // Arrange
        // the docs' own passing example.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(reason) -> int.parse(reason)",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the bound payload to pass")
      }),
      it("accepts a match on Error(Nil) when there is no reason", fn() {
        // Arrange: dict.get has no reason to bind.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn get_count(counts: Dict(String, Int), name: String) -> Int {",
            "  case dict.get(counts, name) {",
            "    Ok(count) -> count",
            "    Error(Nil) -> 0",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with(dream_standards.default_rules())

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected Error(Nil) to pass every rule")
      }),
      it("tells the user to match Error(Nil) when there is no reason", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn get_count(counts: Dict(String, Int), name: String) -> Int {",
            "  case dict.get(counts, name) {",
            "    Ok(count) -> count",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> offense_messages()
        |> be_equal([
          "Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none",
        ])
        |> or_fail_with("Expected the message to name Error(Nil)")
      }),
      it("accepts a Nil body for Error(Nil), which drops no reason", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn forget(result: Result(Int, Nil)) -> Nil {",
            "  case result {",
            "    Ok(_) -> Nil",
            "    Error(Nil) -> Nil",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with(dream_standards.default_rules())

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected Error(Nil) with a Nil body to pass")
      }),
      it("passes a bare Error without a payload", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, Nil)) -> Int {",
            "  case result {",
            "    Error -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the bare Error to pass")
      }),
      it("passes a discard on a constructor that is not Error", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Ok(_) -> 0",
            "    Error(reason) -> int.parse(reason)",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the non-Error discard to pass")
      }),
      it("walks a concatenate pattern without reporting it", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn first_word(text: String) -> String {",
            "  case text {",
            "    \"abc\" <> rest -> rest",
            "    _ -> \"\"",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the concatenate pattern to pass")
      }),
      it("walks a bit string pattern without reporting it", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(bits: BitArray) -> Int {",
            "  case bits {",
            "    <<value>> -> 0",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the bit string pattern to pass")
      }),
      it("reports every discard inside labelled and shorthand fields", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub type Wrapper {",
            "  Wrapper(Result(Int, String), Int)",
            "}",
            "",
            "pub fn handle(value: Wrapper) -> Int {",
            "  case value {",
            "    Wrapper(reason: Error(_), count: 0) -> 1",
            "    Wrapper(Error(_), label:) -> 2",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(2)
        |> or_fail_with("Expected both variant discards to be reported")
      }),
      it("reports a labelled Error payload that is a discard", fn() {
        // Arrange
        // the labelled field still carries the pattern.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(reason: _) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the labelled discard to be reported")
      }),
      it("passes a shorthand Error payload with no pattern to inspect", fn() {
        // Arrange
        // the shorthand field carries no pattern, so the rule cannot
        // call it a discard.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(label:) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the shorthand payload to pass")
      }),
      it("walks string and float patterns without reporting them", fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn describe(value: Dynamic) -> String {",
            "  case value {",
            "    \"text\" -> \"string\"",
            "    1.5 -> \"float\"",
            "    _ -> \"other\"",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the string and float patterns to pass")
      }),
      it("reports every discard inside the kitchen sink and nothing else", fn() {
        // Arrange
        // the kitchen sink with the constant and let Error(_)
        // discards the reason-discard rule reports.
        let snapshot =
          snapshots.create_snapshot(kitchen_sink.get_discard_lines())

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(2)
        |> or_fail_with("Expected two discards: the let case and the constant")
      }),
      it("reports a discard inside a case that is itself a subject", fn() {
        // Arrange
        // the inner case stands in the outer case's subject. The
        // walk covers subjects, so the discard inside the inner case is
        // found.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  } {",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> have_length(1)
        |> or_fail_with("Expected the subject's discard to be reported")
      }),
      it("passes a Nil body, the Nil rule's shape", fn() {
        // Arrange
        // Error(_) -> Nil swallows the failure whole; the reason
        // rule stays quiet, the Nil rule takes it.
        let snapshot =
          snapshots.create_snapshot([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_error_reason_discard()])

        // Assert
        offenses
        |> be_empty()
        |> or_fail_with("Expected the Nil body to belong to the Nil rule")
      }),
    ]),
  ])
}
