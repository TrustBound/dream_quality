//// The reporters, `--only`, `--quiet`, `--times` and the word `explain`,
//// each proved on a real package through the command line. Each output is
//// compared with a file in `test/golden/`.

import dream_quality.{
  type Exception, type Rule, AllFiles, set_input, set_name, set_severity,
  set_why,
}
import dream_quality/internal/cli
import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{
  type RunResult, get_exceptions, get_exit_code, get_problems,
  is_exceptions_listed,
}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_reporter, add_rule, create_standards,
}
import dream_test/matchers.{be_equal, be_false, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/golden_files.{
  mask_times, parse_sarif, read_golden, read_golden_sarif,
}
import fixtures/packages.{create_package_with}
import fixtures/rules.{
  every_line_rule, every_module_rule, line_rule, message_rule, span_rule,
}
import gleam/bool
import gleam/int
import gleam/list
import gleam/string

const clean = "pub fn get_one() -> Int {\n  1\n}\n"

/// A source of a thousand lines.
const thousand_lines_count = 1000

/// A module with a nolint comment for Lint.NoErrorDiscard on a line where
/// that rule finds nothing.
const nolint_source =
  "pub fn get_one() -> Int {\n  // nolint:Lint.NoErrorDiscard -- the reason is kept\n  1\n}\n"

const long_why =
  "A reader of this code has to keep each level of the match in mind at the same time, and a named function with a name that says what the step does lets the reader skip the step and read the name instead, which is shorter, and which the tests can call on its own."

/// Two rules that report, one with a why and one without, and a rule that
/// is off.
fn groups_standards() -> Standards {
  create_standards()
  |> add_rule(message_rule("first") |> set_why("Short whys help a reader."))
  |> add_rule(line_rule(2))
  |> add_rule(span_rule(start: 0, end: 0) |> set_severity(Off))
}

/// A reporter of the team that prints the number of problems.
fn count_reporter() -> Reporter {
  create_reporter(name: "count", format: format_count)
}

fn format_count(run: RunResult) -> String {
  run |> get_problems |> list.length |> int.to_string
}

/// A reporter of the team that prints the exit code of the run.
fn exit_reporter() -> Reporter {
  create_reporter(name: "exit", format: format_exit)
}

fn format_exit(run: RunResult) -> String {
  run |> get_exit_code |> int.to_string
}

/// A module with an exception for Test.Line on line 3.
const exception_a =
  "pub fn get_one() -> Int {\n  // nolint:Test.Line -- the reason of a\n  1\n}\n"

/// A second module with an exception for Test.Line on line 3.
const exception_b =
  "pub fn get_two() -> Int {\n  // nolint:Test.Line -- the reason of b\n  2\n}\n"

/// A module with two exceptions, for Test.Line on line 3 and on line 5.
const exception_twice =
  "pub fn get_one() -> Int {\n  // nolint:Test.Line -- one reason\n  1\n  // nolint:Test.Every -- another reason\n  |> add(0)\n}\n"

fn exceptions_standards() -> Standards {
  create_standards()
  |> add_rule(line_rule(3))
}

/// A rule that reports line 5, under a second name.
fn line_five_rule() -> Rule {
  line_rule(5) |> set_name("Test.Every")
}

/// A reporter of the team that prints each exception with the end of its
/// path, its line, its rule and its reason.
fn format_reasons(run: RunResult) -> String {
  run
  |> get_exceptions
  |> list.map(format_reason)
  |> string.join("|")
}

fn format_reason(exception: Exception) -> String {
  let path =
    exception.problem.path
    |> string.split("/")
    |> list.drop(2)
    |> string.join("/")
  path
  <> ":"
  <> int.to_string(exception.problem.line)
  <> " "
  <> exception.problem.rule
  <> " "
  <> exception.reason
}

fn format_listed(run: RunResult) -> String {
  run |> is_exceptions_listed |> bool.to_string
}

pub fn tests() -> TestSuite {
  let thousand_lines =
    list.repeat("pub const a = 1", thousand_lines_count)
    |> string.join("\n")
  describe("reporters and run flags", [
    group("the terminal reporter", [
      it("groups the problems by rule, with the why one time at the top", fn() {
        // Arrange
        let root =
          create_package_with("rep-groups", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("terminal_groups")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/terminal_groups.txt",
        )
      }),
      it("leaves out the why with --quiet", fn() {
        // Arrange
        let root =
          create_package_with("rep-quiet", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("terminal_quiet")

        // Act
        let outcome = cli.run_with(["--quiet", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/terminal_quiet.txt")
      }),
      it("keeps a very long why whole on its one line", fn() {
        // Arrange
        let root =
          create_package_with("rep-long-why", [#("src/a.gleam", clean)])
        let standards =
          create_standards()
          |> add_rule(message_rule("first") |> set_why(long_why))
        let expected = read_golden("terminal_long_why")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/terminal_long_why.txt",
        )
      }),
      it("counts a warning as a warning in the header of its group", fn() {
        // Arrange
        let root = create_package_with("rep-warn", [#("src/a.gleam", clean)])
        let standards =
          create_standards() |> add_rule(line_rule(1) |> set_severity(Warn))
        let expected = read_golden("terminal_warn")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/terminal_warn.txt")
      }),
      it("shows a thousand problems of one rule under one header", fn() {
        // Arrange
        let root =
          create_package_with("rep-thousand", [#("src/a.gleam", thousand_lines)])
        let standards = create_standards() |> add_rule(every_line_rule())
        let expected = read_golden("terminal_thousand")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/terminal_thousand.txt",
        )
      }),
      it("says that a run with a diagnostic stopped and is not complete", fn() {
        // Arrange
        let root =
          create_package_with("rep-stopped", [
            #("src/a.gleam", clean),
            #("src/b.gleam", "pub fn broken( {\n"),
          ])
        let standards = groups_standards()
        let expected = read_golden("terminal_stopped")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/terminal_stopped.txt",
        )
      }),
      it("names the rules that --only left out", fn() {
        // Arrange
        let root =
          create_package_with("rep-only", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("terminal_only")

        // Act
        let outcome = cli.run_with(["--only=Test.Line", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/terminal_only.txt")
      }),
      it("shows the time and the files of each rule with --times", fn() {
        // Arrange
        let root =
          create_package_with("rep-times", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("terminal_times")

        // Act
        let outcome = cli.run_with(["--times", root], standards)

        // Assert
        mask_times(outcome.output)
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/terminal_times.txt")
      }),
      it("keeps a path with a space, a quote or a line break on one line", fn() {
        // Arrange
        let root =
          create_package_with("rep-paths", [
            #("src/a b.gleam", clean),
            #("src/a\"b.gleam", clean),
            #("src/a\nb.gleam", clean),
          ])
        let standards = create_standards() |> add_rule(line_rule(1))
        let expected = read_golden("terminal_paths")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/terminal_paths.txt")
      }),
      it("holds no color codes, so a pipe gets plain text", fn() {
        // Arrange
        let root =
          create_package_with("rep-color", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        string.contains(outcome.output, "\u{001b}")
        |> should
        |> be_false()
        |> or_fail_with("Expected no escape character")
      }),
      it("says only no problems for a quiet clean run", fn() {
        // Arrange
        let root =
          create_package_with("rep-quiet-clean", [#("src/a.gleam", clean)])
        let standards =
          create_standards() |> add_rule(no_nested_case(max_depth: 1))

        // Act
        let outcome = cli.run_with(["--quiet", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected the text of the reporter")
      }),
      it("keeps the diagnostic of a quiet run that stopped", fn() {
        // Arrange
        let root =
          create_package_with("rep-quiet-stop", [
            #("src/a.gleam", "pub fn broken( {\n"),
          ])
        let standards =
          create_standards()
          |> add_rule(message_rule("first") |> set_why("A why."))
        let expected = read_golden("terminal_quiet_stopped")

        // Act
        let outcome = cli.run_with(["--quiet", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/terminal_quiet_stopped.txt",
        )
      }),
    ]),
    group("the agent reporter", [
      it(
        "gives the why one time, then each problem with its line of code",
        fn() {
          // Arrange
          let root =
            create_package_with("rep-agent", [
              #("src/a.gleam", clean),
              #("src/b.gleam", clean),
            ])
          let standards = groups_standards()
          let expected = read_golden("agent_groups")

          // Act
          let outcome = cli.run_with(["--reporter=agent", root], standards)

          // Assert
          outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the output in test/golden/agent_groups.txt")
        },
      ),
      it("leaves out the why with --quiet", fn() {
        // Arrange
        let root =
          create_package_with("rep-agent-quiet", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("agent_quiet")

        // Act
        let outcome =
          cli.run_with(["--reporter=agent", "--quiet", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/agent_quiet.txt")
      }),
      it("says that a run with a diagnostic stopped and is not complete", fn() {
        // Arrange
        let root =
          create_package_with("rep-agent-stopped", [
            #("src/a.gleam", clean),
            #("src/b.gleam", "pub fn broken( {\n"),
          ])
        let standards = groups_standards()
        let expected = read_golden("agent_stopped")

        // Act
        let outcome = cli.run_with(["--reporter=agent", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/agent_stopped.txt")
      }),
      it("names the rules that --only left out", fn() {
        // Arrange
        let root =
          create_package_with("rep-agent-only", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("agent_only")

        // Act
        let outcome =
          cli.run_with(
            ["--reporter=agent", "--only=Test.Message", root],
            standards,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/agent_only.txt")
      }),
      it("shows the time of each rule with --times", fn() {
        // Arrange
        let root =
          create_package_with("rep-agent-times", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("agent_times")

        // Act
        let outcome =
          cli.run_with(["--reporter=agent", "--times", root], standards)

        // Assert
        mask_times(outcome.output)
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/agent_times.txt")
      }),
      it("says that a run stopped on a wrong argument", fn() {
        // Arrange
        let root =
          create_package_with("rep-agent-arg", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("agent_wrong_argument")

        // Act
        let outcome =
          cli.run_with(["--reporter=agent", "--only=", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/agent_wrong_argument.txt",
        )
      }),
      it("holds no color codes, so a pipe gets plain text", fn() {
        // Arrange
        let root =
          create_package_with("rep-agent-color", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()

        // Act
        let outcome = cli.run_with(["--reporter=agent", root], standards)

        // Assert
        string.contains(outcome.output, "\u{001b}")
        |> should
        |> be_false()
        |> or_fail_with("Expected no escape character")
      }),
    ]),
    group("a reporter of the team", [
      it("formats the run with the reporter that --reporter names", fn() {
        // Arrange
        let root =
          create_package_with("rep-team", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards() |> add_reporter(count_reporter())

        // Act
        let outcome = cli.run_with(["--reporter=count", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal("4")
        |> or_fail_with("Expected the text of the reporter")
      }),
      it("gives the team reporter a run that stopped, with its exit code", fn() {
        // Arrange
        let root =
          create_package_with("rep-team-stop", [
            #("src/a.gleam", "pub fn broken( {\n"),
          ])
        let standards = groups_standards() |> add_reporter(exit_reporter())

        // Act
        let outcome = cli.run_with(["--reporter=exit", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal("2")
        |> or_fail_with("Expected the text of the reporter")
      }),
      it("stops a run that names an unknown reporter", fn() {
        // Arrange
        let root = create_package_with("rep-unknown", [#("src/a.gleam", clean)])
        let standards = groups_standards() |> add_reporter(count_reporter())
        let expected = read_golden("reporter_unknown")

        // Act
        let outcome = cli.run_with(["--reporter=nope", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/reporter_unknown.txt",
        )
      }),
      it(
        "stops a run whose team reporter has the name of a reporter of the tool",
        fn() {
          // Arrange
          let root =
            create_package_with("rep-own-name", [#("src/a.gleam", clean)])
          let standards =
            groups_standards()
            |> add_reporter(create_reporter(name: "agent", format: format_count))
          let expected = read_golden("reporter_own_name")

          // Act
          let outcome = cli.run_with([root], standards)

          // Assert
          outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with(
            "Expected the output in test/golden/reporter_own_name.txt",
          )
        },
      ),
      it("stops a run with two team reporters of one name", fn() {
        // Arrange
        let root = create_package_with("rep-twice", [#("src/a.gleam", clean)])
        let standards =
          groups_standards()
          |> add_reporter(count_reporter())
          |> add_reporter(count_reporter())
        let expected = read_golden("reporter_twice")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/reporter_twice.txt")
      }),
      it("stops a run whose team reporter has a space in its name", fn() {
        // Arrange
        let root = create_package_with("rep-space", [#("src/a.gleam", clean)])
        let standards =
          groups_standards()
          |> add_reporter(create_reporter(
            name: "my count",
            format: format_count,
          ))
        let expected = read_golden("reporter_space")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/reporter_space.txt")
      }),
      it("asks for a name after --reporter", fn() {
        // Arrange
        let root = create_package_with("rep-bare", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("reporter_bare")

        // Act
        let outcome = cli.run_with(["--reporter", "agent", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/reporter_bare.txt")
      }),
      it("asks for a name after --reporter=", fn() {
        // Arrange
        let root = create_package_with("rep-empty", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("reporter_empty")

        // Act
        let outcome = cli.run_with(["--reporter=", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/reporter_empty.txt")
      }),
      it("refuses two reporters in one run", fn() {
        // Arrange
        let root = create_package_with("rep-two", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("reporter_two")

        // Act
        let outcome =
          cli.run_with(
            ["--reporter=agent", "--reporter=terminal", root],
            standards,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/reporter_two.txt")
      }),
      it("stops a run that gives the old flag --json", fn() {
        // Arrange
        let root = create_package_with("rep-json", [#("src/a.gleam", clean)])
        let standards = groups_standards()

        // Act
        let outcome =
          cli.run_with(["--json", "--reporter=agent", root], standards)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
    ]),
    group("--only", [
      it("stops a run that names an unknown rule", fn() {
        // Arrange
        let root =
          create_package_with("only-unknown", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("only_unknown")

        // Act
        let outcome = cli.run_with(["--only=Test.Nope", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/only_unknown.txt")
      }),
      it("stops a run that names a rule that is off", fn() {
        // Arrange
        let root = create_package_with("only-off", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("only_off")

        // Act
        let outcome = cli.run_with(["--only=Test.Span", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/only_off.txt")
      }),
      it("says why --only cannot run Exceptions.Unused alone", fn() {
        // Arrange
        let root = create_package_with("only-unused", [#("src/a.gleam", clean)])
        let standards = groups_standards()

        // Act
        let outcome =
          cli.run_with(["--only=Exceptions.Unused", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--only cannot run Exceptions.Unused alone: it finds an exception that covers no problem of its rule, so that rule must run too. Run --only with the rule of the exception, and Exceptions.Unused runs with it",
        )
        |> or_fail_with("Expected the reason that the rule cannot run alone")
      }),
      it("runs only Exceptions.NoReason with --only for that rule", fn() {
        // Arrange
        let root =
          create_package_with("only-no-reason", [
            #(
              "src/a.gleam",
              "// nolint:Test.Line\npub fn get_one() -> Int {\n  1\n}\n// nolint:Test.Nope -- a reason\n",
            ),
          ])
        let standards = groups_standards()

        // Act
        let outcome =
          cli.run_with(["--only=Exceptions.NoReason", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Exceptions.NoReason, 1 error\n  A reviewer can only check an exception that says why the rule does not hold here.\n"
          <> root
          <> "/src/a.gleam:1:1: [Exceptions.NoReason] this exception for Test.Line has no reason: write why after --, such as // nolint:Test.Line -- the reason\n\nOff: Test.Span\nNot run: Exceptions.UnknownRule, Exceptions.Repeated, Exceptions.Unused, Test.Message, Test.Line. Only a part of the rules ran.\n1 problem.",
        )
        |> or_fail_with("Expected only the missing reason")
      }),
      it("stops a run whose --only has no rule after =", fn() {
        // Arrange
        let root = create_package_with("only-empty", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("only_empty")

        // Act
        let outcome = cli.run_with(["--only=", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/only_empty.txt")
      }),
      it("stops a run whose --only has no = at all", fn() {
        // Arrange
        let root = create_package_with("only-bare", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("only_bare")

        // Act
        let outcome = cli.run_with(["--only", "Test.Line", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/only_bare.txt")
      }),
      it("stops a run that gives --only two times", fn() {
        // Arrange
        let root = create_package_with("only-twice", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("only_twice")

        // Act
        let outcome =
          cli.run_with(
            ["--only=Test.Line", "--only=Test.Message", root],
            standards,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/only_twice.txt")
      }),
      it(
        "stops a run whose rule name differs only in capitals, and names the rule",
        fn() {
          // Arrange
          let root = create_package_with("only-case", [#("src/a.gleam", clean)])
          let standards = groups_standards()
          let expected = read_golden("only_case")

          // Act
          let outcome = cli.run_with(["--only=test.line", root], standards)

          // Assert
          outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the output in test/golden/only_case.txt")
        },
      ),
      it("exits 2 for a rule name in the wrong capitals", fn() {
        // Arrange
        let root =
          create_package_with("only-case-exit", [#("src/a.gleam", clean)])
        let standards = groups_standards()

        // Act
        let outcome = cli.run_with(["--only=test.line", root], standards)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it(
        "exits 0 when the one rule finds nothing, and still names the rules that did not run",
        fn() {
          // Arrange
          let root =
            create_package_with("only-clean", [#("src/a.gleam", clean)])
          let standards =
            create_standards()
            |> add_rule(no_nested_case(max_depth: 1))
            |> add_rule(line_rule(1))
          let expected = read_golden("only_clean")

          // Act
          let outcome =
            cli.run_with(["--only=Lint.NoNestedCase", root], standards)

          // Assert
          outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the output in test/golden/only_clean.txt")
        },
      ),
      it("exits 0 when the one rule finds nothing", fn() {
        // Arrange
        let root =
          create_package_with("only-clean-exit", [#("src/a.gleam", clean)])
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(line_rule(1))

        // Act
        let outcome =
          cli.run_with(["--only=Lint.NoNestedCase", root], standards)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it(
        "neither reports a nolint for a left-out rule as unknown nor as unused",
        fn() {
          // Arrange
          let root =
            create_package_with("only-nolint", [#("src/a.gleam", nolint_source)])
          let standards =
            create_standards()
            |> add_rule(no_nested_case(max_depth: 1))
            |> add_rule(no_error_discard())
          let expected = read_golden("only_nolint")

          // Act
          let outcome =
            cli.run_with(["--only=Lint.NoNestedCase", root], standards)

          // Assert
          outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the output in test/golden/only_nolint.txt")
        },
      ),
      it("reports the same nolint as unused in a run of every rule", fn() {
        // Arrange
        let root =
          create_package_with("only-nolint-all", [
            #("src/a.gleam", nolint_source),
          ])
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(no_error_discard())
        let expected = read_golden("only_nolint_all")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/only_nolint_all.txt",
        )
      }),
      it("names the rules that did not run in SARIF", fn() {
        // Arrange
        let root = create_package_with("only-json", [#("src/a.gleam", clean)])
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(line_rule(1))

        // Act
        let outcome =
          cli.run_with(
            ["--reporter=sarif", "--only=Lint.NoNestedCase", root],
            standards,
          )

        // Assert
        outcome.output
        |> parse_sarif
        |> should
        |> be_equal(read_golden_sarif("only_sarif"))
        |> or_fail_with("Expected the log in test/golden/only_sarif.sarif")
      }),
    ]),
    group("--quiet and --times with the other flags", [
      it("keeps the whole log with --quiet", fn() {
        // Arrange
        let root = create_package_with("quiet-json", [#("src/a.gleam", clean)])
        let standards = groups_standards()

        // Act
        let outcome =
          cli.run_with(["--reporter=sarif", "--quiet", root], standards)

        // Assert
        outcome.output
        |> parse_sarif
        |> should
        |> be_equal(read_golden_sarif("quiet_sarif"))
        |> or_fail_with("Expected the log in test/golden/quiet_sarif.sarif")
      }),
      it("keeps the whole log with --times", fn() {
        // Arrange
        let root = create_package_with("times-json", [#("src/a.gleam", clean)])
        let standards = groups_standards()

        // Act
        let outcome =
          cli.run_with(["--reporter=sarif", "--times", root], standards)

        // Assert
        outcome.output
        |> parse_sarif
        |> should
        |> be_equal(read_golden_sarif("times_sarif"))
        |> or_fail_with("Expected the log in test/golden/times_sarif.sarif")
      }),
      it(
        "leaves out the why and shows the times with --quiet and --times",
        fn() {
          // Arrange
          let root =
            create_package_with("quiet-times", [
              #("src/a.gleam", clean),
              #("src/b.gleam", clean),
            ])
          let standards = groups_standards()
          let expected = read_golden("quiet_times")

          // Act
          let outcome = cli.run_with(["--quiet", "--times", root], standards)

          // Assert
          mask_times(outcome.output)
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the output in test/golden/quiet_times.txt")
        },
      ),
      it(
        "leaves out the why and names the rules not run with --quiet and --only",
        fn() {
          // Arrange
          let root =
            create_package_with("quiet-only", [
              #("src/a.gleam", clean),
              #("src/b.gleam", clean),
            ])
          let standards = groups_standards()
          let expected = read_golden("quiet_only")

          // Act
          let outcome =
            cli.run_with(["--quiet", "--only=Test.Message", root], standards)

          // Assert
          outcome.output
          |> should
          |> be_equal(expected)
          |> or_fail_with("Expected the output in test/golden/quiet_only.txt")
        },
      ),
      it("answers with the usage text for --quiet with --help", fn() {
        // Arrange
        let standards = groups_standards()

        // Act
        let outcome = cli.run_with(["--quiet", "--help"], standards)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected exit code 0")
      }),
      it("refuses --quiet with explain", fn() {
        // Arrange
        let standards = groups_standards()
        let expected = read_golden("quiet_explain")

        // Act
        let outcome =
          cli.run_with(["explain", "Test.Line", "--quiet"], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/quiet_explain.txt")
      }),
      it("times only the rule that --only runs", fn() {
        // Arrange
        let root =
          create_package_with("times-only", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards = groups_standards()
        let expected = read_golden("times_only")

        // Act
        let outcome =
          cli.run_with(["--times", "--only=Test.Line", root], standards)

        // Assert
        mask_times(outcome.output)
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/times_only.txt")
      }),
      it("counts every file of the package for an all-files rule", fn() {
        // Arrange
        let root =
          create_package_with("times-all-files", [
            #("src/a.gleam", clean),
            #("src/b.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(every_module_rule() |> set_input(AllFiles))
        let expected = read_golden("times_all_files")

        // Act
        let outcome =
          cli.run_with(["--times", root <> "/src/a.gleam"], standards)

        // Assert
        mask_times(outcome.output)
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/times_all_files.txt",
        )
      }),
    ]),
    group("the word explain", [
      it("refuses two rule names", fn() {
        // Arrange
        let standards = groups_standards()
        let expected = read_golden("explain_two")

        // Act
        let outcome =
          cli.run_with(["explain", "Test.Line", "Test.Message"], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/explain_two.txt")
      }),
      it("refuses a path after the rule", fn() {
        // Arrange
        let root =
          create_package_with("explain-path", [#("src/a.gleam", clean)])
        let standards = groups_standards()
        let expected = read_golden("explain_path")

        // Act
        let outcome =
          cli.run_with(["explain", "Test.Line", "--", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/explain_path.txt")
      }),
      it("treats --explain as an unknown option", fn() {
        // Arrange
        let standards = groups_standards()
        let expected = read_golden("explain_flag")

        // Act
        let outcome = cli.run_with(["--explain", "Test.Line"], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/explain_flag.txt")
      }),
      it("names the rule with the right capitals for an unknown name", fn() {
        // Arrange
        let standards = groups_standards()
        let expected = read_golden("explain_case")

        // Act
        let outcome = cli.run_with(["explain", "test.line"], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the output in test/golden/explain_case.txt")
      }),
    ]),
    group("exceptions", [
      it("counts the exceptions of two files in the terminal", fn() {
        // Arrange
        let root =
          create_package_with("exc-count", [
            #("src/a.gleam", exception_a),
            #("src/b.gleam", exception_b),
          ])
        let standards = exceptions_standards()
        let expected = read_golden("exceptions_count")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/exceptions_count.txt",
        )
      }),
      it("counts two exceptions of one file as one file", fn() {
        // Arrange
        let root =
          create_package_with("exc-one-file", [
            #("src/c.gleam", exception_twice),
          ])
        let standards = exceptions_standards() |> add_rule(line_five_rule())
        let expected = read_golden("exceptions_one_file")

        // Act
        let outcome = cli.run_with([root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/exceptions_one_file.txt",
        )
      }),
      it("lists each exception with its reason after --exceptions", fn() {
        // Arrange
        let root =
          create_package_with("exc-listed", [
            #("src/a.gleam", exception_a),
            #("src/b.gleam", exception_b),
          ])
        let standards = exceptions_standards()
        let expected = read_golden("exceptions_listed")

        // Act
        let outcome = cli.run_with(["--exceptions", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/exceptions_listed.txt",
        )
      }),
      it("lists each exception with its reason in the agent form", fn() {
        // Arrange
        let root =
          create_package_with("exc-agent", [
            #("src/a.gleam", exception_a),
            #("src/b.gleam", exception_b),
          ])
        let standards = exceptions_standards()
        let expected = read_golden("agent_exceptions")

        // Act
        let outcome =
          cli.run_with(["--reporter=agent", "--exceptions", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/agent_exceptions.txt",
        )
      }),
      it("shows no exception line in a run without exceptions", fn() {
        // Arrange
        let root =
          create_package_with("exc-none", [
            #("src/a.gleam", clean),
          ])
        let standards = exceptions_standards()
        let expected = read_golden("exceptions_none")

        // Act
        let outcome = cli.run_with(["--exceptions", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/exceptions_none.txt",
        )
      }),
      it("refuses --exceptions after the word explain", fn() {
        // Arrange
        let standards = exceptions_standards()
        let expected = read_golden("explain_exceptions")

        // Act
        let outcome =
          cli.run_with(["explain", "Test.Line", "--exceptions"], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(expected)
        |> or_fail_with(
          "Expected the output in test/golden/explain_exceptions.txt",
        )
      }),
      it("gives a reporter of the team each exception with its reason", fn() {
        // Arrange
        let root =
          create_package_with("exc-team", [
            #("src/a.gleam", exception_a),
            #("src/b.gleam", exception_b),
          ])
        let standards =
          exceptions_standards()
          |> add_reporter(create_reporter(
            name: "reasons",
            format: format_reasons,
          ))

        // Act
        let outcome = cli.run_with(["--reporter=reasons", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "src/a.gleam:3 Test.Line the reason of a|src/b.gleam:3 Test.Line the reason of b",
        )
        |> or_fail_with("Expected each exception with its place and reason")
      }),
      it("tells a reporter of the team that --exceptions was given", fn() {
        // Arrange
        let root =
          create_package_with("exc-listed-flag", [#("src/a.gleam", exception_a)])
        let standards =
          exceptions_standards()
          |> add_reporter(create_reporter(name: "listed", format: format_listed))

        // Act
        let outcome =
          cli.run_with(["--reporter=listed", "--exceptions", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal("True")
        |> or_fail_with("Expected the run to say that the list was asked for")
      }),
      it("tells a reporter of the team when --exceptions was not given", fn() {
        // Arrange
        let root =
          create_package_with("exc-not-listed", [#("src/a.gleam", exception_a)])
        let standards =
          exceptions_standards()
          |> add_reporter(create_reporter(name: "listed", format: format_listed))

        // Act
        let outcome = cli.run_with(["--reporter=listed", root], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal("False")
        |> or_fail_with("Expected the run to say that no list was asked for")
      }),
    ]),
  ])
}
