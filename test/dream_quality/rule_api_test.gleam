//// The API that a rule author uses: the checks of a rule, the place of a
//// finding, and a run with no rule. Each test tries to break one promise.

import dream_errors.{Failed}
import dream_quality.{
  type Message, type MessageFinding, type Settings, BadExampleNotReported,
  DuplicateRule, ExampleUnparseable, GoodExampleReported, InvalidRuleName,
  NoMessageKinds, OnMessages, PlaceOutsideFile, ReportedBytes, ReportedLine,
  create_example, create_rule, quality_error_to_dream_error, run_rules_on_file,
  set_examples, set_name, set_severity, validate_rules,
}
import dream_quality/reporter.{create_sarif_reporter}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Off}
import dream_quality/standards.{add_rule, create_standards, set_paths, set_root}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/api_samples.{get_spans, save_sample}
import fixtures/commands.{
  BlankStandards, RulesStandards, TeamNoNestedCase, run_in_vm,
}
import fixtures/golden_files.{parse_sarif, read_golden_sarif}
import fixtures/projects.{create_package_with}
import fixtures/rules.{bad_word_rule, line_rule, module_names_rule, span_rule}
import fixtures/standards_runs.{run_with_reporter, run_with_terminal}
import fixtures/valid_rules.{create_valid_rules}
import glance.{Span, UnexpectedEndOfInput, UnexpectedToken}
import gleam/result
import glexer.{Position}
import glexer/token.{Pub}
import snippets/doc/explained_rule.{no_nested_case_of_the_team}

const three_lines = "pub fn a() -> Int {\n  1\n}"

pub fn tests() -> TestSuite {
  describe("the rule API", [
    group("checking rules", [
      it("refuses a rule with an empty name", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 1) |> set_name("")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Error([InvalidRuleName("")]))
        |> or_fail_with("Expected the empty name to be invalid")
      }),
      it("refuses two rules of their own with the same name", fn() {
        // Arrange
        let first = span_rule(start: 0, end: 1)
        let second = line_rule(1) |> set_name("Test.Span")

        // Act
        let result = validate_rules([first, second])

        // Assert
        result
        |> should
        |> be_equal(Error([DuplicateRule("Test.Span")]))
        |> or_fail_with("Expected the second rule to clash with the first")
      }),
      it(
        "reports a rule of messages with no kind once, and not its example",
        fn() {
          // Arrange
          let rule =
            create_rule(
              name: "Test.NoKind",
              description: "Reads no kind of message.",
              check: OnMessages(kinds: [], find: find_no_message_problem),
            )
            |> set_examples([
              create_example(path: "message", bad: "bad", good: "good"),
            ])

          // Act
          let result = validate_rules([rule])

          // Assert
          result
          |> should
          |> be_equal(Error([NoMessageKinds(rule: "Test.NoKind")]))
          |> or_fail_with("Expected only the missing kinds")
        },
      ),
      it("accepts an example whose bad source the rule reports", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(path: "src/a.gleam", bad: "// bad", good: "// fine"),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_ok
        |> or_fail_with("Expected a correct example to pass")
      }),
      it("refuses an example whose bad source the rule does not report", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(
              path: "src/a.gleam",
              bad: "// fine",
              good: "// also fine",
            ),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            BadExampleNotReported(rule: "Test.BadWord", path: "src/a.gleam"),
          ]),
        )
        |> or_fail_with("Expected the unreported bad source")
      }),
      it("refuses an example whose good source the rule reports", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(
              path: "src/a.gleam",
              bad: "// bad",
              good: "// not bad",
            ),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([GoodExampleReported(rule: "Test.BadWord", path: "src/a.gleam")]),
        )
        |> or_fail_with("Expected the reported good source")
      }),
      it("gives both problems of an example that is wrong both ways", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(path: "src/a.gleam", bad: "// fine", good: "// bad"),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            BadExampleNotReported(rule: "Test.BadWord", path: "src/a.gleam"),
            GoodExampleReported(rule: "Test.BadWord", path: "src/a.gleam"),
          ]),
        )
        |> or_fail_with("Expected both problems of the example")
      }),
      it("refuses an example whose bad source does not parse", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(
              path: "src/a.gleam",
              bad: "pub fn bad(",
              good: "// fine",
            ),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            ExampleUnparseable(
              rule: "Test.BadWord",
              path: "src/a.gleam",
              cause: UnexpectedEndOfInput,
            ),
          ]),
        )
        |> or_fail_with("Expected the bad source to be unparseable")
      }),
      it("refuses an example whose good source does not parse", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(path: "src/a.gleam", bad: "// bad", good: "pub fn {"),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            ExampleUnparseable(
              rule: "Test.BadWord",
              path: "src/a.gleam",
              cause: UnexpectedToken(Pub, Position(0)),
            ),
          ]),
        )
        |> or_fail_with("Expected the good source to be unparseable")
      }),
      it("checks every example of a rule, not only the first", fn() {
        // Arrange
        let rule =
          bad_word_rule()
          |> set_examples([
            create_example(path: "src/a.gleam", bad: "// bad", good: "// fine"),
            create_example(path: "src/b.gleam", bad: "// fine", good: "// fine"),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            BadExampleNotReported(rule: "Test.BadWord", path: "src/b.gleam"),
          ]),
        )
        |> or_fail_with("Expected the problem of the second example")
      }),
      it("gives the example the path that it names", fn() {
        // Arrange
        let rule =
          module_names_rule()
          |> set_examples([
            create_example(
              path: "test/shop/cart_test.gleam",
              bad: "// a",
              good: "// b",
            ),
          ])

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            GoodExampleReported(
              rule: "Test.ModuleNames",
              path: "test/shop/cart_test.gleam",
            ),
          ]),
        )
        |> or_fail_with(
          "Expected the rule to see the example as a file of its own",
        )
      }),
    ]),
    group("the place of a finding", [
      it("reports a span that ends at the last byte of the file", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(
            path,
            create_valid_rules([span_rule(start: 24, end: 25)]),
          )
          |> result.map(get_spans)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([Span(start: 24, end: 25)])
        |> or_fail_with("Expected the last byte to be in the file")
      }),
      it("reports an empty span at the end of the file", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(
            path,
            create_valid_rules([span_rule(start: 25, end: 25)]),
          )
          |> result.map(get_spans)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([Span(start: 25, end: 25)])
        |> or_fail_with("Expected the end of the file to be in the file")
      }),
      it("refuses a span that ends past the file", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(
            path,
            create_valid_rules([span_rule(start: 20, end: 26)]),
          )

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Span",
              place: ReportedBytes(start: 20, end: 26),
            )),
          ),
        )
        |> or_fail_with("Expected the place outside the file to be an error")
      }),
      it("refuses a span that starts past the file", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(
            path,
            create_valid_rules([span_rule(start: 26, end: 27)]),
          )

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Span",
              place: ReportedBytes(start: 26, end: 27),
            )),
          ),
        )
        |> or_fail_with("Expected the place outside the file to be an error")
      }),
      it("refuses a span that starts before the file", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(
            path,
            create_valid_rules([span_rule(start: -1, end: 2)]),
          )

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Span",
              place: ReportedBytes(start: -1, end: 2),
            )),
          ),
        )
        |> or_fail_with("Expected the place outside the file to be an error")
      }),
      it("refuses a span that ends before it starts", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(
            path,
            create_valid_rules([span_rule(start: 5, end: 4)]),
          )

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Span",
              place: ReportedBytes(start: 5, end: 4),
            )),
          ),
        )
        |> or_fail_with("Expected the place outside the file to be an error")
      }),
      it("gives a line finding the bytes of the first line", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(path, create_valid_rules([line_rule(1)]))
          |> result.map(get_spans)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([Span(start: 0, end: 19)])
        |> or_fail_with("Expected the bytes of line 1 without its line end")
      }),
      it("gives a line finding the bytes of a middle line", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(path, create_valid_rules([line_rule(2)]))
          |> result.map(get_spans)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([Span(start: 20, end: 23)])
        |> or_fail_with("Expected the bytes of line 2")
      }),
      it("gives a line finding the bytes of the last line", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(path, create_valid_rules([line_rule(3)]))
          |> result.map(get_spans)

        // Assert
        result
        |> should
        |> be_ok()
        |> be_equal([Span(start: 24, end: 25)])
        |> or_fail_with("Expected the bytes of line 3")
      }),
      it(
        "counts the bytes of a line with characters of more than one byte",
        fn() {
          // Arrange
          let path = save_sample("// é\n// ü")

          // Act
          let result =
            run_rules_on_file(path, create_valid_rules([line_rule(2)]))
            |> result.map(get_spans)

          // Assert
          result
          |> should
          |> be_ok()
          |> be_equal([Span(start: 6, end: 11)])
          |> or_fail_with("Expected byte counts, not character counts")
        },
      ),
      it("refuses line 0", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result = run_rules_on_file(path, create_valid_rules([line_rule(0)]))

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Line",
              place: ReportedLine(0),
            )),
          ),
        )
        |> or_fail_with("Expected the line outside the file to be an error")
      }),
      it("refuses a line past the last line", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result = run_rules_on_file(path, create_valid_rules([line_rule(4)]))

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Line",
              place: ReportedLine(4),
            )),
          ),
        )
        |> or_fail_with("Expected the line outside the file to be an error")
      }),
      it("refuses a negative line", fn() {
        // Arrange
        let path = save_sample(three_lines)

        // Act
        let result =
          run_rules_on_file(path, create_valid_rules([line_rule(-2)]))

        // Assert
        result
        |> should
        |> be_equal(
          Error(
            quality_error_to_dream_error(PlaceOutsideFile(
              path: path,
              rule: "Test.Line",
              place: ReportedLine(-2),
            )),
          ),
        )
        |> or_fail_with("Expected the line outside the file to be an error")
      }),
      it("maps a place outside the file to a failure that names the rule", fn() {
        // Arrange
        let error =
          PlaceOutsideFile(
            path: "src/a.gleam",
            rule: "Test.Span",
            place: ReportedBytes(start: 3, end: 5),
          )

        // Act
        let result = quality_error_to_dream_error(error)

        // Assert
        result
        |> should
        |> be_equal(Failed(
          "Test.Span reported the bytes 3 to 5 of src/a.gleam, which is not a place in the file",
          error,
        ))
        |> or_fail_with("Expected Failed with the tool error as the cause")
      }),
    ]),
    group("the command", [
      it("stops with exit code 2 when the run has no rule", fn() {
        // Arrange
        let root =
          create_package_with("api-empty", [
            #("src/a.gleam", "pub fn a() -> Int {\n  1\n}\n"),
          ])

        // Act
        let result =
          run_with_terminal(create_standards() |> set_root(root)).exit_code

        // Assert
        result
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected a run with no rule to fail")
      }),
      it("says how to add a rule when the run has no rule", fn() {
        // Arrange
        let root = create_package_with("api-empty-text", [])

        // Act
        let result =
          run_with_terminal(create_standards() |> set_root(root)).output

        // Assert
        result
        |> should
        |> be_equal(
          "No rule that checks the code is on, so nothing was checked: the four rules of the exceptions only check the nolint comments for other rules. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.",
        )
        |> or_fail_with("Expected the diagnostic and how to add a rule")
      }),
      it("stops with exit code 2 when every rule is off", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1) |> set_severity(Off))

        // Act
        let result =
          run_with_terminal(standards |> set_paths(["src"])).exit_code

        // Assert
        result
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected a run with every rule off to fail")
      }),
      it("gives the empty run as a notification in SARIF", fn() {
        // Arrange
        let standards = create_standards() |> set_paths(["src"])

        // Act
        let result =
          run_with_reporter(standards, create_sarif_reporter()).output

        // Assert
        result
        |> parse_sarif
        |> should
        |> be_equal(read_golden_sarif("no_rule"))
        |> or_fail_with("Expected the log in test/golden/no_rule.sarif")
      }),
      it("shows the help when the run has no rule", fn() {
        // Arrange
        let arguments = ["--help"]

        // Act
        let result = run_in_vm(arguments:, standards: BlankStandards).exit_code

        // Assert
        result
        |> should
        |> be_equal(0)
        |> or_fail_with("Expected the help to need no rule")
      }),
      it("shows a rule problem before it says that no rule is on", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(bad_word_rule() |> set_name("") |> set_severity(Off))

        // Act
        let result = run_with_terminal(standards |> set_paths(["src"])).output

        // Assert
        result
        |> should
        |> be_equal("a rule has an empty name: give it a name with set_name")
        |> or_fail_with("Expected the rule problem, not the empty run")
      }),
      it("names the example that the rule does not report", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(
            bad_word_rule()
            |> set_examples([
              create_example(
                path: "src/a.gleam",
                bad: "// fine",
                good: "// fine",
              ),
            ]),
          )

        // Act
        let result = run_with_terminal(standards |> set_paths(["src"])).output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.BadWord finds nothing in the bad source of its example src/a.gleam: correct the check or the example",
        )
        |> or_fail_with("Expected the problem of the bad source")
      }),
      it("names the example whose good source the rule reports", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(
            bad_word_rule()
            |> set_examples([
              create_example(path: "src/a.gleam", bad: "// bad", good: "// bad"),
            ]),
          )

        // Act
        let result = run_with_terminal(standards |> set_paths(["src"])).output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.BadWord reports the good source of its example src/a.gleam: correct the check or the example",
        )
        |> or_fail_with("Expected the problem of the good source")
      }),
      it("names the example that does not parse", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(
            bad_word_rule()
            |> set_examples([
              create_example(path: "src/a.gleam", bad: "fn (", good: "// fine"),
            ]),
          )

        // Act
        let result = run_with_terminal(standards |> set_paths(["src"])).output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.BadWord: the example src/a.gleam does not parse: unexpected token \"fn\"",
        )
        |> or_fail_with("Expected the unparseable example")
      }),
      it("reports a place outside the file as a diagnostic", fn() {
        // Arrange
        let root =
          create_package_with("api-outside", [#("src/a.gleam", "// a\n")])
        let standards = create_standards() |> add_rule(line_rule(9))

        // Act
        let result = run_with_terminal(standards |> set_root(root)).output

        // Assert
        result
        |> should
        |> be_equal(
          root
          <> "/src/a.gleam: Test.Line reported the line 9, which is not a place in the file: correct the check of the rule\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with(
          "Expected the diagnostic for the place outside the file",
        )
      }),
      it("shows the why and the link of a rule that has them", fn() {
        // Arrange
        let standards = RulesStandards(rules: [TeamNoNestedCase])

        // Act
        let result =
          run_in_vm(arguments: ["explain", "Lint.NoNestedCase"], standards:).output

        // Assert
        result
        |> should
        |> be_equal(
          "Lint.NoNestedCase: error, each file\n"
          <> "Cases are nested at most `max_depth` levels deep.\n"
          <> "max_depth = 1: The most levels of case inside one another.\n"
          <> "A named function says what the inner choice is about.\n"
          <> "https://example.com/standards#nested-case",
        )
        |> or_fail_with("Expected the why, then the link")
      }),
      it("gives the why and the link of a rule in SARIF", fn() {
        // Arrange
        let root =
          create_package_with("api-json-link", [
            #("src/a.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
          ])
        let standards =
          create_standards() |> add_rule(no_nested_case_of_the_team())

        // Act
        let result =
          run_with_reporter(
            standards |> set_root(root),
            create_sarif_reporter(),
          ).output

        // Assert
        result
        |> parse_sarif
        |> should
        |> be_equal(read_golden_sarif("why_and_link"))
        |> or_fail_with("Expected the log in test/golden/why_and_link.sarif")
      }),
    ]),
  ])
}

fn find_no_message_problem(
  _message: Message,
  settings _settings: Settings,
) -> List(MessageFinding) {
  []
}
