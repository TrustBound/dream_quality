//// The nolint exceptions: a comment at the end of a line, the honesty rules, and the
//// token-based scan that keeps string content and doc comments out.

import dream_quality
import dream_quality/rules/code.{no_nested_case}
import dream_quality/rules/exceptions
import dream_quality/severity.{Off, Warn}
import dream_test/matchers.{be_empty, be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden
import fixtures/rule_sets.{get_checked_rules, get_core_rules}
import fixtures/rules.{host_no_todo_rule}
import fixtures/snapshots
import gleam/list
import matchers/problem_messages.{problem_messages}
import matchers/problem_rules.{problem_rules}
import matchers/problem_severities.{problem_severities}
import matchers/with_exceptions.{with_exceptions}

pub fn tests() -> TestSuite {
  describe("nolint", [
    it(
      "reports nothing about an exception when its rules are not in the list",
      fn() {
        // Arrange
        let snapshot =
          [
            "pub fn f(r: Result(Int, String)) -> Int {",
            "  // nolint:Lint.NoErrorDiscard -- stale",
            "  1",
            "}",
          ]
          |> snapshots.create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_core_rules())

        // Assert
        problems
        |> be_empty()
        |> or_fail_with(
          "Expected no problem without the rules of the exceptions",
        )
      },
    ),
    it("reports nothing for a rule of the exceptions that is off", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f(r: Result(Int, String)) -> Int {",
          "  // nolint:Lint.NoErrorDiscard -- stale",
          "  1",
          "}",
        ]
        |> snapshots.create_snapshot()
      let rules =
        list.append(get_core_rules(), [
          exceptions.unused() |> dream_quality.set_severity(Off),
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected no problem from a rule that is off")
    }),
    it("reports an unused exception at the severity of its rule", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f(r: Result(Int, String)) -> Int {",
          "  // nolint:Lint.NoErrorDiscard -- stale",
          "  1",
          "}",
        ]
        |> snapshots.create_snapshot()
      let rules =
        list.append(get_core_rules(), [
          exceptions.unused() |> dream_quality.set_severity(Warn),
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> problem_severities()
      |> be_equal([Warn])
      |> or_fail_with("Expected the severity of the rule")
    }),
    it("reports a missing reason without the rule of an unused exception", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f() -> Int {",
          "  // nolint:Lint.NoErrorDiscard",
          "  1",
          "}",
        ]
        |> snapshots.create_snapshot()
      let rules = list.append(get_core_rules(), [exceptions.no_reason()])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> problem_rules()
      |> be_equal(["Exceptions.NoReason"])
      |> or_fail_with("Expected only the rule that is in the list")
    }),
    it("covers a finding whose span starts on the comment's line", fn() {
      // Arrange
      let snapshot =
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
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the trailing nolint to cover the nested case")
    }),
    it("covers an Error discard on the comment's line", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0 // nolint:Lint.NoErrorDiscard -- legacy adapter",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the trailing nolint to cover the discard")
    }),
    it("covers the code line below a directive on its own line", fn() {
      // Arrange: the shape gleam format leaves, the directive above the
      // clause it covers.
      let snapshot =
        snapshots.create_snapshot([
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Ok(value) -> value",
          "    // nolint:Lint.NoErrorDiscard -- the caller reports it",
          "    Error(_) -> 0",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with("Expected the directive to cover the clause below it")
    }),
    it("skips blank lines and comments to reach the covered code", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot([
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Ok(value) -> value",
          "    // nolint:Lint.NoErrorDiscard -- the caller reports it",
          "",
          "    // the fallback is zero",
          "    Error(_) -> 0",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with("Expected the directive to reach past the gap")
    }),
    it("covers a function from above its doc comment", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "// nolint:Naming.NoModulePrefix -- the old API keeps its name",
            "/// Opens the pool.",
            "pub fn pool_open(size: Int) -> Int {",
            "  size",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with("Expected the directive to cover the documented function")
    }),
    it("covers only the first code line below its own line", fn() {
      // Arrange: the directive covers the Ok clause, the discard sits one
      // line further down.
      let snapshot =
        snapshots.create_snapshot([
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    // nolint:Lint.NoErrorDiscard -- aimed one line too high",
          "    Ok(value) -> value",
          "    Error(_) -> 0",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        golden.discard_message,
        "this exception covers no problem of Lint.NoErrorDiscard on line 4: remove it",
      ])
      |> or_fail_with(
        "Expected the discard to survive and the directive to be unused",
      )
    }),
    it("keeps a comment after code on its own line of code", fn() {
      // Arrange: the directive trails the Ok clause, so it does not reach
      // the discard on the next line.
      let snapshot =
        snapshots.create_snapshot([
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Ok(value) -> value // nolint:Lint.NoErrorDiscard -- wrong line",
          "    Error(_) -> 0",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        golden.discard_message,
        "this exception covers no problem of Lint.NoErrorDiscard on line 3: remove it",
      ])
      |> or_fail_with(
        "Expected a trailing directive to cover only its own line",
      )
    }),
    it("keeps a comment after a string of several lines on that line", fn() {
      // Arrange: the string ends on the directive's line, so the directive
      // trails code and does not reach the discard below.
      let snapshot =
        snapshots.create_snapshot([
          "pub fn f(result: Result(String, String)) -> String {",
          "  case load(result) {",
          "    Ok(value) -> value <> \"first",
          "second\" // nolint:Lint.NoErrorDiscard -- trails the string",
          "    Error(_) -> \"\"",
          "  }",
          "}",
        ])

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        golden.discard_message,
        "this exception covers no problem of Lint.NoErrorDiscard on line 4: remove it",
      ])
      |> or_fail_with(
        "Expected the directive to stay on the string's last line",
      )
    }),
    it(
      "reports two directives above one line for one rule as a duplicate",
      fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot([
            "pub fn f(result: Result(Int, String)) -> Int {",
            "  case load(result) {",
            "    Ok(value) -> value",
            "    // nolint:Lint.NoErrorDiscard -- first",
            "    // nolint:Lint.NoErrorDiscard -- second",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          "this exception repeats one for Lint.NoErrorDiscard on line 6: remove one of them",
        ])
        |> or_fail_with("Expected the second directive to be a duplicate")
      },
    ),
    it("does not cover a finding for a different rule", fn() {
      // Arrange
      // the nolint names NoErrorDiscard, the finding is a nested
      // case on the same line.
      let snapshot =
        [
          "pub fn f(result: Result(Result(Int, String), Nil)) -> Int {",
          "  case load(result) {",
          "    Ok(inner) -> case load(inner) { // nolint:Lint.NoErrorDiscard -- wrong rule",
          "      Error(_) -> 0",
          "      Ok(value) -> value",
          "    }",
          "    Error(Nil) -> 1",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        golden.nested_message,
        golden.discard_message,
        "this exception covers no problem of Lint.NoErrorDiscard on line 3: remove it",
      ])
      |> or_fail_with(
        "Expected the nested case to survive the wrong-rule nolint",
      )
    }),
    it("does not cover a finding on a different line", fn() {
      // Arrange
      // the nolint sits on the first line, the finding on the last.
      let snapshot =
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
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        golden.nested_message,
        "this exception covers no problem of Lint.NoNestedCase on line 1: remove it",
      ])
      |> or_fail_with(
        "Expected the nested case to survive the wrong-line nolint",
      )
    }),
    it("reports a unused exception as a problem", fn() {
      // Arrange
      // the nolint covers nothing, no finding starts on line 2.
      let snapshot =
        [
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.NoErrorDiscard -- nothing here",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_rules()
      |> be_equal(["Exceptions.Unused"])
      |> or_fail_with("Expected the unused exception to be a nolint problem")
    }),
    it("names the rule and line in the message of an unused exception", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.NoErrorDiscard -- nothing here",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        "this exception covers no problem of Lint.NoErrorDiscard on line 2: remove it",
      ])
      |> or_fail_with("Expected the message to name the rule and line")
    }),
    it("reports an unknown rule as a problem", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.Nope -- reason",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        "this exception names Lint.Nope, which is not a rule of the run: correct the name, or remove the exception",
      ])
      |> or_fail_with("Expected the unknown rule to be a problem")
    }),
    it("reports a missing reason as a problem", fn() {
      // Arrange: no `--` at all.
      let snapshot =
        [
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.NoErrorDiscard",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let result =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      result
      |> problem_messages()
      |> be_equal([
        "this exception for Lint.NoErrorDiscard has no reason: write why after --, such as // nolint:Lint.NoErrorDiscard -- the reason",
      ])
      |> or_fail_with("Expected the missing reason to be a problem")
    }),
    it("reports an empty reason as a problem", fn() {
      // Arrange: the `--` is there, the reason is not.
      let snapshot =
        [
          "pub fn f(x: Int) -> Int {",
          "  1 // nolint:Lint.NoErrorDiscard -- ",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let result =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      result
      |> problem_messages()
      |> be_equal([
        "this exception for Lint.NoErrorDiscard has no reason: write why after --, such as // nolint:Lint.NoErrorDiscard -- the reason",
      ])
      |> or_fail_with("Expected the empty reason to be a problem")
    }),
    it("reports a duplicate exception and keeps the first", fn() {
      // Arrange
      // two directives for the same rule in one comment. The first
      // covers the discard; the second is a duplicate.
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0 // nolint:Lint.NoErrorDiscard -- first nolint:Lint.NoErrorDiscard -- dupe",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_rules()
      |> be_equal(["Exceptions.Repeated"])
      |> or_fail_with("Expected the duplicate to be a nolint problem")
    }),
    it("names the duplicated rule in the message", fn() {
      // Arrange
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0 // nolint:Lint.NoErrorDiscard -- first nolint:Lint.NoErrorDiscard -- dupe",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        "this exception repeats one for Lint.NoErrorDiscard on line 3: remove one of them",
      ])
      |> or_fail_with("Expected the duplicate message")
    }),
    it("covers several rules from one comment", fn() {
      // Arrange
      // one comment, two directives, two findings on the line.
      let snapshot =
        [
          "pub fn f(result: Result(Result(Int, String), Nil)) -> Int {",
          "  case load(result) {",
          "    Ok(inner) -> case load(inner) { Error(_) -> 0 // nolint:Lint.NoNestedCase -- nested nolint:Lint.NoErrorDiscard -- discard",
          "      Ok(value) -> value",
          "    }",
          "    Error(Nil) -> 1",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected both directives to cover their finding")
    }),
    it("ignores nolint text inside a string", fn() {
      // Arrange
      // the string on line 2 carries nolint text, but it is a
      // string token, not a comment. The discard on line 4 has no comment.
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> String {",
          "  let marker = \"nolint:Lint.NoErrorDiscard -- not a comment\"",
          "  case load(result) {",
          "    Error(_) -> marker",
          "    Ok(value) -> marker",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with("Expected only the discard, the string is data")
    }),
    it("keeps the problem under a nolint word that has no colon", fn() {
      // Arrange
      // a directive needs the word nolint and a colon. Without the colon,
      // the comment is plain text: it hides nothing and is no problem.
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    // nolint Lint.NoErrorDiscard -- no colon",
          "    Error(_) -> 0",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with("Expected the discard, and no nolint problem")
    }),
    it("ignores nolint in a doc comment", fn() {
      // Arrange
      // /// is a doc comment, not a nolint site.
      let snapshot =
        [
          "/// nolint:Lint.NoErrorDiscard -- doc comments are not nolint sites",
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with(
        "Expected only the discard, the doc comment is not a site",
      )
    }),
    it("ignores nolint in a module comment", fn() {
      // Arrange
      // //// is a module comment, not a nolint site.
      let snapshot =
        [
          "//// nolint:Lint.NoErrorDiscard -- module docs are not nolint sites",
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with(
        "Expected only the discard, the module comment is not a site",
      )
    }),
    it("reads a directive that does not start the comment", fn() {
      // Arrange
      // the comment carries prose before the directive.
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0 // legacy adapter nolint:Lint.NoErrorDiscard -- kept for now",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the directive mid-comment to cover")
    }),
    it("covers a finding on the last line of the file", fn() {
      // Arrange
      // the directive is the last line, so the line walk reaches
      // its final line, and it is unused, nothing starts there.
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0",
          "    Ok(value) -> value",
          "  }",
          "}",
          "// nolint:Lint.NoErrorDiscard -- last line",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        golden.discard_message,
        "this exception covers no problem of Lint.NoErrorDiscard on line 7: remove it",
      ])
      |> or_fail_with("Expected the discard and the unused last-line directive")
    }),
    it("survives an empty comment", fn() {
      // Arrange
      // a bare // is an empty comment token, not a directive.
      let snapshot =
        [
          "pub fn f(x: Int) -> Int {",
          "  //",
          "  1",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the empty comment to change nothing")
    }),
    it("appends the problems of the exceptions after the rule findings", fn() {
      // Arrange
      // a surviving nested case finding plus a unused nolint on
      // another line.
      let snapshot =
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
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_rules()
      |> be_equal(["Lint.NoNestedCase", "Exceptions.Unused"])
      |> or_fail_with("Expected the finding first, then the unused exception")
    }),
    it("covers a host rule the defaults do not know", fn() {
      // Arrange
      // a host rule with its own name, running over the file. The
      // nolint scanner accepts the rule because the rule ran, and the
      // exception removes its finding.
      let snapshot =
        [
          "pub fn f() -> Int {",
          "  1 // nolint:Host.NoTodo -- the host's own rule",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions([host_no_todo_rule()])

      // Assert
      problems
      |> be_empty()
      |> or_fail_with("Expected the host rule's exception to hold")
    }),
    it("reports an exception for a rule that is not in the run", fn() {
      // Arrange: the only rule of the run is NoNestedCase. The tool has no
      // list of rules beside the run, so it cannot know the name
      // Lint.NoErrorDiscard, and a typo would look the same.
      let snapshot =
        [
          "pub fn f(result: Result(Int, String)) -> Int {",
          "  case load(result) {",
          "    Error(_) -> 0 // nolint:Lint.NoErrorDiscard -- legacy adapter",
          "    Ok(value) -> value",
          "  }",
          "}",
        ]
        |> snapshots.create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions([
          no_nested_case(max_depth: 1),
          exceptions.unknown_rule(),
        ])

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        "this exception names Lint.NoErrorDiscard, which is not a rule of the run: correct the name, or remove the exception",
      ])
      |> or_fail_with("Expected the name outside the run to be unknown")
    }),
    it("covers a problem in a file read from disk", fn() {
      // Arrange: fixtures/nolint.gleam carries a module-prefix finding with a
      // nolint on its own line above the function.
      let path = "fixtures/nolint.gleam"

      // Act
      let result = dream_quality.run_rules_on_file(path, get_core_rules())

      // Assert
      result
      |> should
      |> be_equal(golden.get_nolint_fixture_report())
      |> or_fail_with("Expected the fixture's nolint to cover its finding")
    }),
  ])
}
