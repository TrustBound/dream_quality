//// The two Error-discard rules. Lint.NoErrorDiscard is the narrow,
//// dangerous shape: an unbound Error payload with a Nil body, the failure
//// swallowed whole. Lint.NoErrorReasonDiscard covers recovering while
//// throwing away the reason, Error(_) -> default_value. The clause body
//// decides which rule a discard belongs to.

import dream_standards
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import gleam/list
import helpers/snapshots

pub fn tests() -> TestSuite {
  describe("Error discards", [
    group("Lint.NoErrorDiscard", [
      it("reports Error(_) -> Nil", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the discard to be reported")
      }),
      it("reports Error(_reason) -> Nil", fn() {
        // Arrange: a named discard is still a discard.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_reason) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the named discard to be reported")
      }),
      it("reports the Nil-body discard with the standard message", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_discard()],
            snapshot,
          )

        // Assert
        snapshots.offense_messages(offenses)
        |> should
        |> be_equal([
          "Error payload discarded into a Nil body, the failure is swallowed: bind the reason or return it",
        ])
        |> or_fail_with("Expected the Nil-body message")
      }),
      it("passes a value body, the reason rule's shape", fn() {
        // Arrange: Error(_) -> 0 recovers with a value; the Nil rule stays
        // quiet, the reason rule takes it.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the value body to belong to the reason rule")
      }),
    ]),
    group("Lint.NoErrorReasonDiscard", [
      it("reports the docs' own example, Error(_) -> 0", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the discard to be reported")
      }),
      it("reports the discard with the standard message", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        snapshots.offense_messages(offenses)
        |> should
        |> be_equal([
          "Error payload discarded while recovering: bind it or pass the reason up",
        ])
        |> or_fail_with("Expected the rule's standard message")
      }),
      it("reports the discard even when the body re-throws", fn() {
        // Arrange: the reason is still lost between the pattern and the body.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Result(Int, String) {",
            "  case result {",
            "    Error(_) -> Error(InternalServerError(\"Database error\"))",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the discard to be reported")
      }),
      it("reports a qualified result.Error(_) discard", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: result.Result(Int, String)) -> Int {",
            "  case result {",
            "    result.Error(_) -> 0",
            "    result.Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the qualified discard to be reported")
      }),
      it("reports a discard inside a tuple pattern", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(pair: #(Result(Int, String), Int)) -> Int {",
            "  case pair {",
            "    #(Error(_), _) -> 0",
            "    #(Ok(value), _) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the tuple discard to be reported")
      }),
      it("reports a discard inside a list pattern", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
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
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the list discard to be reported")
      }),
      it("reports a discard inside an as pattern", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(_) as error -> 0",
            "    Ok(value) as ok -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the as-pattern discard to be reported")
      }),
      it("reports a discard inside a constant's case", fn() {
        // Arrange: a module with no functions at all.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub const count = case 1 {",
            "  Error(_) -> 0",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the constant discard to be reported")
      }),
      it("passes a bound payload", fn() {
        // Arrange: the docs' own passing example.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(reason) -> int.parse(reason)",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the bound payload to pass")
      }),
      it("passes a bare Error without a payload", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, Nil)) -> Int {",
            "  case result {",
            "    Error -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the bare Error to pass")
      }),
      it("passes a discard on a constructor that is not Error", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Ok(_) -> 0",
            "    Error(reason) -> int.parse(reason)",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the non-Error discard to pass")
      }),
      it("walks a concatenate pattern without reporting it", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn first_word(text: String) -> String {",
            "  case text {",
            "    \"abc\" <> rest -> rest",
            "    _ -> \"\"",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the concatenate pattern to pass")
      }),
      it("walks a bit string pattern without reporting it", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(bits: BitArray) -> Int {",
            "  case bits {",
            "    <<value>> -> 0",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the bit string pattern to pass")
      }),
      it("reports every discard inside labelled and shorthand fields", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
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
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected both variant discards to be reported")
      }),
      it("reports a labelled Error payload that is a discard", fn() {
        // Arrange: the labelled field still carries the pattern.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(reason: _) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the labelled discard to be reported")
      }),
      it("passes a shorthand Error payload with no pattern to inspect", fn() {
        // Arrange: the shorthand field carries no pattern, so the rule cannot
        // call it a discard.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Int, String)) -> Int {",
            "  case result {",
            "    Error(label:) -> 0",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the shorthand payload to pass")
      }),
      it("walks string and float patterns without reporting them", fn() {
        // Arrange
        let snapshot =
          snapshots.snapshot_from_lines([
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
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the string and float patterns to pass")
      }),
      it("reports every nesting in the kitchen sink and nothing else", fn() {
        // Arrange: the same kitchen sink as the NoNestedCase suite, plus an
        // Error(_) discard and a discard in a constant.
        let snapshot = snapshots.snapshot_from_lines(kitchen_sink_lines())

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected two discards: the let case and the constant")
      }),
      it("reports a discard inside a case that is itself a subject", fn() {
        // Arrange: the inner case stands in the outer case's subject. The
        // walk covers subjects, so the discard inside the inner case is
        // found.
        let snapshot =
          snapshots.snapshot_from_lines([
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
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the subject's discard to be reported")
      }),
      it("passes a Nil body, the Nil rule's shape", fn() {
        // Arrange: Error(_) -> Nil swallows the failure whole; the reason
        // rule stays quiet, the Nil rule takes it.
        let snapshot =
          snapshots.snapshot_from_lines([
            "pub fn handle(result: Result(Nil, String)) -> Nil {",
            "  case result {",
            "    Error(_) -> Nil",
            "    Ok(value) -> value",
            "  }",
            "}",
          ])

        // Act
        let offenses =
          dream_standards.run_rules(
            [dream_standards.no_error_reason_discard()],
            snapshot,
          )

        // Assert
        list.length(offenses)
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the Nil body to belong to the Nil rule")
      }),
    ]),
  ])
}

fn kitchen_sink_lines() -> List(String) {
  [
    "pub type Person {",
    "  Person(name: String)",
    "}",
    "",
    "pub const nested_constant = case 1 {",
    "  _ -> case 2 {",
    "    _ -> 1",
    "  }",
    "}",
    "",
    "pub const plain_constant = 42",
    "",
    "pub const discarded_constant = case 1 {",
    "  Error(_) -> 2",
    "}",
    "",
    "pub fn run_twice(f: fn(Int) -> Int, value: Int) -> Int {",
    "  f(value)",
    "}",
    "",
    "pub fn kitchen_sink(input: Int) -> Int {",
    "  let width = 8",
    "  let assigned = case input {",
    "    1 -> 2",
    "    _ -> 3",
    "  }",
    "  let asserted = case assigned {",
    "    _ -> {",
    "      assert assigned == assigned",
    "      assigned",
    "    }",
    "  }",
    "  let discarded = case assigned {",
    "    Error(_) -> 0",
    "    Ok(value) -> value",
    "  }",
    "  use doubled <- result.try(Ok(asserted))",
    "  let negated = -input",
    "  let flag = True",
    "  let negated_bool = !flag",
    "  let floated = 2.0",
    "  let panicked = case input {",
    "    _ -> panic(\"boom\")",
    "  }",
    "  let todoed = case input {",
    "    _ -> todo()",
    "  }",
    "  let todoed_with_message = case input {",
    "    _ -> todo(\"later\")",
    "  }",
    "  let tupled = #(1, 2)",
    "  let indexed = tupled.0",
    "  let listed = [1, 2, ..[]]",
    "  let plain_list = [3]",
    "  let base = Person(name: \"a\")",
    "  let constructed = Person(name: \"z\")",
    "  let shorthanded = Person(name:)",
    "  let updated = Person(..base, name: \"b\")",
    "  let shorthand_updated = Person(..base, name:)",
    "  let accessed = base.name",
    "  let called = run_twice(fn(x) { x + 1 }, 1)",
    "  let captured = run_twice(int.to_string(_), 1)",
    "  let captured_mid = run_twice(int.add(1, _), 1)",
    "  let bits = <<1:8, 2:size(width), 3:size(16)-unit(2), 4:bytes, 5:int, 6:float, 7:bits, 8:utf8, 9:utf16, 10:utf32, 11:utf8_codepoint, 12:utf16_codepoint, 13:utf32_codepoint, 14:signed, 15:unsigned, 16:big, 17:little, 18:native>>",
    "  let combined = 1 + 2",
    "  let text = \"a\" <> \"b\"",
    "  echo asserted",
    "  echo asserted \"label\"",
    "  let blocky = case input {",
    "    _ -> {",
    "      1",
    "    }",
    "  }",
    "  let in_list = [case input {",
    "    _ -> 1",
    "  }]",
    "  let nested_in_subject = case case input {",
    "    _ -> 1",
    "  } {",
    "    _ -> 2",
    "  }",
    "  let guarded = case input {",
    "    x if case x {",
    "      _ -> True",
    "    } -> x",
    "    _ -> 0",
    "  }",
    "  blocky",
    "}",
  ]
}
