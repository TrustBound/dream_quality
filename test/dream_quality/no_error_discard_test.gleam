//// Lint.NoErrorDiscard: a `case` directly on a function call has a
//// pattern that drops the reason of an `Error`. The tests try to break the
//// claim from both sides: wrong code that looks right must give a report,
//// and correct code that looks wrong must give none.

import dream_quality
import dream_quality/rules/code.{no_error_discard}
import dream_quality/sample.{create_expected_problem, get_problems, run_rule}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/golden
import fixtures/kitchen_sink
import fixtures/snapshots
import glance.{Span}
import gleam/result
import matchers/have_problems.{have_problems}
import matchers/problem_spans.{problem_spans}

pub fn tests() -> TestSuite {
  describe("Lint.NoErrorDiscard", [
    group("a pattern that drops the reason of a call", [
      it("reports Error(_) in a test module", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample_with(
            name: "user_test",
            kind: dream_quality.Test,
            lines: [
              "pub fn get_user_id_test() -> Int {",
              "  case int.parse(\"7\") {",
              "    Ok(id) -> id",
              "    Error(_) -> 0",
              "  }",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the rule to check test modules too")
      }),
      it("reports Error(_) in a case directly on a call", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the dropped reason")
      }),
      it("reports Error(_reason), because a name with _ is still dropped", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    Error(_reason) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_reason) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the named discard")
      }),
      it("reports the pattern with a message that states only the fact", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the message of the rule")
      }),
      it("reports the Error pattern itself, not the case", fn() {
        // Arrange
        // The span is `Error(_)` on line 4.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> result.map(get_problems)
        |> should
        |> be_ok()
        |> problem_spans()
        |> be_equal([Span(start: 84, end: 92)])
        |> or_fail_with("Expected the span of the pattern")
      }),
      it("reports Error(_) -> Nil on a call whose reason is Nil", fn() {
        // Arrange
        // int.parse has no reason, and 6.1 still asks for Error(Nil).
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn show(text: String) -> Nil {",
            "  case int.parse(text) {",
            "    Ok(number) -> io.println(int.to_string(number))",
            "    Error(_) -> Nil",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> Nil",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected Error(_) where Error(Nil) belongs")
      }),
      it("reports a case on a pipe into a function", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case text |> parse {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the pipe to count as a call")
      }),
      it("reports a case on a pipe into a call with arguments", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case text |> parse_with(base: 10) {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the piped call")
      }),
      it("reports a case on a pipe into a function capture", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case text |> parse_with(_, 10) {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the piped capture")
      }),
      it("reports a reason that is logged in the pipe of the subject", fn() {
        // Arrange
        // 6.1: a case directly on a call names the reason, even after log_failure.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case load() |> log_failure {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the pipe that logs to still need a name")
      }),
      it("reports Error(_) inside Ok, in a case on a call", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case load() {",
            "    Ok(Error(_)) -> 0",
            "    Ok(Ok(number)) -> number",
            "    Error(reason) -> fail(reason)",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_)) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the inner reason")
      }),
      it("reports Error(_) inside a tuple, in a case on a call", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case load_pair() {",
            "    #(Error(_), _) -> 0",
            "    #(Ok(number), _) -> number",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_), _) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the reason in the tuple")
      }),
      it("reports Error(_) inside a list, in a case on a call", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case load_all() {",
            "    [Error(_), ..] -> 0",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_), ..] -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the reason in the list")
      }),
      it("reports Error(_) as the tail of a list, in a case on a call", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case load_all() {",
            "    [_, ..Error(_)] -> 0",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_)] -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the reason in the tail")
      }),
      it("reports Error(_) inside a constructor of another module", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case load() {",
            "    option.Some(Error(_)) -> 0",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_)) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the reason inside option.Some")
      }),
      it("reports Error(_) with a guard", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String, strict: Bool) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    Error(_) if strict -> 0",
            "    Error(reason) -> fail(reason)",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) if strict -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the guarded discard")
      }),
      it("reports Error(_) in one alternative of a clause", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(0) | Error(_) -> 0",
            "    Ok(number) -> number",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the discard in the alternative")
      }),
      it("reports _ next to Ok when no pattern names Error", fn() {
        // Arrange
        // Each Error of the call comes to the _.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "_ -> 0", message: golden.discard_message),
        ])
        |> or_fail_with("Expected the catch-all")
      }),
      it("reports _reason next to Ok when no pattern names Error", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    _reason -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "_reason -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the named catch-all")
      }),
      it("reports the catch-all pattern itself, not the case", fn() {
        // Arrange
        // The span is `_` on line 4.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> result.map(get_problems)
        |> should
        |> be_ok()
        |> problem_spans()
        |> be_equal([Span(start: 84, end: 85)])
        |> or_fail_with("Expected the span of the catch-all")
      }),
      it("reports _ next to Ok that has a guard", fn() {
        // Arrange
        // The _ gets each Error, and also the numbers below one.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) if number > 0 -> number",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "_ -> 0", message: golden.discard_message),
        ])
        |> or_fail_with("Expected the catch-all after a guard")
      }),
      it("reports only the pattern of the subject that is a call", fn() {
        // Arrange
        // `found` is a name, so its Error(_) gets no report.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String, found: Result(Int, String)) -> Int {",
            "  case parse(text), found {",
            "    Error(_), Error(_) -> 0",
            "    _, _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_), Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected one report, for the call")
      }),
      it("reports a case on a call that is itself a subject", fn() {
        // Arrange
        // The inner case is on a call. The outer _ has no Ok next to it.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case case parse(text) {",
            "    Error(_) -> 0",
            "    Ok(value) -> value",
            "  } {",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the inner case")
      }),
      it("reports Error(_) when Error is imported under another name", fn() {
        // Arrange
        // `Error as Failure` binds Failure. Error is still the one of Result.
        let snapshot =
          snapshots.create_kit_sample([
            "import level.{Error as Failure}",
            "",
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected the Result constructor")
      }),
    ]),
    group("correct code that looks wrong", [
      it("passes Error(_) as a name that is passed up", fn() {
        // Arrange
        // Part 1: the whole failure goes up.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Result(Int, String) {",
            "  case parse(text) {",
            "    Ok(number) -> Ok(number * 2)",
            "    Error(_) as failure -> failure",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the reason goes up")
      }),
      it("passes Error(_) in a case on a name that keeps the reason", fn() {
        // Arrange
        // Part 1: `found` still holds the reason.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn keep(found: Result(Int, String)) -> Result(Int, String) {",
            "  case found {",
            "    Ok(_) -> Ok(1)",
            "    Error(_) -> found",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name keeps the reason")
      }),
      it("passes _ next to Ok in a case on a name that keeps the reason", fn() {
        // Arrange
        // `found` holds the reason, so the _ loses nothing for good.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn count(found: Result(Int, String)) -> Int {",
            "  case found {",
            "    Ok(number) -> number",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name keeps the reason")
      }),
      it("passes Error(_) after the reason went to the log", fn() {
        // Arrange
        // Part 1 and 6.1: the Result has a name first.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  let found = parse(text)",
            "  log(found)",
            "  case found {",
            "    Ok(number) -> number",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the reason is in the log")
      }),
      it("passes a function that asks only if a Result failed", fn() {
        // Arrange
        // Part 1: the caller keeps the reason.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn has_failed(found: Result(value, reason)) -> Bool {",
            "  case found {",
            "    Ok(_) -> False",
            "    Error(_) -> True",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the caller keeps the reason")
      }),
      it(
        "passes Error(_) of a custom type with its own Error constructor",
        fn() {
          // Arrange
          // Part 1: the module declares Error, so it is not the one of Result.
          let snapshot =
            snapshots.create_kit_sample([
              "pub type Level {",
              "  Error(code: Int)",
              "  Warning",
              "}",
              "",
              "pub fn is_error() -> Bool {",
              "  case get_level() {",
              "    Error(_) -> True",
              "    Warning -> False",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for the own constructor")
        },
      ),
      it(
        "passes Error(_) when another module gives the Error constructor",
        fn() {
          // Arrange
          let snapshot =
            snapshots.create_kit_sample([
              "import level.{Error, Warning}",
              "",
              "pub fn is_error() -> Bool {",
              "  case get_level() {",
              "    Error(_) -> True",
              "    Warning -> False",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for the imported constructor")
        },
      ),
      it("passes Error(_) when an import names another constructor Error", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "import level.{Failure as Error}",
            "",
            "pub fn is_error() -> Bool {",
            "  case get_level() {",
            "    Error(_) -> True",
            "    _ -> False",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for the alias")
      }),
      it("passes _ next to Ok when the module has its own Ok constructor", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub type Check {",
            "  Ok(Int)",
            "  Bad",
            "}",
            "",
            "pub fn count() -> Int {",
            "  case run_check() {",
            "    Ok(number) -> number",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for the own Ok")
      }),
      it("passes Error(Nil), the pattern for a call with no reason", fn() {
        // Arrange
        // 6.1: with no reason, write Nil.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn get_count(counts: Dict(String, Int), name: String) -> Int {",
            "  case get(counts, name) {",
            "    Ok(count) -> count",
            "    Error(Nil) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for Error(Nil)")
      }),
      it("passes a reason that has a name and is used", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Result(Int, String) {",
            "  case parse(text) {",
            "    Ok(number) -> Ok(number)",
            "    Error(reason) -> Error(reason)",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for a named reason")
      }),
      it("passes a case that handles one reason and passes up the rest", fn() {
        // Arrange
        // 6.1: the correct example.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn load_port(path: String) -> Result(Int, SettingsError) {",
            "  case load_settings(path) {",
            "    Ok(settings) -> Ok(settings.port)",
            "    Error(FileMissing) -> Ok(3000)",
            "    Error(reason) -> Error(reason)",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for the example of 6.1")
      }),
      it("passes a variable next to Ok, which passes the reason on", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String) -> Int {",
            "  case parse(text) {",
            "    Ok(number) -> number",
            "    other -> recover(other)",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the variable keeps the reason")
      }),
      it("passes a lone _ on a call, which may not be a Result", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case run_job() {",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report without Ok")
      }),
      it("passes a case on a constructor, which calls nothing", fn() {
        // Arrange
        // `Wrapped(found)` makes a value, and `found` keeps the reason.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
            "  case Wrapped(found) {",
            "    Wrapped(Error(_)) -> found",
            "    Wrapped(Ok(_)) -> found",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for a constructor")
      }),
      it("passes a case on a pipe into a constructor", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
            "  case found |> Wrapped {",
            "    Wrapped(Error(_)) -> found",
            "    Wrapped(Ok(_)) -> found",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for a piped constructor")
      }),
      it("passes a case on a pipe into a constructor of another module", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
            "  case found |> box.Wrapped {",
            "    box.Wrapped(Error(_)) -> found",
            "    box.Wrapped(Ok(_)) -> found",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for a qualified constructor")
      }),
      it("passes a case on a pipe into a captured constructor", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
            "  case found |> Pair(_, 1) {",
            "    Pair(Error(_), _) -> found",
            "    Pair(Ok(_), _) -> found",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for a captured constructor")
      }),
      it("passes a qualified Error pattern, which may be another type", fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn is_error() -> Bool {",
            "  case get_level() {",
            "    level.Error(_) -> True",
            "    _ -> False",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for level.Error")
      }),
      it("passes patterns of strings, numbers, lists and bits on a call", fn() {
        // Arrange
        // The walk enters each kind of pattern and finds no Error.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run() -> Int {",
            "  case read() {",
            "    <<_, rest:bits>> -> 0",
            "    _ -> 1",
            "  }",
            "  case read_text() {",
            "    \"a\" <> rest -> 1",
            "    \"b\" -> 2",
            "    _ -> 3",
            "  }",
            "  case read_number() {",
            "    1 -> 1",
            "    1.5 -> 2",
            "    number -> number",
            "  }",
            "  case read_list() {",
            "    [first, ..rest] -> first",
            "    [] -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for patterns with no Error")
      }),
    ]),
    group("the limits of the claim", [
      it("leaves a catch-all alone when a pattern names Error", fn() {
        // Arrange
        // The claim covers _ only when no pattern names Error. This _ drops
        // the other reasons, and a reader must find that.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn load_port(path: String) -> Int {",
            "  case load_settings(path) {",
            "    Ok(settings) -> settings.port",
            "    Error(FileMissing) -> 3000",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the claim leaves this out")
      }),
      it("leaves a catch-all alone in a case on two subjects", fn() {
        // Arrange
        // With two subjects, a _ can stand for the subject that is not the call.
        let snapshot =
          snapshots.create_kit_sample([
            "pub fn run(text: String, strict: Bool) -> Int {",
            "  case parse(text), strict {",
            "    Ok(number), _ -> number",
            "    _, _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the claim needs one subject")
      }),
      it("finds the one discard on a call in the kitchen sink", fn() {
        // Arrange
        // The kitchen sink has each kind of expression. Its constant case is on
        // no call, so only the case on load(assigned) counts.
        let snapshot =
          snapshots.create_kit_sample(kitchen_sink.get_discard_lines())

        // Act
        let problems =
          snapshot
          |> run_rule(no_error_discard())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "Error(_) -> 0",
            message: golden.discard_message,
          ),
        ])
        |> or_fail_with("Expected only the case on a call")
      }),
    ]),
  ])
}
