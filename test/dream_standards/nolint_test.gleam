//// The nolint suppressions: trailing scope, the honesty rules, and the
//// token-based scan that keeps string content and doc comments out.

import dream_standards
import dream_test/matchers.{be_empty, be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden
import fixtures/rules.{host_no_todo_rule}
import fixtures/snapshots
import matchers/offense_messages.{offense_messages}
import matchers/offense_rules.{offense_rules}
import matchers/with_suppressions.{with_suppressions}

pub fn tests() -> TestSuite {
  describe("nolint", [
    it("suppresses a finding whose span starts on the comment's line", fn() {
      [
        "pub fn f(x: Int) -> Int {",
        "  case x {",
        "    1 -> case x { // nolint:Lint.NoNestedCase -- legacy shape",
        "      _ -> 2",
        "    }",
        "    _ -> 3",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> be_empty()
      |> or_fail_with(
        "Expected the trailing nolint to suppress the nested case",
      )
    }),
    it("suppresses an Error discard on the comment's line", fn() {
      [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorReasonDiscard -- legacy adapter",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> be_empty()
      |> or_fail_with("Expected the trailing nolint to suppress the discard")
    }),
    it("does not suppress a finding for a different rule", fn() {
      // Arrange: the nolint names NoErrorDiscard, the finding is a nested
      // case on the same line.
      [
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
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([
        golden.nested_message,
        golden.discard_message,
        "stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 3",
      ])
      |> or_fail_with(
        "Expected the nested case to survive the wrong-rule nolint",
      )
    }),
    it("does not suppress a finding on a different line", fn() {
      // Arrange: the nolint sits on the first line, the finding on the last.
      [
        "pub fn f(x: Int) -> Int { // nolint:Lint.NoNestedCase -- wrong line",
        "  case x {",
        "    1 -> case x {",
        "      _ -> 2",
        "    }",
        "    _ -> 3",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([
        golden.nested_message,
        "stale nolint suppression, no Lint.NoNestedCase offense starts on line 1",
      ])
      |> or_fail_with(
        "Expected the nested case to survive the wrong-line nolint",
      )
    }),
    it("reports a stale suppression as an offense", fn() {
      // Arrange: the nolint suppresses nothing, no finding starts on line 2.
      [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.NoErrorDiscard -- nothing here",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_rules()
      |> be_equal(["nolint"])
      |> or_fail_with("Expected the stale suppression to be a nolint offense")
    }),
    it("names the rule and line in the stale message", fn() {
      [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.NoErrorDiscard -- nothing here",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([
        "stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 2",
      ])
      |> or_fail_with("Expected the stale message to name the rule and line")
    }),
    it("reports an unknown rule as an offense", fn() {
      [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.Nope -- reason",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal(["unknown rule Lint.Nope in nolint"])
      |> or_fail_with("Expected the unknown rule to be an offense")
    }),
    it("reports a missing reason as an offense", fn() {
      // Act: no `--` at all.
      [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.NoErrorDiscard",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal(["nolint needs a reason after --"])
      |> or_fail_with("Expected the missing reason to be an offense")
    }),
    it("reports an empty reason as an offense", fn() {
      // Act: the `--` is there, the reason is not.
      [
        "pub fn f(x: Int) -> Int {",
        "  1 // nolint:Lint.NoErrorDiscard -- ",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal(["nolint needs a reason after --"])
      |> or_fail_with("Expected the empty reason to be an offense")
    }),
    it("reports a duplicate suppression and keeps the first", fn() {
      // Arrange: two directives for the same rule in one comment. The first
      // suppresses the discard; the second is a duplicate.
      [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorReasonDiscard -- first nolint:Lint.NoErrorReasonDiscard -- dupe",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_rules()
      |> be_equal(["nolint"])
      |> or_fail_with("Expected the duplicate to be a nolint offense")
    }),
    it("names the duplicated rule in the message", fn() {
      [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorReasonDiscard -- first nolint:Lint.NoErrorReasonDiscard -- dupe",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([
        "duplicate nolint suppression for Lint.NoErrorReasonDiscard",
      ])
      |> or_fail_with("Expected the duplicate message")
    }),
    it("suppresses several rules from one comment", fn() {
      // Arrange: one comment, two directives, two findings on the line.
      [
        "pub fn f(result: Result(Result(Int, String), Nil)) -> Int {",
        "  case result {",
        "    Ok(inner) -> case inner { Error(_) -> 0 // nolint:Lint.NoNestedCase -- nested nolint:Lint.NoErrorReasonDiscard -- discard",
        "      Ok(value) -> value",
        "    }",
        "    Error(Nil) -> 1",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> be_empty()
      |> or_fail_with("Expected both directives to suppress their finding")
    }),
    it("ignores nolint text inside a string", fn() {
      // Arrange: the string on line 2 carries nolint text, but it is a
      // string token, not a comment. The discard on line 4 has no comment.
      [
        "pub fn f(result: Result(Int, String)) -> String {",
        "  let marker = \"nolint:Lint.NoErrorDiscard -- not a comment\"",
        "  case result {",
        "    Error(_) -> marker",
        "    Ok(value) -> marker",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with("Expected only the discard, the string is data")
    }),
    it("ignores nolint in a doc comment", fn() {
      // Arrange: /// is a doc comment, not a nolint site.
      [
        "/// nolint:Lint.NoErrorDiscard -- doc comments are not nolint sites",
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with(
        "Expected only the discard, the doc comment is not a site",
      )
    }),
    it("ignores nolint in a module comment", fn() {
      // Arrange: //// is a module comment, not a nolint site.
      [
        "//// nolint:Lint.NoErrorDiscard -- module docs are not nolint sites",
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with(
        "Expected only the discard, the module comment is not a site",
      )
    }),
    it("reads a directive that does not start the comment", fn() {
      // Arrange: the comment carries prose before the directive.
      [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // legacy adapter nolint:Lint.NoErrorReasonDiscard -- kept for now",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> be_empty()
      |> or_fail_with("Expected the directive mid-comment to suppress")
    }),
    it("suppresses a finding on the last line of the file", fn() {
      // Arrange: the directive is the last line, so the line walk reaches
      // its final line, and it is stale, nothing starts there.
      [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0",
        "    Ok(value) -> value",
        "  }",
        "}",
        "// nolint:Lint.NoErrorDiscard -- last line",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_messages()
      |> be_equal([
        golden.discard_message,
        "stale nolint suppression, no Lint.NoErrorDiscard offense starts on line 7",
      ])
      |> or_fail_with("Expected the discard and the stale last-line directive")
    }),
    it("survives an empty comment", fn() {
      // Arrange: a bare // is an empty comment token, not a directive.
      [
        "pub fn f(x: Int) -> Int {",
        "  //",
        "  1",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> be_empty()
      |> or_fail_with("Expected the empty comment to change nothing")
    }),
    it("appends stale and problem offenses after the rule findings", fn() {
      // Arrange: a surviving nested case finding plus a stale nolint on
      // another line.
      [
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
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions(dream_standards.default_rules())
      |> offense_rules()
      |> be_equal(["Lint.NoNestedCase", "nolint"])
      |> or_fail_with("Expected the finding first, then the stale suppression")
    }),
    it("suppresses a host rule the defaults do not know", fn() {
      // Arrange: a host rule with its own name, running over the file. The
      // nolint scanner accepts the rule because the rule ran, and the
      // suppression removes its finding.
      [
        "pub fn f() -> Int {",
        "  1 // nolint:Host.NoTodo -- the host's own rule",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions([host_no_todo_rule()])
      |> be_empty()
      |> or_fail_with("Expected the host rule's suppression to hold")
    }),
    it("treats a suppression for a rule that did not run as inert", fn() {
      // Arrange: the only rule that runs is NoNestedCase. The file carries
      // a honest nolint for NoErrorDiscard and a discard the NoErrorDiscard
      // rule never ran to find: the directive is not stale, the rule was
      // never invited.
      [
        "pub fn f(result: Result(Int, String)) -> Int {",
        "  case result {",
        "    Error(_) -> 0 // nolint:Lint.NoErrorDiscard -- legacy adapter",
        "    Ok(value) -> value",
        "  }",
        "}",
      ]
      |> snapshots.snapshot_from_lines()
      |> should
      |> with_suppressions([dream_standards.no_nested_case()])
      |> be_empty()
      |> or_fail_with("Expected the uninvited rule's suppression to be inert")
    }),
    it("suppresses through lint_file on a fixture", fn() {
      // Act: fixtures/nolint.gleam carries a module-prefix finding with a
      // trailing nolint on the same line.
      dream_standards.lint_file("fixtures/nolint.gleam")
      |> should
      |> be_equal(golden.nolint_fixture_report())
      |> or_fail_with("Expected the fixture's nolint to suppress its finding")
    }),
  ])
}
