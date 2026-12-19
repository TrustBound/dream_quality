//// The nolint exceptions at three levels, a line, a definition and a file,
//// the honesty rules, and the token-based scan that keeps string content
//// and doc comments out.

import dream_quality.{
  Source, run_rules_on_file, set_exceptions_allowed, set_severity,
}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import dream_quality/rules/exceptions.{
  get_exception_rules, no_reason, unknown_rule, unused,
}
import dream_quality/severity.{Off, Warn}
import dream_test/matchers.{be_empty, be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/definition_sources.{get_discard_function, get_nested_function}
import fixtures/golden.{
  discard_message, load_nolint_fixture_report, nested_message,
}
import fixtures/rule_sets.{get_checked_rules, get_core_rules}
import fixtures/rules.{host_no_todo_rule}
import fixtures/snapshots.{create_snapshot, create_snapshot_with}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{append, drop, flatten, take}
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
          |> create_snapshot()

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
        |> create_snapshot()
      let rules =
        append(get_core_rules(), [
          unused() |> set_severity(Off),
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
        |> create_snapshot()
      let rules =
        append(get_core_rules(), [
          unused() |> set_severity(Warn),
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
        |> create_snapshot()
      let rules = append(get_core_rules(), [no_reason()])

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        create_snapshot([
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
        create_snapshot([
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
        create_snapshot_with(name: "pool", kind: Source, lines: [
          "// nolint:Naming.NoModulePrefix -- the old API keeps its name",
          "/// Opens the pool.",
          "pub fn pool_open(size: Int) -> Int {",
          "  size",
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
      |> or_fail_with("Expected the directive to cover the documented function")
    }),
    it("covers only the first code line below its own line", fn() {
      // Arrange: the directive covers the Ok clause, the discard sits one
      // line further down.
      let snapshot =
        create_snapshot([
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
        discard_message,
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
        create_snapshot([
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
        discard_message,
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
        create_snapshot([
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
        discard_message,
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
          create_snapshot([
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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        discard_message,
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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([discard_message])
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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([discard_message])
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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([discard_message])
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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([discard_message])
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
        |> create_snapshot()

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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        discard_message,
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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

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
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions([
          no_nested_case(max_depth: 1),
          unknown_rule(),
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
      let result = run_rules_on_file(path, create_valid_rules(get_core_rules()))

      // Assert
      result
      |> should
      |> be_equal(load_nolint_fixture_report())
      |> or_fail_with("Expected the fixture's nolint to cover its finding")
    }),
    it(
      "covers each problem of its rule in the function below a definition exception",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            ["// nolint-definition:Lint.NoNestedCase -- the old parser"],
            get_nested_function("parse"),
          ])
          |> create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([])
        |> or_fail_with(
          "Expected the nested case in the function to be covered",
        )
      },
    ),
    it("does not cover a problem in the next function", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoNestedCase -- the old parser"],
          get_nested_function("parse"),
          [""],
          get_nested_function("grade"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([nested_message])
      |> or_fail_with("Expected the next function to keep its problem")
    }),
    it("does not cover a problem in the function above", fn() {
      // Arrange
      let snapshot =
        flatten([
          get_nested_function("grade"),
          ["", "// nolint-definition:Lint.NoNestedCase -- the old parser"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([nested_message])
      |> or_fail_with("Expected the function above to keep its problem")
    }),
    it("does not cover a problem of another rule in its function", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoErrorDiscard -- the old reader"],
          get_discard_function("read"),
          [""],
          get_nested_function("grade"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([nested_message])
      |> or_fail_with("Expected only the rule of the exception to be covered")
    }),
    it("covers a function from above its doc comment and its attribute", fn() {
      // Arrange
      let snapshot =
        flatten([
          [
            "// nolint-definition:Lint.NoNestedCase -- the old parser",
            "/// Parses.",
            "@deprecated(\"use grade\")",
          ],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with(
        "Expected the exception to reach the function past the doc comment and the attribute",
      )
    }),
    it("covers the function when it follows the name of the function", fn() {
      // Arrange
      let snapshot =
        flatten([
          [
            "pub fn parse(x: Int) -> Int { // nolint-definition:Lint.NoNestedCase -- the old parser",
          ],
          drop(get_nested_function("parse"), 1),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with(
        "Expected a comment on the first line to cover the function",
      )
    }),
    it("covers nothing from inside a function", fn() {
      // Arrange
      let snapshot =
        flatten([
          take(get_nested_function("parse"), 2),
          ["    // nolint-definition:Lint.NoNestedCase -- inside"],
          drop(get_nested_function("parse"), 2),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception for Lint.NoNestedCase is not before a function, type or constant, so it covers nothing: put it on the line before the definition, or use nolint: for one line",
      ])
      |> or_fail_with(
        "Expected an exception inside a function to cover nothing",
      )
    }),
    it("covers nothing from the last line of a function", fn() {
      // Arrange
      let snapshot =
        flatten([
          take(get_nested_function("parse"), 7),
          ["} // nolint-definition:Lint.NoNestedCase -- after"],
          ["", "pub fn grade() -> Int {", "  1", "}"],
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception for Lint.NoNestedCase is not before a function, type or constant, so it covers nothing: put it on the line before the definition, or use nolint: for one line",
      ])
      |> or_fail_with(
        "Expected a comment on the closing brace not to cover the next function",
      )
    }),
    it("covers nothing before an import", fn() {
      // Arrange
      let snapshot =
        flatten([
          [
            "// nolint-definition:Lint.NoNestedCase -- the import",
            "import gleam/int",
            "",
          ],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception for Lint.NoNestedCase is not before a function, type or constant, so it covers nothing: put it on the line before the definition, or use nolint: for one line",
      ])
      |> or_fail_with("Expected an exception before an import to cover nothing")
    }),
    it("covers nothing at the end of the file", fn() {
      // Arrange
      let snapshot =
        flatten([
          get_nested_function("parse"),
          ["", "// nolint-definition:Lint.NoNestedCase -- the end"],
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception for Lint.NoNestedCase is not before a function, type or constant, so it covers nothing: put it on the line before the definition, or use nolint: for one line",
      ])
      |> or_fail_with(
        "Expected an exception with no definition after it to cover nothing",
      )
    }),
    it("names the lines of a definition exception that covers no problem", fn() {
      // Arrange
      let snapshot =
        [
          "// nolint-definition:Lint.NoNestedCase -- a type",
          "pub type Grade {",
          "  High",
          "  Low",
          "}",
        ]
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        "this exception covers no problem of Lint.NoNestedCase on lines 2 to 5: remove it",
      ])
      |> or_fail_with("Expected the lines of the type")
    }),
    it("names the line of a constant that a definition exception covers", fn() {
      // Arrange
      let snapshot =
        [
          "// nolint-definition:Lint.NoNestedCase -- a constant",
          "pub const most = 3",
        ]
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        "this exception covers no problem of Lint.NoNestedCase on lines 2 to 2: remove it",
      ])
      |> or_fail_with("Expected the line of the constant")
    }),
    it(
      "covers each problem of its rule in the file with a file exception",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            ["// nolint-file:Lint.NoNestedCase -- generated code", ""],
            get_nested_function("parse"),
            [""],
            get_nested_function("grade"),
          ])
          |> create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([])
        |> or_fail_with("Expected every nested case of the file to be covered")
      },
    ),
    it("does not cover a problem of another rule in the file", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-file:Lint.NoNestedCase -- generated code", ""],
          get_nested_function("parse"),
          [""],
          get_discard_function("read"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([discard_message])
      |> or_fail_with("Expected the other rule to keep its problem")
    }),
    it(
      "covers the problems above a file exception at the end of the file",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            get_nested_function("parse"),
            ["", "// nolint-file:Lint.NoNestedCase -- generated code"],
          ])
          |> create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([])
        |> or_fail_with(
          "Expected a file exception to cover the whole file from any place",
        )
      },
    ),
    it("names the lines of a file exception that covers no problem", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-file:Lint.NoErrorDiscard -- generated code"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception covers no problem of Lint.NoErrorDiscard on lines 1 to 9: remove it",
      ])
      |> or_fail_with("Expected the lines of the whole file")
    }),
    it(
      "reports a line exception inside a file exception of the same rule",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            ["// nolint-file:Lint.NoNestedCase -- generated code"],
            take(get_nested_function("parse"), 2),
            ["    1 -> case x { // nolint:Lint.NoNestedCase -- again"],
            drop(get_nested_function("parse"), 3),
          ])
          |> create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          "this exception repeats one for Lint.NoNestedCase on line 1: remove one of them",
        ])
        |> or_fail_with(
          "Expected the second exception of the rule to be repeated",
        )
      },
    ),
    it(
      "reports a definition exception inside a file exception of the same rule",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            [
              "// nolint-file:Lint.NoNestedCase -- generated code",
              "// nolint-definition:Lint.NoNestedCase -- again",
            ],
            get_nested_function("parse"),
          ])
          |> create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          "this exception repeats one for Lint.NoNestedCase on line 1: remove one of them",
        ])
        |> or_fail_with("Expected the definition exception to be repeated")
      },
    ),
    it("keeps a definition exception and a file exception of two rules", fn() {
      // Arrange
      let snapshot =
        flatten([
          [
            "// nolint-file:Lint.NoErrorDiscard -- generated code",
            "// nolint-definition:Lint.NoNestedCase -- the old parser",
          ],
          get_nested_function("parse"),
          [""],
          get_discard_function("read"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with("Expected each exception to cover its own rule")
    }),
    it("keeps a definition exception for each of two functions", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoNestedCase -- the old parser"],
          get_nested_function("parse"),
          ["", "// nolint-definition:Lint.NoNestedCase -- the old grader"],
          get_nested_function("grade"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with("Expected two exceptions for two functions not to repeat")
    }),
    it("asks for the reason with the word of a file exception", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-file:Lint.NoNestedCase"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception for Lint.NoNestedCase has no reason: write why after --, such as // nolint-file:Lint.NoNestedCase -- the reason",
      ])
      |> or_fail_with("Expected the example to use nolint-file:")
    }),
    it("reports an unknown rule in a definition exception", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoSuchRule -- typo"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception names Lint.NoSuchRule, which is not a rule of the run: correct the name, or remove the exception",
      ])
      |> or_fail_with("Expected the unknown rule")
    }),
    it("does not read a level with a wrong word as an exception", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-files:Lint.NoNestedCase -- typo"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([nested_message])
      |> or_fail_with("Expected nolint-files: to cover nothing")
    }),
    it("keeps the word nolint inside a reason", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoNestedCase -- the nolint docs say so"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with(
        "Expected the reason to keep the word and the exception to cover the function",
      )
    }),
    it(
      "names the line of a type alias that a definition exception covers",
      fn() {
        // Arrange
        let snapshot =
          [
            "// nolint-definition:Lint.NoNestedCase -- an alias",
            "pub type Grades =",
            "  List(Int)",
          ]
          |> create_snapshot()

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(get_checked_rules())

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          "this exception covers no problem of Lint.NoNestedCase on lines 2 to 3: remove it",
        ])
        |> or_fail_with("Expected the lines of the type alias")
      },
    ),
    it("asks for the reason with the word of a definition exception", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoNestedCase"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "this exception for Lint.NoNestedCase has no reason: write why after --, such as // nolint-definition:Lint.NoNestedCase -- the reason",
      ])
      |> or_fail_with("Expected the example to use nolint-definition:")
    }),
    it("covers only the first function after an attribute", fn() {
      // Arrange
      let snapshot =
        flatten([
          [
            "// nolint-definition:Lint.NoNestedCase -- the old parser",
            "@deprecated(\"use grade\")",
          ],
          get_nested_function("parse"),
          [""],
          get_nested_function("grade"),
          ["", "pub const most = 3"],
        ])
        |> create_snapshot()

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(get_checked_rules())

      // Assert
      problems
      |> problem_messages()
      |> be_equal([nested_message])
      |> or_fail_with(
        "Expected the function after the attribute, and no later one, to be covered",
      )
    }),
    it(
      "keeps the problem under an exception that its rule does not allow",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            take(get_nested_function("parse"), 2),
            ["    1 -> case x { // nolint:Lint.NoNestedCase -- please"],
            drop(get_nested_function("parse"), 3),
          ])
          |> create_snapshot()
        let rules = [
          no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
          no_error_discard(),
          ..get_exception_rules()
        ]

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(rules)

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          nested_message,
          "Lint.NoNestedCase allows no exception in these standards, so this comment hides nothing: remove it, and change the code",
        ])
        |> or_fail_with(
          "Expected the problem to stay and the comment to be a problem of the rule",
        )
      },
    ),
    it(
      "keeps the problems under a file exception that its rule does not allow",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            ["// nolint-file:Lint.NoNestedCase -- generated"],
            get_nested_function("parse"),
            [""],
            get_nested_function("grade"),
          ])
          |> create_snapshot()
        let rules = [
          no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
          no_error_discard(),
          ..get_exception_rules()
        ]

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(rules)

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          nested_message,
          nested_message,
          "Lint.NoNestedCase allows no exception in these standards, so this comment hides nothing: remove it, and change the code",
        ])
        |> or_fail_with("Expected a file exception to hide nothing")
      },
    ),
    it(
      "reports a forbidden exception with the rules of the exceptions off",
      fn() {
        // Arrange
        let snapshot =
          flatten([
            ["// nolint-definition:Lint.NoNestedCase -- please"],
            get_nested_function("parse"),
          ])
          |> create_snapshot()
        let rules = [
          no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
        ]

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(rules)

        // Assert
        problems
        |> problem_messages()
        |> be_equal([
          nested_message,
          "Lint.NoNestedCase allows no exception in these standards, so this comment hides nothing: remove it, and change the code",
        ])
        |> or_fail_with("Expected the rule itself to report the comment")
      },
    ),
    it(
      "reports each comment of a strict rule, also one inside a file exception",
      fn() {
        // Arrange
        let snapshot =
          create_snapshot([
            "// nolint-file:Lint.NoNestedCase -- please",
            "",
            "// nolint-definition:Lint.NoNestedCase -- please",
            ..get_nested_function("parse")
          ])
        let rules = [
          no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
          ..get_exception_rules()
        ]

        // Act
        let problems =
          snapshot
          |> should
          |> with_exceptions(rules)

        // Assert
        problems
        |> problem_rules()
        |> be_equal([
          "Lint.NoNestedCase",
          "Lint.NoNestedCase",
          "Lint.NoNestedCase",
        ])
        |> or_fail_with(
          "Expected the rule to report the code and both comments, and no repeat",
        )
      },
    ),
    it("still reports a repeat for a rule that allows exceptions", fn() {
      // Arrange
      let snapshot =
        create_snapshot([
          "// nolint-file:Lint.NoNestedCase -- please",
          "",
          "// nolint-definition:Lint.NoNestedCase -- please",
          ..get_nested_function("parse")
        ])
      let rules = [no_nested_case(max_depth: 1), ..get_exception_rules()]

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> problem_rules()
      |> be_equal(["Exceptions.Repeated"])
      |> or_fail_with("Expected an allowed rule to still report the repeat")
    }),
    it("reports a forbidden exception at the severity of its rule", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoNestedCase -- please"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()
      let rules = [
        no_nested_case(max_depth: 1)
        |> set_exceptions_allowed(False)
        |> set_severity(Warn),
      ]

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> problem_severities()
      |> be_equal([Warn, Warn])
      |> or_fail_with("Expected the severity of the rule for both problems")
    }),
    it("still covers the problems of a rule that allows exceptions", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoErrorDiscard -- the old reader"],
          get_discard_function("read"),
          ["", "// nolint-definition:Lint.NoNestedCase -- please"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()
      let rules = [
        no_nested_case(max_depth: 1) |> set_exceptions_allowed(False),
        no_error_discard(),
        ..get_exception_rules()
      ]

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> problem_messages()
      |> be_equal([
        nested_message,
        "Lint.NoNestedCase allows no exception in these standards, so this comment hides nothing: remove it, and change the code",
      ])
      |> or_fail_with("Expected only the strict rule to refuse its exception")
    }),
    it("reports nothing for a forbidden exception of a rule that is off", fn() {
      // Arrange
      let snapshot =
        flatten([
          ["// nolint-definition:Lint.NoNestedCase -- please"],
          get_nested_function("parse"),
        ])
        |> create_snapshot()
      let rules = [
        no_nested_case(max_depth: 1)
          |> set_exceptions_allowed(False)
          |> set_severity(Off),
        ..get_exception_rules()
      ]

      // Act
      let problems =
        snapshot
        |> should
        |> with_exceptions(rules)

      // Assert
      problems
      |> problem_messages()
      |> be_equal([])
      |> or_fail_with("Expected no problem from a rule that skipped the file")
    }),
  ])
}
