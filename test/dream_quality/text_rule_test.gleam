//// The check `OnTexts`: a rule reads files as text, such as gleam.toml. It
//// gets only the files that it names, no rule of modules gets a text, and
//// the command reads each text from the root of the package.

import dream_quality.{
  AllFiles, BadExampleNotReported, GoodExampleReported, InvalidTextPath,
  PlaceOutsideFile, ReportedLine, SourceFile, create_example, create_int_setting,
  get_setting_description, get_setting_values, get_text_paths,
  run_rules_on_sources, set_examples, set_exclude, set_input, set_int,
  set_severity, set_texts, validate_rules,
}
import dream_quality/reporter.{create_agent_reporter, create_sarif_reporter}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/rules/erlang.{no_anonymous_fun}
import dream_quality/sample.{
  NoFileCovered, add_file, create_expected_problem, create_sample, run_rule,
}
import dream_quality/severity.{Off}
import dream_quality/standards.{
  add_exception, add_rule, create_standards, set_paths as set_run_paths,
  set_root, set_rule,
}
import dream_test/matchers.{
  be_equal, be_ok, contain_string, or_fail_with, should, start_with,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{
  create_fifo, create_link, save_bytes, save_file, set_full_permissions,
  set_no_permissions,
}
import fixtures/projects.{create_package_with}
import fixtures/rule_sets.{create_standards_with}
import fixtures/rules.{line_rule}
import fixtures/standards_runs.{run_with_reporter}
import fixtures/text_rules.{
  line_one_text_rule, listed_paths_rule, missing_file_rule, outside_text_rule,
  whole_text_rule,
}
import fixtures/text_rules_words.{
  create_word_example, create_word_rule, create_words_rule, get_error_cause,
  words_setting,
}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{map}
import gleam/option.{Some}
import gleam/string.{repeat}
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
      it("gives a text with no comment form no exception of a comment", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "LICENSE",
            source: "# nolint:Test.LineOne -- no reason here\n",
          )

        // Act
        let problems = run_rule(sample, line_one_text_rule(["LICENSE"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "# nolint", message: "line of LICENSE"),
        ])
        |> or_fail_with("Expected a comment in a text to change nothing")
      }),
      it("stops a text when a finding is outside it", fn() {
        // Arrange
        let files = [
          SourceFile(path: "gleam.toml", source: "x = 1\n", skipped_rules: []),
        ]

        // Act
        let outcomes =
          run_rules_on_sources(files, create_valid_rules([outside_text_rule()]))

        // Assert
        outcomes
        |> map(get_error_cause)
        |> should
        |> be_equal([
          Some(PlaceOutsideFile(
            path: "gleam.toml",
            rule: "Test.Outside",
            place: ReportedLine(99),
          )),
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
      it("accepts a check of texts with no path", fn() {
        // Arrange
        let rule = missing_file_rule(["LICENSE"])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_ok
        |> or_fail_with("Expected a check that reads only the paths to pass")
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
        |> be_ok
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
    group("patterns and the paths of the package", [
      it("reads each text that a pattern names, in folders too", fn() {
        // Arrange
        let root =
          create_package_with("pat-folders", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("docs/a.md", "a\n"),
            #("docs/guide/b.md", "b\n"),
            #("docs/c.txt", "c\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["docs/**/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 2 errors\n"
          <> root
          <> "/docs/a.md: [Test.Whole] whole\n"
          <> root
          <> "/docs/guide/b.md: [Test.Whole] whole\n\n2 problems.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("reads no Gleam module through a pattern", fn() {
        // Arrange
        let root =
          create_package_with("pat-module", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("notes.md", "n\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["**/*"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 2 errors\n"
          <> root
          <> "/gleam.toml: [Test.Whole] whole\n"
          <> root
          <> "/notes.md: [Test.Whole] whole\n\n2 problems.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("reads a text in a hidden folder", fn() {
        // Arrange
        let root =
          create_package_with("pat-hidden", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(".github/a.md", "a\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/.github/a.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("never reads a text in node_modules", fn() {
        // Arrange
        let root =
          create_package_with("pat-node", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "r\n"),
            #("node_modules/x/a.md", "a\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/README.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("never reads a text in .git", fn() {
        // Arrange
        let root =
          create_package_with("pat-git", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "r\n"),
            #(".git/a.md", "a\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/README.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("never reads a text in a build folder deep in the package", fn() {
        // Arrange
        let root =
          create_package_with("pat-deep-build", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "r\n"),
            #("docs/build/a.md", "a\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/README.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("passes a run whose patterns name no file", fn() {
        // Arrange
        let root =
          create_package_with("pat-none", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["docs/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("No problems.")
        |> or_fail_with(
          "Expected patterns that name nothing to be no diagnostic",
        )
      }),
      it(
        "stops a run whose path with no star names no file, also next to a pattern",
        fn() {
          // Arrange
          let root =
            create_package_with("pat-and-exact", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
            ])

          // Act
          let text =
            create_standards_with([whole_text_rule(["docs/*.md", "NOTES.md"])])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "NOTES.md: no such file, and Test.Whole reads it: add the file, or change the paths of the rule\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
          )
          |> or_fail_with("Expected only the path with no star to stop the run")
        },
      ),
      it("passes the Erlang rule in a package with no Erlang file", fn() {
        // Arrange
        let root =
          create_package_with("pat-no-erlang", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([no_anonymous_fun()])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("No problems.")
        |> or_fail_with("Expected a package with no Erlang file to pass")
      }),
      it("reads the texts of one pattern when another names nothing", fn() {
        // Arrange
        let root =
          create_package_with("pat-one-of-two", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "r\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["docs/*.md", "*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/README.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("stops a run at a text that is not UTF-8", fn() {
        // Arrange
        let root =
          create_package_with("pat-utf8", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        save_bytes(root <> "/data.txt", <<255, 254, 65>>)

        // Act
        let text =
          create_standards_with([whole_text_rule(["data.txt"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "data.txt: is not UTF-8 text, so no rule reads it: take it out of the paths of the rule with set_exclude, or change the paths\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the bytes that are not text to stop the run")
      }),
      it("stops a run at a text with a zero byte", fn() {
        // Arrange
        let root =
          create_package_with("pat-zero", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        save_bytes(root <> "/data.txt", <<65, 0, 66>>)

        // Act
        let text =
          create_standards_with([whole_text_rule(["data.txt"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "data.txt: has a zero byte, so no rule reads it: take it out of the paths of the rule with set_exclude, or change the paths\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the zero byte to stop the run")
      }),
      it("stops a run at a text with more than 1,000,000 bytes", fn() {
        // Arrange
        let root =
          create_package_with("pat-big", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        save_file(root <> "/big.txt", repeat("a", 1_000_001))

        // Act
        let text =
          create_standards_with([whole_text_rule(["big.txt"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "big.txt: has 1000001 bytes, more than 1000000, so no rule reads it: take it out of the paths of the rule with set_exclude, or change the paths\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
        )
        |> or_fail_with("Expected the size to stop the run")
      }),
      it("reads a text of exactly 1,000,000 bytes", fn() {
        // Arrange
        let root =
          create_package_with("pat-limit", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        save_file(root <> "/big.txt", repeat("a", 1_000_000))

        // Act
        let text =
          create_standards_with([whole_text_rule(["big.txt"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/big.txt: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("gives a check with no path each path, also of an image", fn() {
        // Arrange
        let root =
          create_package_with("paths-all", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        save_bytes(root <> "/logo.png", <<137, 80, 78, 71, 0, 255>>)

        // Act
        let text =
          create_standards_with([listed_paths_rule()])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Paths, 1 error\n"
          <> root
          <> "/gleam.toml: [Test.Paths] gleam.toml logo.png src/a.gleam\n\n1 problem.",
        )
        |> or_fail_with("Expected each path, and no read of the image")
      }),
      it("follows no link to a folder", fn() {
        // Arrange
        let root =
          create_package_with("pat-loop", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("docs/a.md", "a\n"),
          ])
        create_link(target: "..", at: root <> "/docs/loop")

        // Act
        let text =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/docs/a.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("reads a text through a link to a file", fn() {
        // Arrange
        let root =
          create_package_with("pat-file-link", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("real.md", "r\n"),
          ])
        create_link(target: "real.md", at: root <> "/notes.md")

        // Act
        let text =
          create_standards_with([whole_text_rule(["notes.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/notes.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the files that the rule reads")
      }),
      it("reports no missing file when the run checks only src", fn() {
        // Arrange
        let root =
          create_package_with("missing-src", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([missing_file_rule(["LICENSE"])])
          |> set_root(root)
          |> set_run_paths(["src"])
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("No problems.")
        |> or_fail_with("Expected no problem outside the paths of the run")
      }),
      it("reports nothing when the file is there", fn() {
        // Arrange
        let root =
          create_package_with("missing-there", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("LICENSE", "MIT\n"),
          ])

        // Act
        let text =
          create_standards_with([missing_file_rule(["LICENSE"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("No problems.")
        |> or_fail_with("Expected no problem for a file that is there")
      }),
      it("covers a missing file with an exception of the standards", fn() {
        // Arrange
        let root =
          create_package_with("missing-excepted", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        let missing = missing_file_rule(["LICENSE"])

        // Act
        let text =
          create_standards_with([missing])
          |> set_root(root)
          |> add_exception(
            missing,
            file: "LICENSE",
            reason: "the package is private",
          )
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to cover the missing file")
      }),
      it("reports a whole text with its path alone", fn() {
        // Arrange
        let root =
          create_package_with("whole-text", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("NOTES.md", "n\n"),
          ])

        // Act
        let text =
          create_standards_with([whole_text_rule(["NOTES.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Whole, 1 error\n"
          <> root
          <> "/NOTES.md: [Test.Whole] whole\n\n1 problem.",
        )
        |> or_fail_with("Expected the path with no line")
      }),
      it("gives a missing file no line of code in the agent report", fn() {
        // Arrange
        let root =
          create_package_with("missing-agent", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          run_with_reporter(
            create_standards_with([missing_file_rule(["LICENSE"])])
              |> set_root(root),
            create_agent_reporter(),
          ).output

        // Assert
        text
        |> should
        |> be_equal(
          "Test.Missing, 1 error\n- "
          <> root
          <> "/LICENSE: no LICENSE\nResult: 1 problem, exit code 1.",
        )
        |> or_fail_with("Expected no code line for a missing file")
      }),
      it("gives a missing file no region in the SARIF log", fn() {
        // Arrange
        let root =
          create_package_with("missing-sarif", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          run_with_reporter(
            create_standards_with([missing_file_rule(["LICENSE"])])
              |> set_root(root),
            create_sarif_reporter(),
          ).output

        // Assert
        text
        |> should
        |> contain_string(
          "\"locations\":[{\"physicalLocation\":{\"artifactLocation\":{\"uri\":\""
          <> root
          <> "/LICENSE\"}}}]",
        )
        |> or_fail_with("Expected a location with no region")
      }),
      it("gives no path for a FIFO", fn() {
        // Arrange
        let root =
          create_package_with("paths-fifo", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])
        create_fifo(root <> "/pipe")

        // Act
        let text =
          create_standards_with([listed_paths_rule()])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Paths, 1 error\n"
          <> root
          <> "/gleam.toml: [Test.Paths] gleam.toml src/a.gleam\n\n1 problem.",
        )
        |> or_fail_with("Expected no path for the FIFO")
      }),
      it("gives no path for a link to a folder", fn() {
        // Arrange
        let root =
          create_package_with("paths-dangling", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("docs/a.md", "a\n"),
          ])
        create_link(target: "docs", at: root <> "/manual")

        // Act
        let text =
          create_standards_with([listed_paths_rule()])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Paths, 1 error\n"
          <> root
          <> "/gleam.toml: [Test.Paths] docs/a.md gleam.toml src/a.gleam\n\n1 problem.",
        )
        |> or_fail_with("Expected no path through a link to a folder")
      }),
      it("stops a run at a folder that it cannot read", fn() {
        // Arrange
        let root =
          create_package_with("paths-locked", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("docs/a.md", "a\n"),
          ])
        set_no_permissions(root <> "/docs")

        // Act
        let text =
          create_standards_with([listed_paths_rule()])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()
        set_full_permissions(root <> "/docs")

        // Assert
        text
        |> start_with(root <> "/docs: could not read: Permission denied\n")
        |> or_fail_with("Expected the folder that the walk cannot read")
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
      it("reports a file that the package does not have", fn() {
        // Arrange
        let root =
          create_package_with("texts-no-license", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
          ])

        // Act
        let text =
          create_standards_with([missing_file_rule(["LICENSE"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Missing, 1 error\n"
          <> root
          <> "/LICENSE: [Test.Missing] no LICENSE\n\n1 problem.",
        )
        |> or_fail_with("Expected the missing file with its path alone")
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
      it("says that a text under a file does not exist", fn() {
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
        |> start_with(
          "NOTES.md/inner.md: no such file, and Test.LineOne reads it: add the file, or change the paths of the rule",
        )
        |> or_fail_with("Expected the path under a file to be missing")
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
