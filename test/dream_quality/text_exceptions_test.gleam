import dream_quality.{set_exceptions_allowed}
import dream_quality/standards.{set_root}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{create_package_with}
import fixtures/rule_sets.{create_standards_with}
import fixtures/text_rules.{whole_text_rule}
import fixtures/text_rules_words.{create_words_rule}
import matchers/output.{output}
import matchers/run_terminal.{run_terminal}

pub fn tests() -> TestSuite {
  describe("exceptions in texts", [
    group("Markdown", [
      it("covers the next line with a line exception", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-line", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "<!-- nolint:Test.Words -- a plan, not a task -->\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers the next line past a blank line", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-blank", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint:Test.Words -- a plan -->\n\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers one line only with a line exception", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-one", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint:Test.Words -- a plan -->\nTODO\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/README.md:3:1: [Test.Words] TODO\n\nExceptions: 1 in 1 file\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("reads a comment over several lines", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-lines", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!--\nnolint:Test.Words -- a plan\n-->\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("takes no exception from a comment inside a fence", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-fence", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "```md\n<!-- nolint:Test.Words -- a plan -->\nTODO\n```\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/README.md:3:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("takes no exception from a comment after text", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-after", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "TODO <!-- nolint:Test.Words -- a plan -->\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/README.md:1:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers a section down to the next heading of its level", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-section", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "# A\n<!-- nolint-section:Test.Words -- a plan -->\nTODO\n## B\nTODO\n# C\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/README.md:7:1: [Test.Words] TODO\n\nExceptions: 2 in 1 file\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers the section of the nearest heading above", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-inner", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "# A\nTODO\n## B\n<!-- nolint-section:Test.Words -- a plan -->\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/README.md:2:1: [Test.Words] TODO\n\nExceptions: 1 in 1 file\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("reports a section exception with no heading above it", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-no-heading", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "<!-- nolint-section:Test.Words -- a plan -->\n# A\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Exceptions.Unused, 1 error\n  When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.\n"
          <> root
          <> "/README.md:1:1: [Exceptions.Unused] this exception for Test.Words is not under a heading, so it covers nothing: put it under the heading of its section, or use nolint: for one line\n\nTest.Words, 1 error\n"
          <> root
          <> "/README.md:3:1: [Test.Words] TODO\n\n2 problems.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("takes no definition exception in Markdown", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-definition", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "<!-- nolint-definition:Test.Words -- a plan -->\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/README.md:2:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers each line with a file exception", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-file", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "TODO\n<!-- nolint-file:Test.Words -- a plan -->\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 2 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("shows a Markdown comment in the message of a missing reason", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-no-reason", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint:Test.Words -->\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Exceptions.NoReason, 1 error\n  A reviewer can only check an exception that says why the rule does not hold here.\n"
          <> root
          <> "/README.md:1:1: [Exceptions.NoReason] this exception for Test.Words has no reason: write why after --, such as <!-- nolint:Test.Words -- the reason -->\n\nTest.Words, 1 error\n"
          <> root
          <> "/README.md:2:1: [Test.Words] TODO\n\n2 problems.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("shows a section comment in the message of a missing reason", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-section-reason", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "# A\n<!-- nolint-section:Test.Words -->\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([create_words_rule(["README.md"])])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> contain_string(
          "such as <!-- nolint-section:Test.Words -- the reason -->",
        )
        |> or_fail_with("Expected the section word in the example")
      }),
      it("reports an exception for a rule that the run does not have", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-unknown", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint:Test.Nothing -- a plan -->\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Exceptions.UnknownRule, 1 error\n  A comment with a misspelled rule name covers nothing, and the problem that it was meant for stays.\n"
          <> root
          <> "/README.md:1:1: [Exceptions.UnknownRule] this exception names Test.Nothing, which is not a rule of the run: correct the name, or remove the exception\n\nTest.Words, 1 error\n"
          <> root
          <> "/README.md:2:1: [Test.Words] TODO\n\n2 problems.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("reports an exception that covers no problem", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-unused", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint:Test.Words -- a plan -->\ndone\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Exceptions.Unused, 1 error\n  When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.\n"
          <> root
          <> "/README.md:1:1: [Exceptions.Unused] this exception covers no problem of Test.Words on line 2: remove it\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("reports a second exception for the same line", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-repeated", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "<!-- nolint:Test.Words -- a plan -->\n<!-- nolint:Test.Words -- a plan -->\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Exceptions.Repeated, 1 error\n  Two reasons for one exception leave a reviewer to guess which one is true.\n"
          <> root
          <> "/README.md:2:1: [Exceptions.Repeated] this exception repeats one for Test.Words on line 3: remove one of them\n\nExceptions: 1 in 1 file\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers a problem about the whole file with a file exception", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-whole", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint-file:Test.Whole -- a plan -->\n"),
          ])

        // Act
        let text =
          create_standards_with([
            whole_text_rule(["README.md"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it(
        "does not cover a problem about the whole file with a line exception",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-md-whole-line", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #("README.md", "<!-- nolint:Test.Whole -- a plan -->\nx\n"),
            ])

          // Act
          let text =
            create_standards_with([
              whole_text_rule(["README.md"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Exceptions.Unused, 1 error\n  When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.\n"
            <> root
            <> "/README.md:1:1: [Exceptions.Unused] this exception covers no problem of Test.Whole on line 2: remove it\n\nTest.Whole, 1 error\n"
            <> root
            <> "/README.md: [Test.Whole] whole\n\n2 problems.",
          )
          |> or_fail_with("Expected the exception to apply as written")
        },
      ),
      it("covers nothing for a rule that allows no exception", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-forbidden", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("README.md", "<!-- nolint:Test.Words -- a plan -->\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]) |> set_exceptions_allowed(False),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 2 errors\n"
          <> root
          <> "/README.md:1:1: [Test.Words] Test.Words allows no exception in these standards, so this comment hides nothing: remove it, and change the code\n"
          <> root
          <> "/README.md:2:1: [Test.Words] TODO\n\n2 problems.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("reports each comment of a strict rule in Markdown", fn() {
        // Arrange
        let root =
          create_package_with("tx-md-strict-both", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "README.md",
              "<!-- nolint-file:Test.Words -- a plan -->\n\n<!-- nolint:Test.Words -- a plan -->\nTODO\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["README.md"]) |> set_exceptions_allowed(False),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 3 errors\n"
          <> root
          <> "/README.md:1:1: [Test.Words] Test.Words allows no exception in these standards, so this comment hides nothing: remove it, and change the code\n"
          <> root
          <> "/README.md:3:1: [Test.Words] Test.Words allows no exception in these standards, so this comment hides nothing: remove it, and change the code\n"
          <> root
          <> "/README.md:4:1: [Test.Words] TODO\n\n3 problems.",
        )
        |> or_fail_with("Expected the rule to report both comments")
      }),
    ]),
    group("files with # comments", [
      it("covers the next line in TOML", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-line", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("config.toml", "# nolint:Test.Words -- a plan\nTODO = 1\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers the next line past comments and blank lines", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-past", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "config.toml",
              "# nolint:Test.Words -- a plan\n# a note\n\nTODO = 1\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("takes no exception from a # after a space", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-indent", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("config.toml", "  # nolint:Test.Words -- a plan\nTODO = 1\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/config.toml:2:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it(
        "takes no exception from a # line inside a multi-line string of TOML",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-string", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "text = \"\"\"\n# nolint:Test.Words -- a plan\n\"\"\"\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Test.Words, 1 error\n"
            <> root
            <> "/config.toml:4:1: [Test.Words] TODO\n\n1 problem.",
          )
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "takes no exception from a # line inside a multi-line literal string of TOML",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-literal", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "text = '''\n# nolint:Test.Words -- a plan\n'''\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Test.Words, 1 error\n"
            <> root
            <> "/config.toml:4:1: [Test.Words] TODO\n\n1 problem.",
          )
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it("covers the next line after a multi-line string ends", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-after", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "config.toml",
              "text = \"\"\"\nx\n\"\"\"\n# nolint:Test.Words -- a plan\nTODO = 1\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the comments outside the strings only")
      }),
      it("covers the next line after three quotes in a comment", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-comment", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "config.toml",
              "# a \"\"\"\n# nolint:Test.Words -- a plan\nTODO = 1\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the comments outside the strings only")
      }),
      it("covers the next line after escaped quotes in a string", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-escaped", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "config.toml",
              "a = \"x \\\"\\\"\\\" y\"\n# nolint:Test.Words -- a plan\nTODO = 1\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the comments outside the strings only")
      }),
      it("covers the next line after three single quotes in a string", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-single", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "config.toml",
              "a = \"'''\"\nb = '\"\"\"'\n# nolint:Test.Words -- a plan\nTODO = 1\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the comments outside the strings only")
      }),
      it(
        "covers the next line after a long string that ends with four quotes",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-four", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "a = \"\"\"x\"\"\"\"\n# nolint:Test.Words -- a plan\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "covers the next line after a long literal string that ends with five quotes",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-five", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "a = '''x'''''\n# nolint:Test.Words -- a plan\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "covers the next line after a string that does not end on its line",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-open", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "a = \"x\n# nolint:Test.Words -- a plan\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "takes no exception from a # line after a backslash at the end of a line in a long string",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-slash", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "a = \"\"\"x \\\n# nolint:Test.Words -- a plan\n\"\"\"\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Test.Words, 1 error\n"
            <> root
            <> "/config.toml:4:1: [Test.Words] TODO\n\n1 problem.",
          )
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "takes no exception from a # line after an escaped quote in a long string",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-esc-long", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "a = \"\"\"x\\\"\"\"\n# nolint:Test.Words -- a plan\n\"\"\"\nTODO = 1\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Test.Words, 1 error\n"
            <> root
            <> "/config.toml:4:1: [Test.Words] TODO\n\n1 problem.",
          )
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "takes no exception from a # line inside a multi-line string with Windows line ends",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-crlf", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "a = \"\"\"\r\n# nolint:Test.Words -- a plan\r\n\"\"\"\r\nTODO = 1\r\n",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Test.Words, 1 error\n"
            <> root
            <> "/config.toml:4:1: [Test.Words] TODO\n\n1 problem.",
          )
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it(
        "takes no exception from a # line in a file that ends inside a long string",
        fn() {
          // Arrange
          let root =
            create_package_with("tx-toml-end", [
              #("src/a.gleam", "pub fn a() { 1 }\n"),
              #(
                "config.toml",
                "TODO = 1\na = \"\"\"\n# nolint:Test.Words -- a plan\nb = '''x\nc = 'y\nd = \"z",
              ),
            ])

          // Act
          let text =
            create_standards_with([
              create_words_rule(["config.toml"]),
            ])
            |> set_root(root)
            |> should
            |> run_terminal()
            |> output()

          // Assert
          text
          |> be_equal(
            "Test.Words, 1 error\n"
            <> root
            <> "/config.toml:1:1: [Test.Words] TODO\n\n1 problem.",
          )
          |> or_fail_with("Expected the comments outside the strings only")
        },
      ),
      it("takes no exception from a # after code", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-code-before", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("config.toml", "TODO = 1 # nolint:Test.Words -- a plan\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/config.toml:1:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("takes no section exception in TOML", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-section", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #(
              "config.toml",
              "# nolint-section:Test.Words -- a plan\nTODO = 1\n",
            ),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/config.toml:2:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers each line of YAML with a file exception", fn() {
        // Arrange
        let root =
          create_package_with("tx-yaml-file", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("ci.yml", "TODO: 1\n# nolint-file:Test.Words -- a plan\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["ci.yml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers the next line in a Makefile", fn() {
        // Arrange
        let root =
          create_package_with("tx-make-line", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("Makefile", "# nolint:Test.Words -- a plan\nTODO:\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["Makefile"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("covers the next line in a shell script", fn() {
        // Arrange
        let root =
          create_package_with("tx-shell-line", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("run.sh", "#!/bin/sh\n# nolint:Test.Words -- a plan\necho TODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["run.sh"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("shows a # comment in the message of a missing reason", fn() {
        // Arrange
        let root =
          create_package_with("tx-toml-no-reason", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("config.toml", "# nolint:Test.Words\nTODO = 1\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["config.toml"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Exceptions.NoReason, 1 error\n  A reviewer can only check an exception that says why the rule does not hold here.\n"
          <> root
          <> "/config.toml:1:1: [Exceptions.NoReason] this exception for Test.Words has no reason: write why after --, such as # nolint:Test.Words -- the reason\n\nTest.Words, 1 error\n"
          <> root
          <> "/config.toml:2:1: [Test.Words] TODO\n\n2 problems.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
      it("takes no exception from a text file of another kind", fn() {
        // Arrange
        let root =
          create_package_with("tx-txt-none", [
            #("src/a.gleam", "pub fn a() { 1 }\n"),
            #("notes.txt", "# nolint:Test.Words -- a plan\nTODO\n"),
          ])

        // Act
        let text =
          create_standards_with([
            create_words_rule(["notes.txt"]),
          ])
          |> set_root(root)
          |> should
          |> run_terminal()
          |> output()

        // Assert
        text
        |> be_equal(
          "Test.Words, 1 error\n"
          <> root
          <> "/notes.txt:2:1: [Test.Words] TODO\n\n1 problem.",
        )
        |> or_fail_with("Expected the exception to apply as written")
      }),
    ]),
  ])
}
