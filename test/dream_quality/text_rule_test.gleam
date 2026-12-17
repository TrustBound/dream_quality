//// The check `OnTexts`: a rule reads files as text, such as gleam.toml. It
//// gets only the files that it names, no rule of modules gets a text, and
//// the command reads each text from the root of the package.

import dream_quality.{
  AllFiles, BadExampleNotReported, GoodExampleReported, InvalidTextPath,
  NoTextPath, PlaceOutsideFile, SourceFile, create_example, create_int_setting,
  get_setting_description, get_setting_values, get_text_paths,
  run_rules_on_sources, set_examples, set_exclude, set_input, set_int,
  set_severity, set_texts, validate_rules,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/sample.{
  NoFileCovered, add_file, create_expected_problem, create_sample, run_rule,
}
import dream_quality/severity.{Off}
import dream_quality/standards.{
  add_rule, create_standards, set_paths as set_run_paths, set_root, set_rule,
}
import dream_test/matchers.{
  be_equal, contain_string, or_fail_with, should, start_with,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{
  create_package_with, set_full_permissions, set_no_permissions,
}
import fixtures/rule_sets.{create_standards_with}
import fixtures/rules.{line_rule}
import fixtures/text_rules.{line_one_text_rule, outside_text_rule}
import fixtures/text_rules_words.{
  create_word_example, create_word_rule, create_words_rule, get_error_cause,
  words_setting,
}
import gleam/list.{map}
import gleam/option.{Some}
import matchers/exit_code.{exit_code}
import matchers/have_problems.{have_problems}
import matchers/output.{output}
import matchers/run_terminal.{run_terminal}

pub fn tests() -> TestSuite {
  describe("rules that read texts", [
    group("what a check gets", [
      it("gives a check of texts only the files that it names", fn() {
        // Arrange
        let sample =
          create_sample(path: "gleam.toml", source: "name = \"shop\"\n")
          |> add_file(path: "notes.txt", source: "a note\n")

        // Act
        let problems = run_rule(sample, line_one_text_rule(["gleam.toml"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "name = \"shop\"",
            message: "line of gleam.toml",
          ),
        ])
        |> or_fail_with("Expected only gleam.toml")
      }),
      it("gives a check of texts no module", fn() {
        // Arrange
        let sample =
          create_sample(path: "gleam.toml", source: "name = \"shop\"\n")
          |> add_file(path: "src/shop.gleam", source: "pub fn a() { 1 }\n")

        // Act
        let problems =
          run_rule(sample, line_one_text_rule(["gleam.toml", "src/shop.toml"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "name = \"shop\"",
            message: "line of gleam.toml",
          ),
        ])
        |> or_fail_with("Expected the module to be left out")
      }),
      it("gives a check of modules no text", fn() {
        // Arrange
        let sample =
          create_sample(path: "gleam.toml", source: "name = \"shop\"\n")
          |> add_file(path: "src/shop.gleam", source: "pub fn a() { 1 }\n")

        // Act
        let problems = run_rule(sample, line_rule(1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "pub fn a()", message: "line"),
        ])
        |> or_fail_with("Expected the text to be left out")
      }),
      it("gives a text no exception of a comment", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "# nolint:Test.LineOne -- no reason here\n",
          )

        // Act
        let problems = run_rule(sample, line_one_text_rule(["gleam.toml"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "# nolint", message: "line of gleam.toml"),
        ])
        |> or_fail_with("Expected a comment in a text to change nothing")
      }),
      it("stops a text when a finding is outside it", fn() {
        // Arrange
        let files = [
          SourceFile(path: "gleam.toml", source: "x = 1\n", skipped_rules: []),
        ]

        // Act
        let outcomes = run_rules_on_sources(files, [outside_text_rule()])

        // Assert
        outcomes
        |> map(get_error_cause)
        |> should
        |> be_equal([
          Some(PlaceOutsideFile(path: "gleam.toml", rule: "Test.Outside")),
        ])
        |> or_fail_with("Expected the place to be outside the text")
      }),
      it("gives a check of texts no call when no text is there", fn() {
        // Arrange
        let sample =
          create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }\n")

        // Act
        let problems = run_rule(sample, line_one_text_rule(["gleam.toml"]))

        // Assert
        problems
        |> should
        |> be_equal(Error(NoFileCovered("Test.LineOne")))
        |> or_fail_with("Expected the kit to say that the rule read nothing")
      }),
    ]),
    group("the paths of a check of texts", [
      it("refuses a check of texts with no path", fn() {
        // Arrange
        let rule = line_one_text_rule([])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(Error([NoTextPath("Test.LineOne")]))
        |> or_fail_with("Expected a rule that reads nothing to be refused")
      }),
      it("refuses the path \"\"", fn() {
        // Arrange
        let rule = line_one_text_rule([""])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(Error([InvalidTextPath(rule: "Test.LineOne", path: "")]))
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"/etc/hosts\"", fn() {
        // Arrange
        let rule = line_one_text_rule(["/etc/hosts"])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(
          Error([InvalidTextPath(rule: "Test.LineOne", path: "/etc/hosts")]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"a/../b\"", fn() {
        // Arrange
        let rule = line_one_text_rule(["a/../b"])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(
          Error([InvalidTextPath(rule: "Test.LineOne", path: "a/../b")]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"./gleam.toml\"", fn() {
        // Arrange
        let rule = line_one_text_rule(["./gleam.toml"])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(
          Error([InvalidTextPath(rule: "Test.LineOne", path: "./gleam.toml")]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"a//b\"", fn() {
        // Arrange
        let rule = line_one_text_rule(["a//b"])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(
          Error([InvalidTextPath(rule: "Test.LineOne", path: "a//b")]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \"src/a.gleam\"", fn() {
        // Arrange
        let rule = line_one_text_rule(["src/a.gleam"])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(
          Error([InvalidTextPath(rule: "Test.LineOne", path: "src/a.gleam")]),
        )
        |> or_fail_with("Expected the path to be refused")
      }),
      it("refuses the path \".\"", fn() {
        // Arrange
        let rule = line_one_text_rule(["."])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(Error([InvalidTextPath(rule: "Test.LineOne", path: ".")]))
        |> or_fail_with("Expected the path to be refused")
      }),
    ]),
    group("the examples of a check of texts", [
      it("passes examples that the check judges right", fn() {
        // Arrange
        let rule = create_word_rule() |> set_examples([create_word_example()])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(Ok(Nil))
        |> or_fail_with("Expected the examples to pass")
      }),
      it("refuses a bad example that the check does not report", fn() {
        // Arrange
        let rule =
          create_word_rule()
          |> set_examples([
            create_example(path: "notes.txt", bad: "fine", good: "fine"),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(Error([BadExampleNotReported("Test.Word", "notes.txt")]))
        |> or_fail_with("Expected the bad example to be refused")
      }),
      it("refuses a good example that the check reports", fn() {
        // Arrange
        let rule =
          create_word_rule()
          |> set_examples([
            create_example(path: "notes.txt", bad: "TODO", good: "TODO"),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_equal(Error([GoodExampleReported("Test.Word", "notes.txt")]))
        |> or_fail_with("Expected the good example to be refused")
      }),
    ]),
    group("the paths of a rule", [
      it("gives the paths of a check of texts", fn() {
        // Arrange
        let rule = line_one_text_rule(["gleam.toml", "README.md"])

        // Act
        let paths = get_text_paths(rule)

        // Assert
        paths
        |> should
        |> be_equal(["gleam.toml", "README.md"])
        |> or_fail_with("Expected the paths in their order")
      }),
      it("gives no path for a check of modules", fn() {
        // Arrange
        let rule = no_nested_case(max_depth: 1)

        // Act
        let paths = get_text_paths(rule)

        // Assert
        paths
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no path")
      }),
    ]),
    group("a setting of texts", [
      it("gives the description of a setting of texts", fn() {
        // Arrange
        let rule =
          create_words_rule([])
          |> set_texts(setting: words_setting(), value: ["FIXME"])

        // Act
        let descriptions =
          map(get_setting_values(rule), get_setting_description)

        // Assert
        descriptions
        |> should
        |> be_equal(["The words to report."])
        |> or_fail_with("Expected the description of the setting")
      }),
      it("gives the default when the rule sets nothing", fn() {
        // Arrange
        let rule = create_words_rule([])

        // Act
        let problems =
          run_rule(create_sample(path: "notes.txt", source: "TODO\n"), rule)

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "TODO", message: "TODO"),
        ])
        |> or_fail_with("Expected the default word")
      }),
      it("gives the value that the rule set", fn() {
        // Arrange
        let rule =
          create_words_rule([])
          |> set_texts(setting: words_setting(), value: ["FIXME"])

        // Act
        let problems =
          run_rule(
            create_sample(path: "notes.txt", source: "TODO FIXME\n"),
            rule,
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "TODO FIXME", message: "FIXME"),
        ])
        |> or_fail_with("Expected the set word only")
      }),
      it("keeps the second value of the same setting", fn() {
        // Arrange
        let rule =
          create_words_rule([])
          |> set_texts(setting: words_setting(), value: ["FIXME"])
          |> set_texts(setting: words_setting(), value: ["XXX"])

        // Act
        let problems =
          run_rule(
            create_sample(path: "notes.txt", source: "FIXME XXX\n"),
            rule,
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "FIXME XXX", message: "XXX"),
        ])
        |> or_fail_with("Expected the second value to replace the first")
      }),
      it("gives the default when a number has the name of the setting", fn() {
        // Arrange
        let rule =
          create_words_rule([])
          |> set_int(
            setting: create_int_setting(
              name: "words",
              description: "A number with the same name.",
              default: 0,
              minimum: 0,
            ),
            value: 3,
          )

        // Act
        let problems =
          run_rule(create_sample(path: "notes.txt", source: "TODO\n"), rule)

        // Assert
        problems
        |> should
        |> have_problems([create_expected_problem(at: "TODO", message: "TODO")])
        |> or_fail_with("Expected a number to give no texts")
      }),
    ]),
    group("the command", [
      it("reports a text of the package", fn() {
        // Arrange
        let root = create_package_with("texts-report", [])

        // Act
        let text =
          create_standards_with([line_one_text_rule(["gleam.toml"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.LineOne, 1 error\n"
          <> root
          <> "/gleam.toml:1:1: [Test.LineOne] line of gleam.toml\n\n1 problem.",
        )
        |> or_fail_with("Expected the problem in gleam.toml")
      }),
      it("stops with exit code 2 when a text is missing", fn() {
        // Arrange
        let root =
          create_package_with("texts-missing", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([line_one_text_rule(["NOTES.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "NOTES.md: no such file, and Test.LineOne reads it: add the file, or change the paths of the rule\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the missing text to stop the run")
      }),
      it("reports nothing in a text outside the paths of the run", fn() {
        // Arrange
        let root =
          create_package_with("texts-outside", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([line_one_text_rule(["gleam.toml"])])
          |> set_root(root)
          |> set_run_paths(["src"])
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("No problems.")
        |> or_fail_with("Expected gleam.toml to report nothing for src")
      }),
      it("leaves out a text that the exclude of the rule names", fn() {
        // Arrange
        let root = create_package_with("texts-exclude", [#("NOTES.md", "a\n")])
        let rule =
          line_one_text_rule(["gleam.toml", "NOTES.md"])
          |> set_exclude(["NOTES.md"])

        // Act
        let text =
          create_standards_with([rule])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.LineOne, 1 error\n"
          <> root
          <> "/gleam.toml:1:1: [Test.LineOne] line of gleam.toml\n\n1 problem.",
        )
        |> or_fail_with("Expected only gleam.toml")
      }),
      it("reports an exclude of a text rule that matches no text", fn() {
        // Arrange
        let root = create_package_with("texts-typo", [])
        let rule =
          line_one_text_rule(["gleam.toml"])
          |> set_exclude(["gleam.tom"])

        // Act
        let code =
          create_standards_with([rule])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> exit_code()

        // Assert
        code
        |> be_equal(2)
        |> or_fail_with("Expected the typo to stop the run")
      }),
      it("reports a text that it cannot read, with the reason", fn() {
        // Arrange
        let root = create_package_with("texts-locked", [#("NOTES.md", "a\n")])
        set_no_permissions(root <> "/NOTES.md")

        // Act
        let text =
          create_standards_with([line_one_text_rule(["NOTES.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()
        set_full_permissions(root <> "/NOTES.md")

        // Assert
        text
        |> start_with(root <> "/NOTES.md: could not read")
        |> or_fail_with("Expected the reason of the read")
      }),
      it("still runs a rule of all files when a text cannot be read", fn() {
        // Arrange
        let root =
          create_package_with("texts-all-files", [
            #("NOTES.md", "a\n"),
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        set_no_permissions(root <> "/NOTES.md")
        let all_files = line_rule(1) |> set_input(AllFiles)

        // Act
        let text =
          create_standards_with([line_one_text_rule(["NOTES.md"]), all_files])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()
        set_full_permissions(root <> "/NOTES.md")

        // Assert
        text
        |> contain_string("[Test.Line] line")
        |> or_fail_with("Expected the rule of all files to run")
      }),
      it("says why a check of texts with no path cannot run", fn() {
        // Arrange
        let root = create_package_with("texts-no-path", [])

        // Act
        let text =
          create_standards_with([line_one_text_rule([])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.LineOne: the check OnTexts names no path, so the rule reads nothing: name a file, such as gleam.toml",
        )
        |> or_fail_with("Expected the reason of the refusal")
      }),
      it("says why a path of a check of texts cannot be read", fn() {
        // Arrange
        let root = create_package_with("texts-bad-path", [])

        // Act
        let text =
          create_standards_with([line_one_text_rule(["src/a.gleam"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.LineOne: the path \"src/a.gleam\" of OnTexts is not the path of a text file in the package: give a path relative to the root of the package, with no empty, . or .. part, such as gleam.toml. A check of modules reads a Gleam module",
        )
        |> or_fail_with("Expected the reason of the refusal")
      }),
      it("says why it cannot look for a text under a file", fn() {
        // Arrange
        let root =
          create_package_with("texts-under-file", [
            #("NOTES.md", "a\n"),
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([line_one_text_rule(["NOTES.md/inner.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> start_with(root <> "/NOTES.md/inner.md: could not read")
        |> or_fail_with("Expected the reason of the search")
      }),
      it("reads no text for a rule that is off", fn() {
        // Arrange
        let root =
          create_package_with("texts-off", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        let standards =
          create_standards()
          |> add_rule(no_nested_case(max_depth: 1))
          |> add_rule(line_one_text_rule(["MISSING.md"]))
          |> set_rule(
            line_one_text_rule(["MISSING.md"])
            |> set_severity(Off),
          )

        // Act
        let text =
          standards
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Off: Test.LineOne\nNo problems.")
        |> or_fail_with("Expected no read for a rule that is off")
      }),
    ]),
  ])
}
