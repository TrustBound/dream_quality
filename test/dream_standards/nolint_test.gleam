//// The nolint suppressions: trailing scope, the honesty rules, and the
//// token-based scan that keeps string content and doc comments out.

import dream_standards
import dream_standards/severity
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{type AssertionResult, AssertionFailed, AssertionOk}
import dream_test/unit.{describe, it}
import glance
import gleam/list
import helpers/snapshots

/// Runs the default rule set over the lines and applies the suppressions,
/// the way lint_file does for one file.
fn lint_lines(lines: List(String)) -> List(dream_standards.Offense) {
  let snapshot = snapshots.snapshot_from_lines(lines)
  dream_standards.apply_suppressions(
    snapshot.source,
    snapshot.path,
    dream_standards.run_rules(dream_standards.default_rules(), snapshot),
    dream_standards.default_rules(),
  )
}

fn messages(offenses: List(dream_standards.Offense)) -> List(String) {
  list.map(offenses, fn(offense) { offense.message })
}

fn rules(offenses: List(dream_standards.Offense)) -> List(String) {
  list.map(offenses, fn(offense) { offense.rule })
}

pub fn tests() -> TestSuite {
  describe("nolint", [
    it("suppresses a finding whose span starts on the comment's line", fn() {
      // Arrange
      let lines = [
        "pub fn f(x: Int) -> Int {",
        "  case x {",
        "    1 -> case x { // nolint:Lint.NoNestedCase -- legacy shape",
        "      _ -> 2",
        "    }",
        "    _ -> 3",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with(
        "Expected the trailing nolint to suppress the nested case",
      )
    }),
    it("suppresses an Error discard on the comment's line", fn() {
      // Arrange
      let lines = [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorReasonDiscard -- legacy adapter",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the trailing nolint to suppress the discard")
    }),
    it("does not suppress a finding for a different rule", fn() {
      // Arrange: the nolint names NoErrorDiscard, the finding is a nested
      // case on the same line.
      let lines = [
        "pub fn f(result: Result(Result(Int, String), Nil)) -> Int {",
        "  case result {",
        "    Ok(inner) -> case inner { // nolint:Lint.NoErrorDiscard -- wrong rule",
        "      Error(_) -> 0",
        "      Ok(value) -> value",
        "    }",
        "    Error(Nil) -> 1",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert: the nested case survives, the discard on line 4 has no
      // nolint of its own, and the line-3 directive for NoErrorDiscard
      // suppressed nothing.
      messages(offenses)
      |> should
      |> be_equal([
        "case nested inside case, factor it into a helper",
        "Error payload discarded while recovering: bind it or pass the reason up",
        "stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 3",
      ])
      |> or_fail_with(
        "Expected the nested case to survive the wrong-rule nolint",
      )
    }),
    it("does not suppress a finding on a different line", fn() {
      // Arrange: the nolint sits on the first line, the finding on the last.
      let lines = [
        "pub fn f(x: Int) -> Int { // nolint:Lint.NoNestedCase -- wrong line",
        "  case x {",
        "    1 -> case x {",
        "      _ -> 2",
        "    }",
        "    _ -> 3",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert: the nested case survives, and the line-1 directive is
      // stale, no finding starts there.
      messages(offenses)
      |> should
      |> be_equal([
        "case nested inside case, factor it into a helper",
        "stale nolint suppression, no Lint.NoNestedCase offense starts on line 1",
      ])
      |> or_fail_with(
        "Expected the nested case to survive the wrong-line nolint",
      )
    }),
    it("reports a stale suppression as an offense", fn() {
      // Arrange: the nolint suppresses nothing, no finding starts on line 2.
      let lines = [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.NoErrorDiscard -- nothing here",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      all([
        rules(offenses)
          |> should
          |> be_equal(["nolint"])
          |> or_fail_with(
            "Expected the stale suppression to be a nolint offense",
          ),
        messages(offenses)
          |> should
          |> be_equal([
            "stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2",
          ])
          |> or_fail_with(
            "Expected the stale message to name the rule and line",
          ),
      ])
    }),
    it("reports an unknown rule as an offense", fn() {
      // Act
      let offenses =
        lint_lines([
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.Nope -- reason",
          "}",
        ])

      // Assert
      messages(offenses)
      |> should
      |> be_equal(["unknown rule Lint.Nope in nolint"])
      |> or_fail_with("Expected the unknown rule to be an offense")
    }),
    it("reports a missing reason as an offense", fn() {
      // Act: no `--` at all.
      let offenses =
        lint_lines([
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.NoErrorDiscard",
          "}",
        ])

      // Assert
      messages(offenses)
      |> should
      |> be_equal(["nolint needs a reason after --"])
      |> or_fail_with("Expected the missing reason to be an offense")
    }),
    it("reports an empty reason as an offense", fn() {
      // Act: the `--` is there, the reason is not.
      let offenses =
        lint_lines([
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.NoErrorDiscard -- ",
          "}",
        ])

      // Assert
      messages(offenses)
      |> should
      |> be_equal(["nolint needs a reason after --"])
      |> or_fail_with("Expected the empty reason to be an offense")
    }),
    it("reports a duplicate suppression and keeps the first", fn() {
      // Arrange: two directives for the same rule in one comment. The first
      // suppresses the discard; the second is a duplicate.
      let lines = [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorReasonDiscard -- first nolint:Lint.NoErrorReasonDiscard -- dupe",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      all([
        rules(offenses)
          |> should
          |> be_equal(["nolint"])
          |> or_fail_with("Expected the duplicate to be a nolint offense"),
        messages(offenses)
          |> should
          |> be_equal([
            "duplicate nolint suppression for Lint.NoErrorReasonDiscard",
          ])
          |> or_fail_with("Expected the duplicate message"),
      ])
    }),
    it("suppresses several rules from one comment", fn() {
      // Arrange: one comment, two directives, two findings on the line.
      let lines = [
        "pub fn f(result: Result(Result(Int, String), Nil)) -> Int {",
        "  case result {",
        "    Ok(inner) -> case inner { Error(_) -> 0 // nolint:Lint.NoNestedCase -- nested nolint:Lint.NoErrorReasonDiscard -- discard",
        "      Ok(value) -> value",
        "    }",
        "    Error(Nil) -> 1",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected both directives to suppress their finding")
    }),
    it("ignores nolint text inside a string", fn() {
      // Arrange: the string on line 2 carries nolint text, but it is a
      // string token, not a comment. The discard on line 4 has no comment.
      let lines = [
        "pub fn f(result: Result(Int, String)) -> String {",
        "  let marker = \"nolint:Lint.NoErrorDiscard -- not a comment\"",
        "  case result {",
        "    Error(_) -> marker",
        "    Ok(value) -> marker",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      messages(offenses)
      |> should
      |> be_equal([
        "Error payload discarded while recovering: bind it or pass the reason up",
      ])
      |> or_fail_with("Expected only the discard, the string is data")
    }),
    it("ignores nolint in a doc comment", fn() {
      // Arrange: /// is a doc comment, not a nolint site.
      let lines = [
        "/// nolint:Lint.NoErrorDiscard -- doc comments are not nolint sites",
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      messages(offenses)
      |> should
      |> be_equal([
        "Error payload discarded while recovering: bind it or pass the reason up",
      ])
      |> or_fail_with(
        "Expected only the discard, the doc comment is not a site",
      )
    }),
    it("ignores nolint in a module comment", fn() {
      // Arrange: //// is a module comment, not a nolint site.
      let lines = [
        "//// nolint:Lint.NoErrorDiscard -- module docs are not nolint sites",
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      messages(offenses)
      |> should
      |> be_equal([
        "Error payload discarded while recovering: bind it or pass the reason up",
      ])
      |> or_fail_with(
        "Expected only the discard, the module comment is not a site",
      )
    }),
    it("reads a directive that does not start the comment", fn() {
      // Arrange: the comment carries prose before the directive.
      let lines = [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // legacy adapter nolint:Lint.NoErrorReasonDiscard -- kept for now",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the directive mid-comment to suppress")
    }),
    it("suppresses a finding on the last line of the file", fn() {
      // Arrange: the directive is the last line, so the line walk reaches
      // its final line, and it is stale, nothing starts there.
      let lines = [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0",
        "    Ok(value) -> value",
        "  }",
        "}",
        "// nolint:Lint.NoErrorDiscard -- last line",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      messages(offenses)
      |> should
      |> be_equal([
        "Error payload discarded while recovering: bind it or pass the reason up",
        "stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 7",
      ])
      |> or_fail_with("Expected the discard and the stale last-line directive")
    }),
    it("survives an empty comment", fn() {
      // Arrange: a bare // is an empty comment token, not a directive.
      let lines = [
        "pub fn f(x: Int) -> Int {",
        "  //",
        "  1",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the empty comment to change nothing")
    }),
    it("appends stale and problem offenses after the rule findings", fn() {
      // Arrange: a surviving nested case finding plus a stale nolint on
      // another line.
      let lines = [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.NoErrorDiscard -- stale",
        "  case x {",
        "    1 -> case x {",
        "      _ -> 2",
        "    }",
        "    _ -> 3",
        "  }",
        "}",
      ]

      // Act
      let offenses = lint_lines(lines)

      // Assert
      rules(offenses)
      |> should
      |> be_equal(["Lint.NoNestedCase", "nolint"])
      |> or_fail_with("Expected the finding first, then the stale suppression")
    }),
    it("suppresses a host rule the defaults do not know", fn() {
      // Arrange: a host rule with its own name, running over the file. The
      // nolint scanner accepts the rule because the rule ran, and the
      // suppression removes its finding.
      let lines = [
        "pub fn f() -> Int {",
        "  1 // nolint:Host.NoTodo -- the host's own rule",
        "}",
      ]
      let snapshot = snapshots.snapshot_from_lines(lines)
      let host_rule =
        dream_standards.Rule(
          name: "Host.NoTodo",
          department: "Host",
          description: "The host's own rule: flag every constant one.",
          standards_url: "https://example.com/standards.md",
          default_severity: severity.Error,
          check: fn(_snapshot) {
            [
              dream_standards.Finding(
                span: glance.Span(start: 20, end: 21),
                message: "the host found something",
              ),
            ]
          },
        )
      let offenses =
        dream_standards.apply_suppressions(
          snapshot.source,
          snapshot.path,
          dream_standards.run_rules([host_rule], snapshot),
          [host_rule],
        )

      // Assert
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the host rule's suppression to hold")
    }),
    it("treats a suppression for a rule that did not run as inert", fn() {
      // Arrange: the only rule that runs is NoNestedCase. The file carries
      // a honest nolint for NoErrorDiscard and a discard the NoErrorDiscard
      // rule never ran to find: the directive is not stale, the rule was
      // never invited.
      let lines = [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorDiscard -- legacy adapter",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      let snapshot = snapshots.snapshot_from_lines(lines)
      let offenses =
        dream_standards.apply_suppressions(
          snapshot.source,
          snapshot.path,
          dream_standards.run_rules(
            [dream_standards.no_nested_case()],
            snapshot,
          ),
          [dream_standards.no_nested_case()],
        )

      // Assert: no finding, no stale suppression, no problem.
      list.length(offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the uninvited rule's suppression to be inert")
    }),
    it("suppresses through lint_file on a fixture", fn() {
      // Arrange: fixtures/nolint.gleam carries a module-prefix finding with
      // a trailing nolint on the same line.
      // Act
      let assert Ok(report) = dream_standards.lint_file("fixtures/nolint.gleam")

      // Assert
      list.length(report.offenses)
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the fixture's nolint to suppress its finding")
    }),
  ])
}

fn all(
  checks: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case checks {
    [] -> Ok(AssertionOk)
    [first, ..rest] -> continue_all(first, rest)
  }
}

fn continue_all(
  first: Result(AssertionResult, String),
  rest: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case first {
    Error(message) -> Error(message)
    // or_fail_with wraps a failed assertion in Ok, so the failure lives
    // inside the Ok: an AssertionFailed fails the test.
    Ok(AssertionFailed(failure)) -> Error(failure.message)
    Ok(_) -> all(rest)
  }
}
