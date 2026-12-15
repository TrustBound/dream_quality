//// The Lint.NoNestedCase rule: a case inside a case is factored into a
//// helper. The fixtures here are the embarrassments: the plan's example,
//// the cases that sit in subjects and guards, the callback that must not
//// fire, and a kitchen sink that walks every expression variant.

import dream_standards
import dream_standards/severity
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import glance
import gleam/list
import helpers/snapshots

pub fn tests() -> TestSuite {
  describe("Lint.NoNestedCase", [
    it("reports a case inside a clause body", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn grade(score: Int) -> String {",
          "  case score {",
          "    1 -> case score {",
          "      _ -> \"low\"",
          "    }",
          "    _ -> \"high\"",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected exactly one offense for the nested case")
    }),
    it("reports the inner case with the standard message", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn grade(score: Int) -> String {",
          "  case score {",
          "    1 -> case score {",
          "      _ -> \"low\"",
          "    }",
          "    _ -> \"high\"",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      snapshots.offense_messages(offenses)
      |> should
      |> be_equal(["case nested inside case, factor it into a helper"])
      |> or_fail_with("Expected the rule's standard message")
    }),
    it("attaches the file, rule, and default severity to the offense", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn grade(score: Int) -> String {",
          "  case score {",
          "    1 -> case score {",
          "      _ -> \"low\"",
          "    }",
          "    _ -> \"high\"",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.first(offenses)
      |> should
      |> be_equal(
        Ok(dream_standards.Offense(
          path: "test.gleam",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: inner_case_span(),
          message: "case nested inside case, factor it into a helper",
        )),
      )
      |> or_fail_with("Expected the offense to carry file, rule, and severity")
    }),
    it("reports a case in a clause guard", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn pick(input: Int) -> Int {",
          "  case input {",
          "    x if case x {",
          "      _ -> True",
          "    } -> x",
          "    _ -> 0",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected the guard case to be reported")
    }),
    it("reports a case in a case subject", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn pick(input: Int) -> Int {",
          "  case case input {",
          "    _ -> 1",
          "  } {",
          "    _ -> 2",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected the subject case to be reported")
    }),
    it("reports a case inside an anonymous function inside a clause", fn() {
      // Arrange: the traversal context does not reset at the anonymous
      // function boundary, so this is nested.
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn pick(input: Int) -> fn(Int) -> Int {",
          "  case input {",
          "    _ -> fn(x) {",
          "      case x {",
          "        _ -> 1",
          "      }",
          "    }",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected the callback case to be reported")
    }),
    it("reports a case nested in a constant", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub const nested = case 1 {",
          "  _ -> case 2 {",
          "    _ -> 1",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(1)
      |> or_fail_with("Expected the constant case to be reported")
    }),
    it("passes sibling cases in different functions", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn first(input: Int) -> Int {",
          "  case input {",
          "    _ -> 1",
          "  }",
          "}",
          "",
          "pub fn second(input: Int) -> Int {",
          "  case input {",
          "    _ -> 2",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected sibling cases to pass")
    }),
    it("passes a case in a callback argument outside any clause", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn run(f: fn(Int) -> Int, value: Int) -> Int {",
          "  f(value)",
          "}",
          "",
          "pub fn pick(input: Int) -> Int {",
          "  run(fn(x) {",
          "    case x {",
          "      _ -> 1",
          "    }",
          "  }, input)",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the callback case to pass")
    }),
    it("passes a case in a list literal at the top of a function", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn pick(input: Int) -> List(Int) {",
          "  [case input {",
          "    _ -> 1",
          "  }]",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the list case to pass")
    }),
    it("passes a single top-level case", fn() {
      // Arrange
      let snapshot =
        snapshots.snapshot_from_lines([
          "pub fn pick(input: Int) -> Int {",
          "  case input {",
          "    _ -> 1",
          "  }",
          "}",
        ])

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected a single case to pass")
    }),
    it("reports every nesting in the kitchen sink and nothing else", fn() {
      // Arrange: one module that walks every statement kind and every
      // expression variant of the walker. Three cases sit inside cases:
      // the constant's inner case, the subject case, and the guard case.
      let snapshot = snapshots.snapshot_from_lines(kitchen_sink_lines())

      // Act
      let offenses =
        dream_standards.run_rules([dream_standards.no_nested_case()], snapshot)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(3)
      |> or_fail_with(
        "Expected three nested cases: the constant, the subject, the guard",
      )
    }),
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

fn inner_case_span() -> glance.Span {
  // The inner `case score` starts at byte 61, at line 3 column 5, and
  // ends after the closing brace of the inner case on line 4.
  glance.Span(start: 61, end: 96)
}
