//// The fixes in the output of a run: the terminal and the agent reporter
//// say how many problems have a fix and what to run, and the agent
//// reporter shows each fix with its edits.

import dream_quality.{
  type Problem, Edit, Fix, Problem, ProblemFix, Safe, Suggestion, Unsafe,
}
import dream_quality/reporter.{
  create_agent_reporter, create_terminal_reporter, format_result,
}
import dream_quality/result.{
  type RunResult, create_run_result, set_fixes, set_quiet,
}
import dream_quality/severity.{Error}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import glance.{Span}
import gleam/option.{None}
import snippets/doc/fixed_run.{create_fixed_run, get_fix_titles}

pub fn tests() -> TestSuite {
  describe("fixes in the output", [
    it("gives the title of the fix of the snippet fixed_run", fn() {
      // Arrange
      let run = create_fixed_run()

      // Act
      let titles = get_fix_titles(run)

      // Assert
      titles
      |> should
      |> be_equal(["Count cents"])
      |> or_fail_with("Expected the title of the fix")
    }),
    it("counts each kind of fix with what to run, in the terminal", fn() {
      // Arrange
      let run = create_three_kinds_run()

      // Act
      let output = format_result(create_terminal_reporter(), run)

      // Assert
      output
      |> should
      |> be_equal(
        "Shop.Total, 3 errors\nsrc/cart.gleam:2:3: [Shop.Total] total is a Float\nsrc/cart.gleam:3:3: [Shop.Total] total is a Float\nsrc/cart.gleam:4:3: [Shop.Total] total is a Float\n\nFixes: 1 problem with a safe fix: run fix; 1 problem with an unsafe fix: run fix --unsafe; 1 problem with suggestions: fix lists them.\n3 problems.",
      )
      |> or_fail_with("Expected one line with each kind")
    }),
    it("shows each fix of a problem, in the agent output", fn() {
      // Arrange
      let run = create_three_kinds_run()

      // Act
      let output = format_result(create_agent_reporter(), run)

      // Assert
      output
      |> should
      |> be_equal(
        "Shop.Total, 3 errors\n- src/cart.gleam:2:3: total is a Float\n  code: total: Float,\n  fix: Count cents (safe, fix makes it), edits: src/cart.gleam bytes 10-15 \"Int\"\n- src/cart.gleam:3:3: total is a Float\n  code: total: Float,\n  fix: Count cents (unsafe, the type changes, fix --unsafe makes it), edits: src/cart.gleam bytes 30-35 \"Int\"; src/shop.gleam bytes 0-0 \"// \\\"cents\\\"\\n\"\n- src/cart.gleam:4:3: total is a Float\n  code: total: Float,\n  fix: Count cents (suggestion, fix lists its --choose place), edits: src/cart.gleam bytes 50-55 \"Int\"\n  fix: Count tenths (suggestion, fix lists its --choose place), edits: src/cart.gleam bytes 50-55 \"Tenths\"\nFixes: 1 problem with a safe fix: run fix; 1 problem with an unsafe fix: run fix --unsafe; 1 problem with suggestions: fix lists them.\nResult: 3 problems, exit code 1.",
      )
      |> or_fail_with("Expected each fix after its problem")
    }),
    it("leaves out the fix of a problem that the run does not show", fn() {
      // Arrange
      let hidden = create_problem(line: 9, start: 90)
      let run =
        create_run_result(rules: [], problems: [], diagnostics: [])
        |> set_fixes([
          ProblemFix(
            problem: hidden,
            fix: Fix(title: "Count cents", safety: Safe, edits: []),
          ),
        ])
        |> set_quiet(True)

      // Act
      let output = format_result(create_terminal_reporter(), run)

      // Assert
      output
      |> should
      |> be_equal("No problems.")
      |> or_fail_with("Expected no line about fixes")
    }),
  ])
}

/// Three problems: one with a safe fix, one with an unsafe fix of two
/// files, and one with two suggestions.
fn create_three_kinds_run() -> RunResult {
  let safe = create_problem(line: 2, start: 10)
  let unsafe = create_problem(line: 3, start: 30)
  let suggested = create_problem(line: 4, start: 50)
  create_run_result(
    rules: [],
    problems: [safe, unsafe, suggested],
    diagnostics: [],
  )
  |> set_fixes([
    ProblemFix(
      problem: safe,
      fix: Fix(title: "Count cents", safety: Safe, edits: [
        Edit(path: "src/cart.gleam", span: Span(10, 15), text: "Int"),
      ]),
    ),
    ProblemFix(
      problem: unsafe,
      fix: Fix(
        title: "Count cents",
        safety: Unsafe(because: "the type changes"),
        edits: [
          Edit(path: "src/cart.gleam", span: Span(30, 35), text: "Int"),
          Edit(path: "src/shop.gleam", span: Span(0, 0), text: "// \"cents\"\n"),
        ],
      ),
    ),
    ProblemFix(
      problem: suggested,
      fix: Fix(title: "Count cents", safety: Suggestion, edits: [
        Edit(path: "src/cart.gleam", span: Span(50, 55), text: "Int"),
      ]),
    ),
    ProblemFix(
      problem: suggested,
      fix: Fix(title: "Count tenths", safety: Suggestion, edits: [
        Edit(path: "src/cart.gleam", span: Span(50, 55), text: "Tenths"),
      ]),
    ),
  ])
  |> set_quiet(True)
}

fn create_problem(line line: Int, start start: Int) -> Problem {
  Problem(
    suggestion: None,
    part: None,
    rule: "Shop.Total",
    severity: Error,
    path: "src/cart.gleam",
    span: Span(start:, end: start + 5),
    line:,
    column: 3,
    message: "total is a Float",
    code: "  total: Float,",
  )
}
