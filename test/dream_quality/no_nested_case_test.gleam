//// The Lint.NoNestedCase rule: a case inside a case is factored into a
//// helper. The fixtures here are the embarrassments: the plan's example,
//// the cases that sit in subjects and guards, the callback that must not
//// fire, and a kitchen sink that walks every expression variant.

import dream_quality
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity
import dream_test/matchers.{
  be_empty, be_equal, have_length, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden
import fixtures/kitchen_sink
import fixtures/snapshots
import matchers/lint_with.{lint_with}
import matchers/problem_messages.{problem_messages}
import matchers/problem_spans.{problem_spans}

pub fn tests() -> TestSuite {
  describe("Lint.NoNestedCase", [
    it("reports a case inside a block in a clause body", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
          "pub fn grade(score: Int) -> String {",
          "  case score {",
          "    1 -> {",
          "      case score {",
          "        _ -> \"low\"",
          "      }",
          "    }",
          "    _ -> \"high\"",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.nested_message])
      |> or_fail_with("Expected the case in the block to count as nested")
    }),
    it("reports a nested case in a test module", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "grade_test",
          kind: dream_quality.Test,
          lines: [
            "pub fn grade_test() -> String {",
            "  case 1 {",
            "    1 -> case 2 {",
            "      _ -> \"low\"",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.nested_message])
      |> or_fail_with("Expected the rule to check test modules too")
    }),
    it("reports a case inside a clause body", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> have_length(1)
      |> or_fail_with("Expected exactly one problem for the nested case")
    }),
    it("reports the inner case with the standard message", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.nested_message])
      |> or_fail_with("Expected the rule's standard message")
    }),
    it("reports the inner case's span", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> problem_spans()
      |> be_equal([golden.get_inner_case_span()])
      |> or_fail_with("Expected the inner case's span, byte 61 to 96")
    }),
    it("attaches the file, rule, and default severity to the problem", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> be_equal([
        dream_quality.Problem(
          path: "test.gleam",
          rule: "Lint.NoNestedCase",
          severity: severity.Error,
          span: golden.get_inner_case_span(),
          line: 3,
          column: 10,
          message: golden.nested_message,
          code: "    1 -> case score {",
        ),
      ])
      |> or_fail_with("Expected the problem to carry file, rule, and severity")
    }),
    it("reports a case in a clause guard", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> have_length(1)
      |> or_fail_with("Expected the guard case to be reported")
    }),
    it("reports a case in a case subject", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
          "pub fn pick(input: Int) -> Int {",
          "  case case input {",
          "    _ -> 1",
          "  } {",
          "    _ -> 2",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> have_length(1)
      |> or_fail_with("Expected the subject case to be reported")
    }),
    it("reports a case inside an anonymous function inside a clause", fn() {
      // Arrange
      // the traversal context does not reset at the anonymous
      // function boundary, so this is nested.
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> have_length(1)
      |> or_fail_with("Expected the callback case to be reported")
    }),
    it("reports a case nested in a constant", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
          "pub const nested = case 1 {",
          "  _ -> case 2 {",
          "    _ -> 1",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> have_length(1)
      |> or_fail_with("Expected the constant case to be reported")
    }),
    it("passes sibling cases in different functions", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected sibling cases to pass")
    }),
    it("passes a case in a callback argument outside any clause", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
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
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the callback case to pass")
    }),
    it("passes a case in a list literal at the top of a function", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
          "pub fn pick(input: Int) -> List(Int) {",
          "  [case input {",
          "    _ -> 1",
          "  }]",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the list case to pass")
    }),
    it("passes a single top-level case", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
          "pub fn pick(input: Int) -> Int {",
          "  case input {",
          "    _ -> 1",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected a single case to pass")
    }),
    it("reports every nesting in the kitchen sink and nothing else", fn() {
      // Arrange
      // one module that walks every statement kind and every
      // expression variant of the walker. Three cases sit inside cases:
      // the constant's inner case, the subject case, and the guard case.
      let snapshot =
        snapshots.create_snapshot(kitchen_sink.get_nested_case_lines())

      // Act
      let problems =
        snapshot
        |> should
        |> lint_with([no_nested_case(max_depth: 1)])

      // Assert
      problems
      |> have_length(3)
      |> or_fail_with(
        "Expected three nested cases: the constant, the subject, the guard",
      )
    }),
  ])
}
