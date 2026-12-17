//// What the command line promises about a run: it never looks clean when
//// it checked nothing, a rule name is never the name of the tool's own
//// problems, and each problem and diagnostic is one line of text.

import dream_quality.{
  type Rule, type RuleProblem, AllFiles, InvalidLink, InvalidRuleName, OnModules,
  create_rule, set_exclude, set_include, set_input, set_link, set_name,
  set_severity, set_why, validate_rules,
}
import dream_quality/internal/cli.{type CliOutcome}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Off}
import dream_quality/standards.{add_rule, create_standards}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/golden_files.{parse_sarif, read_golden_sarif}
import fixtures/packages.{create_package_with}
import fixtures/rules.{message_rule, span_rule}
import gleam/int
import gleam/list
import gleam/string

const clean = "pub fn get_one() -> Int {\n  1\n}\n"

pub fn tests() -> TestSuite {
  describe("the promises of a run", [
    group("a run that checks nothing", [
      it("stops a run whose rule include and exclude leave no file", fn() {
        // Arrange
        let root =
          create_package_with("cover-in-out", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(
            span_rule(start: 0, end: 0)
            |> set_include(["src/**"])
            |> set_exclude(["src/**"]),
          )

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_exit_code

        // Assert
        result
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected a rule that covers no file to stop the run")
      }),
      it("names the rule that covers no file", fn() {
        // Arrange
        let root =
          create_package_with("cover-name", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(
            span_rule(start: 0, end: 0)
            |> set_include(["src/**"])
            |> set_exclude(["src/**"]),
          )

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Span covers no file of the package: check its include and exclude, and the exclude of the run\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the diagnostic with the rule name")
      }),
      it("stops a run whose exclude covers every file of a rule include", fn() {
        // Arrange
        let root =
          create_package_with("cover-run-exclude", [
            #("src/a.gleam", clean),
            #("test/a_test.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(span_rule(start: 0, end: 0) |> set_include(["src/**"]))
          |> standards.set_exclude(["src/**"])

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Span covers no file of the package: check its include and exclude, and the exclude of the run\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the run exclude to leave the rule no file")
      }),
      it("stops a run whose rule include matches only excluded files", fn() {
        // Arrange
        let root =
          create_package_with("cover-gen", [
            #("src/a.gleam", clean),
            #("src/gen/b.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(
            span_rule(start: 0, end: 0) |> set_include(["src/gen/**"]),
          )
          |> standards.set_exclude(["src/gen/**"])

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_exit_code

        // Assert
        result
        |> should
        |> be_equal(2)
        |> or_fail_with(
          "Expected the include of excluded files to cover nothing",
        )
      }),
      it("stops a run whose paths hold no Gleam file", fn() {
        // Arrange
        let root =
          create_package_with("cover-no-gleam", [
            #("src/a.gleam", clean),
            #("docs/guide.md", "# Guide\n"),
          ])
        let standards =
          create_standards() |> add_rule(span_rule(start: 0, end: 0))

        // Act
        let result =
          cli.run_with([root <> "/docs"], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "the run has no Gleam file to check: the paths hold none, or the exclude of the run covers them all",
        )
        |> or_fail_with("Expected the paths with no Gleam file to stop the run")
      }),
      it("stops a run over an empty package", fn() {
        // Arrange
        let root = create_package_with("cover-empty", [])
        let standards =
          create_standards() |> add_rule(span_rule(start: 0, end: 0))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_exit_code

        // Assert
        result
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected an empty package to stop the run")
      }),
      it("stops a run whose exclude covers every file", fn() {
        // Arrange
        let root =
          create_package_with("cover-all-out", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(span_rule(start: 0, end: 0))
          |> standards.set_exclude(["src/**"])

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "the run has no Gleam file to check: the paths hold none, or the exclude of the run covers them all",
        )
        |> or_fail_with("Expected the run with every file excluded to stop")
      }),
      it("stops a run whose all-files rule covers no file", fn() {
        // Arrange
        let root =
          create_package_with("cover-all-files", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(
            span_rule(start: 0, end: 0)
            |> set_input(AllFiles)
            |> set_include(["src/**"])
            |> set_exclude(["src/a.gleam"]),
          )

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_exit_code

        // Assert
        result
        |> should
        |> be_equal(2)
        |> or_fail_with(
          "Expected the all-files rule that covers nothing to stop the run",
        )
      }),
      it("runs a part of the package that a rule does not cover", fn() {
        // Arrange
        let root =
          create_package_with("cover-part", [
            #("src/a.gleam", clean),
            #("test/a_test.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(span_rule(start: 0, end: 0) |> set_include(["test/**"]))

        // Act
        let result =
          cli.run_with([root <> "/src/a.gleam"], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal("No problems.")
        |> or_fail_with(
          "Expected a rule that covers other files of the package to be correct",
        )
      }),
      it("does not stop a run for a rule that is off and covers no file", fn() {
        // Arrange
        let root =
          create_package_with("cover-off", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(
            span_rule(start: 0, end: 0)
            |> set_include(["src/**"])
            |> set_exclude(["src/**"])
            |> set_severity(Off),
          )

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal("Off: Test.Span\nNo problems.")
        |> or_fail_with("Expected the rule that is off to need no file")
      }),
      it("names only the pattern when a rule pattern matches no file", fn() {
        // Arrange
        let root =
          create_package_with("cover-typo", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(span_rule(start: 0, end: 0) |> set_include(["scr/**"]))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Span include pattern \"scr/**\" matches no file of the package\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected one diagnostic for the typo")
      }),
    ]),
    group("rule names", [
      it("refuses each link that is not a URI", fn() {
        // Arrange
        let links = [
          "https://example.com/a b",
          "",
          "example.com/standards",
          "1http://example.com",
          "https://example.com/%zz",
          "https://example.com/%2",
          "https://example.com/a#b#c",
          "https://example.com/café",
          "https://example.com/a\tb",
          ":no-scheme",
          "ht tp://example.com",
        ]
        let rules = list.index_map(links, create_linked_rule)

        // Act
        let result = validate_rules(rules)

        // Assert
        result
        |> should
        |> be_equal(Error(list.index_map(links, create_link_problem)))
        |> or_fail_with("Expected every link to be refused")
      }),
      it("accepts each link that is a URI", fn() {
        // Arrange
        let links = [
          "https://example.com/standards#rules",
          "mailto:team@example.com",
          "https://example.com/a%20b?x=1&y=2",
          "urn:isbn:0451450523",
          "https://example.com/(a)!$'*+,;=@~",
        ]
        let rules = list.index_map(links, create_linked_rule)

        // Act
        let result = validate_rules(rules)

        // Assert
        result
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected every link to be accepted")
      }),
      it("stops the run with exit code 2 on a link with a space", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(
            span_rule(start: 0, end: 0) |> set_link("https://example.com/a b"),
          )

        // Act
        let outcome = cli.run_with(["src"], standards)

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "Test.Span: the link \"https://example.com/a b\" is not a URI: give a full address with its scheme, such as https://example.com/standards#rules, and write a space as %20",
        ))
        |> or_fail_with("Expected the link to stop the run")
      }),
      it("accepts another rule in the department Exceptions", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("Exceptions.Mine")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected only the four names to be reserved")
      }),
      it("refuses the word nolint as a name with no department", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("nolint")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Error([InvalidRuleName("nolint")]))
        |> or_fail_with("Expected nolint to have no department")
      }),
      it("refuses a rule name with no department", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("LongName")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Error([InvalidRuleName("LongName")]))
        |> or_fail_with("Expected a name without a department to be invalid")
      }),
      it("refuses a rule name that ends with a dot", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("Team.")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Error([InvalidRuleName("Team.")]))
        |> or_fail_with("Expected an empty last part to be invalid")
      }),
      it("refuses a rule name that starts with a dot", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name(".Team")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Error([InvalidRuleName(".Team")]))
        |> or_fail_with("Expected an empty department to be invalid")
      }),
      it("refuses a rule name with two dots together", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("Team..Name")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Error([InvalidRuleName("Team..Name")]))
        |> or_fail_with("Expected an empty part to be invalid")
      }),
      it("accepts a rule name with more than two parts", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("Team.Sub.Name")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected a longer name to be valid")
      }),
      it("accepts nolint as the last part of a name", fn() {
        // Arrange
        let rule = span_rule(start: 0, end: 0) |> set_name("Team.Nolint")

        // Act
        let result = validate_rules([rule])

        // Assert
        result
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected a name with a department to be free")
      }),
      it(
        "says how to replace a rule of the exceptions that is added again",
        fn() {
          // Arrange
          let standards =
            create_standards()
            |> add_rule(
              span_rule(start: 0, end: 0) |> set_name("Exceptions.Unused"),
            )

          // Act
          let result = cli.run_with(["src"], standards) |> get_output

          // Assert
          result
          |> should
          |> be_equal(
            "two rules are named Exceptions.Unused: replace the first with set_rule, or give one of them its own name with set_name",
          )
          |> or_fail_with("Expected the way to replace the rule")
        },
      ),
      it("says that a rule name needs a department", fn() {
        // Arrange
        let standards =
          create_standards()
          |> add_rule(span_rule(start: 0, end: 0) |> set_name("LongName"))

        // Act
        let result = cli.run_with(["src"], standards) |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "the rule name \"LongName\" must have the form Department.Name, with only letters, digits and underscores in each part",
        )
        |> or_fail_with("Expected the form of a rule name")
      }),
    ]),
    group("one line for each report", [
      it("keeps a problem with a line feed on one line", fn() {
        // Arrange
        let root =
          create_package_with("line-line-1-run_promises", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards() |> add_rule(message_rule("first\nsecond"))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Message, 1 error\n"
          <> root
          <> "/src/a.gleam:1:1: [Test.Message] first second\n\n1 problem.",
        )
        |> or_fail_with("Expected one line for the problem")
      }),
      it(
        "keeps a problem with a carriage return and line feed on one line",
        fn() {
          // Arrange
          let root =
            create_package_with("line-line-2-run_promises", [
              #("src/a.gleam", clean),
            ])
          let standards =
            create_standards() |> add_rule(message_rule("first\r\nsecond"))

          // Act
          let result =
            cli.run_with([root], standards)
            |> get_output

          // Assert
          result
          |> should
          |> be_equal(
            "Test.Message, 1 error\n"
            <> root
            <> "/src/a.gleam:1:1: [Test.Message] first second\n\n1 problem.",
          )
          |> or_fail_with("Expected one line for the problem")
        },
      ),
      it(
        "gives the line of code of a CRLF file without its carriage return",
        fn() {
          // Arrange
          let root =
            create_package_with("crlf-code", [
              #("src/a.gleam", "pub fn get_one() -> Int {\r\n  1\r\n}\r\n"),
            ])
          let standards = create_standards() |> add_rule(message_rule("m"))

          // Act
          let result =
            cli.run_with(["--reporter=agent", root], standards)
            |> get_output

          // Assert
          result
          |> should
          |> be_equal(
            "Test.Message, 1 error\n- "
            <> root
            <> "/src/a.gleam:1:1: m\n  code: pub fn get_one() -> Int {\nResult: 1 problem, exit code 1.",
          )
          |> or_fail_with("Expected the line of code without a carriage return")
        },
      ),
      it("keeps a problem with a carriage return on one line", fn() {
        // Arrange
        let root =
          create_package_with("line-line-3-run_promises", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards() |> add_rule(message_rule("first\rsecond"))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Message, 1 error\n"
          <> root
          <> "/src/a.gleam:1:1: [Test.Message] first second\n\n1 problem.",
        )
        |> or_fail_with("Expected one line for the problem")
      }),
      it("keeps a problem with a line separator on one line", fn() {
        // Arrange
        let root =
          create_package_with("line-line-4-run_promises", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards() |> add_rule(message_rule("first\u{2028}second"))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Message, 1 error\n"
          <> root
          <> "/src/a.gleam:1:1: [Test.Message] first second\n\n1 problem.",
        )
        |> or_fail_with("Expected one line for the problem")
      }),
      it("keeps a problem with a paragraph separator on one line", fn() {
        // Arrange
        let root =
          create_package_with("line-line-5-run_promises", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards() |> add_rule(message_rule("first\u{2029}second"))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Message, 1 error\n"
          <> root
          <> "/src/a.gleam:1:1: [Test.Message] first second\n\n1 problem.",
        )
        |> or_fail_with("Expected one line for the problem")
      }),
      it("keeps a problem with a next line character on one line", fn() {
        // Arrange
        let root =
          create_package_with("line-line-6-run_promises", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards() |> add_rule(message_rule("first\u{0085}second"))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Message, 1 error\n"
          <> root
          <> "/src/a.gleam:1:1: [Test.Message] first second\n\n1 problem.",
        )
        |> or_fail_with("Expected one line for the problem")
      }),
      it("keeps the line break of a message in SARIF", fn() {
        // Arrange
        let root =
          create_package_with("line-json", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards() |> add_rule(message_rule("first\nsecond"))

        // Act
        let result =
          cli.run_with(["--reporter=sarif", root], standards)
          |> get_output

        // Assert
        result
        |> parse_sarif
        |> should
        |> be_equal(read_golden_sarif("line_break"))
        |> or_fail_with("Expected the log in test/golden/line_break.sarif")
      }),
      it(
        "keeps a problem in a file whose name has a line break on one line",
        fn() {
          // Arrange
          let root =
            create_package_with("line-path", [
              #("src/a\nb.gleam", clean),
            ])
          let standards = create_standards() |> add_rule(message_rule("found"))

          // Act
          let result =
            cli.run_with([root], standards)
            |> get_output

          // Assert
          result
          |> should
          |> be_equal(
            "Test.Message, 1 error\n"
            <> root
            <> "/src/a b.gleam:1:1: [Test.Message] found\n\n1 problem.",
          )
          |> or_fail_with("Expected the path on the same line")
        },
      ),
      it(
        "keeps a diagnostic of a file whose name has a line break on one line",
        fn() {
          // Arrange
          let root =
            create_package_with("line-path-diagnostic", [
              #("src/a\nb.gleam", "pub fn ("),
            ])
          let standards = create_standards() |> add_rule(message_rule("found"))

          // Act
          let result =
            cli.run_with([root], standards)
            |> get_output
            |> string.split("\n")
            |> list.length

          // Assert
          result
          |> should
          |> be_equal(1)
          |> or_fail_with("Expected the diagnostic on one line")
        },
      ),
      it("keeps each part of an explanation on one line", fn() {
        // Arrange
        let rule =
          create_rule(
            name: "Test.Explain",
            description: "Checks\nthings.",
            check: OnModules(fn(_files, _settings) { [] }),
          )
          |> set_why("One\r\ntwo.")
          |> set_link("https://example.com/a\nb")
        let standards = create_standards() |> add_rule(rule)

        // Act
        let result =
          cli.run_with(["explain", "Test.Explain"], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Explain: error, each file\nChecks things.\nOne two.\nhttps://example.com/a b",
        )
        |> or_fail_with("Expected one line for each part")
      }),
      it("keeps a rule pattern with a line break on one line", fn() {
        // Arrange
        let root =
          create_package_with("line-pattern", [
            #("src/a.gleam", clean),
          ])
        let standards =
          create_standards()
          |> add_rule(message_rule("found") |> set_include(["src/\n**"]))

        // Act
        let result =
          cli.run_with([root], standards)
          |> get_output

        // Assert
        result
        |> should
        |> be_equal(
          "Test.Message include pattern \"src/ **\" matches no file of the package\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the pattern on one line")
      }),
    ]),
  ])
}

fn get_exit_code(outcome: CliOutcome) -> Int {
  outcome.exit_code
}

fn get_output(outcome: CliOutcome) -> String {
  outcome.output
}

fn create_linked_rule(link: String, index: Int) -> Rule {
  span_rule(start: 0, end: 0)
  |> set_name("Test.Link" <> int.to_string(index))
  |> set_link(link)
}

fn create_link_problem(link: String, index: Int) -> RuleProblem {
  InvalidLink(rule: "Test.Link" <> int.to_string(index), link: link)
}
