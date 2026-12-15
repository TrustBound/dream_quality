//// The strict config parse: every validation branch, the severity
//// precedence, and the error shapes. No filesystem here; the discovery
//// tests live in config_fs_test.

import dream_standards/internal/config
import dream_standards/severity
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/dict
import gleam/option.{None, Some}
import matchers/department_setting.{department_setting}
import matchers/parse_config.{parse_config}
import matchers/rule_setting.{rule_setting}
import matchers/setting_exclude.{setting_exclude}
import matchers/severity_for.{severity_for}

pub fn tests() -> TestSuite {
  describe("internal/config", [
    it("describes every config error with its path and message", fn() {
      #(
        config.describe(config.Unreadable(path: "a.toml", detail: "d")),
        config.describe(config.Unparseable(path: "b.toml", detail: "d")),
        config.describe(config.UnknownKey(key: "nope")),
        config.describe(config.UnknownRule(name: "Lint.Nope")),
        config.describe(config.UnknownDepartment(name: "Nope")),
        config.describe(config.InvalidSeverity(value: "loud")),
        config.describe(config.WrongType(key: "paths", expected: "array")),
        config.describe(config.NoPackage(path: "nowhere")),
        config.describe(config.DifferentPackages(path: "other")),
      )
      |> should
      |> be_equal(#(
        #("a.toml", "could not read a.toml: d"),
        #("b.toml", "could not parse b.toml: d"),
        #("", "unknown config key: nope"),
        #("", "unknown rule in config: Lint.Nope"),
        #("", "unknown department in config: Nope"),
        #("", "invalid severity: loud"),
        #("", "config key paths must be array"),
        #("nowhere", "no gleam.toml found at or above nowhere"),
        #("other", "other belongs to a different package"),
      ))
      |> or_fail_with("Expected each error's path and developer-facing message")
    }),
    it("parses the full config from the plan", fn() {
      let source =
        "[standards]\n"
        <> "paths = [\"src\", \"test\"]\n"
        <> "exclude = [\"test/fixtures/**\"]\n"
        <> "\n"
        <> "[standards.Lint]\n"
        <> "severity = \"error\"\n"
        <> "\n"
        <> "[standards.Lint.NoNestedCase]\n"
        <> "severity = \"warn\"\n"
        <> "\n"
        <> "[standards.Naming.NoModulePrefix]\n"
        <> "severity = \"off\"\n"
        <> "exclude = [\"src/generated/**\"]\n"
      source
      |> should
      |> parse_config()
      |> be_equal(config.Config(
        paths: ["src", "test"],
        exclude: ["test/fixtures/**"],
        warn_fails: False,
        departments: dict.from_list([
          #(
            "Lint",
            config.RuleSetting(severity: Some(severity.Error), exclude: []),
          ),
          // The rule's table names its department, so the department
          // exists with no setting of its own.
          #("Naming", config.RuleSetting(severity: None, exclude: [])),
        ]),
        rules: dict.from_list([
          #(
            "Lint.NoNestedCase",
            config.RuleSetting(severity: Some(severity.Warn), exclude: []),
          ),
          #(
            "Naming.NoModulePrefix",
            config.RuleSetting(severity: Some(severity.Off), exclude: [
              "src/generated/**",
            ]),
          ),
        ]),
      ))
      |> or_fail_with("Expected the plan's config, field by field")
    }),
    it("accepts a standards table with nothing in it", fn() {
      "[standards]\n"
      |> should
      |> parse_config()
      |> be_equal(config.Config(
        paths: [],
        exclude: [],
        warn_fails: False,
        departments: dict.new(),
        rules: dict.new(),
      ))
      |> or_fail_with("Expected the empty standards table to parse")
    }),
    it("accepts an inline standards table", fn() {
      "standards = { paths = [\"src\"] }\n"
      |> should
      |> parse_config()
      |> be_equal(config.Config(
        paths: ["src"],
        exclude: [],
        warn_fails: False,
        departments: dict.new(),
        rules: dict.new(),
      ))
      |> or_fail_with("Expected the inline table to parse")
    }),
    it("accepts inline rules inside an inline department", fn() {
      let source =
        "standards = { Lint = { severity = \"off\", "
        <> "NoNestedCase = { severity = \"warn\" } } }\n"
      source
      |> should
      |> parse_config()
      |> department_setting("Lint")
      |> be_equal(config.RuleSetting(severity: Some(severity.Off), exclude: []))
      |> or_fail_with("Expected the inline department setting")
    }),
    it("parses the inline rule inside the inline department", fn() {
      let source =
        "standards = { Lint = { severity = \"off\", "
        <> "NoNestedCase = { severity = \"warn\" } } }\n"
      source
      |> should
      |> parse_config()
      |> rule_setting("Lint.NoNestedCase")
      |> be_equal(
        config.RuleSetting(severity: Some(severity.Warn), exclude: []),
      )
      |> or_fail_with("Expected the inline rule setting")
    }),
    it("rejects a config with no standards table", fn() {
      // Act: an empty document has no top-level keys at all.
      config.parse("")
      |> should
      |> be_equal(Error(config.UnknownKey(key: "standards")))
      |> or_fail_with("Expected the missing standards table to be an error")
    }),
    it("rejects an unknown top-level key", fn() {
      config.parse("[tool]\nx = 1\n[standards]\n")
      |> should
      |> be_equal(Error(config.UnknownKey(key: "tool")))
      |> or_fail_with("Expected the unknown top-level table to be an error")
    }),
    it("rejects standards that is not a table", fn() {
      config.parse("standards = 5\n")
      |> should
      |> be_equal(Error(config.WrongType(key: "standards", expected: "table")))
      |> or_fail_with("Expected the wrong type for standards")
    }),
    it("rejects paths that is not an array", fn() {
      config.parse("[standards]\npaths = \"src\"\n")
      |> should
      |> be_equal(Error(config.WrongType(key: "paths", expected: "array")))
      |> or_fail_with("Expected paths to be an array")
    }),
    it("rejects an array item that is not a string", fn() {
      config.parse("[standards]\npaths = [\"src\", 5]\n")
      |> should
      |> be_equal(
        Error(config.WrongType(key: "paths", expected: "array of strings")),
      )
      |> or_fail_with("Expected the array item to be a string")
    }),
    it("rejects an unknown department", fn() {
      config.parse("[standards.Style]\nseverity = \"error\"\n")
      |> should
      |> be_equal(Error(config.UnknownDepartment(name: "Style")))
      |> or_fail_with("Expected the unknown department to be an error")
    }),
    it("rejects an unknown rule", fn() {
      config.parse("[standards.Lint.Nope]\nseverity = \"error\"\n")
      |> should
      |> be_equal(Error(config.UnknownRule(name: "Lint.Nope")))
      |> or_fail_with("Expected the unknown rule to be an error")
    }),
    it("rejects an unknown key inside a setting", fn() {
      config.parse("[standards.Lint]\nenabled = true\n")
      |> should
      |> be_equal(Error(config.UnknownKey(key: "enabled")))
      |> or_fail_with("Expected the enabled key to be an error")
    }),
    it("rejects a setting that is not a table", fn() {
      config.parse("[standards]\nLint = 5\n")
      |> should
      |> be_equal(Error(config.WrongType(key: "Lint", expected: "table")))
      |> or_fail_with("Expected the setting to be a table")
    }),
    it("accepts an inline setting", fn() {
      "[standards]\nLint = { severity = \"off\" }\n"
      |> should
      |> parse_config()
      |> department_setting("Lint")
      |> be_equal(config.RuleSetting(severity: Some(severity.Off), exclude: []))
      |> or_fail_with("Expected the inline department setting")
    }),
    it("maps the error severity", fn() {
      "[standards.Lint]\nseverity = \"error\"\n"
      |> should
      |> parse_config()
      |> department_setting("Lint")
      |> be_equal(
        config.RuleSetting(severity: Some(severity.Error), exclude: []),
      )
      |> or_fail_with("Expected error severity")
    }),
    it("maps the warn severity", fn() {
      "[standards.Lint]\nseverity = \"warn\"\n"
      |> should
      |> parse_config()
      |> department_setting("Lint")
      |> be_equal(
        config.RuleSetting(severity: Some(severity.Warn), exclude: []),
      )
      |> or_fail_with("Expected warn severity")
    }),
    it("maps the off severity", fn() {
      "[standards.Lint]\nseverity = \"off\"\n"
      |> should
      |> parse_config()
      |> department_setting("Lint")
      |> be_equal(config.RuleSetting(severity: Some(severity.Off), exclude: []))
      |> or_fail_with("Expected off severity")
    }),
    it("rejects an invalid severity", fn() {
      config.parse("[standards.Lint]\nseverity = \"loud\"\n")
      |> should
      |> be_equal(Error(config.InvalidSeverity(value: "loud")))
      |> or_fail_with("Expected the invalid severity to be an error")
    }),
    it("rejects a severity that is not a string", fn() {
      config.parse("[standards.Lint]\nseverity = 1\n")
      |> should
      |> be_equal(Error(config.WrongType(key: "severity", expected: "string")))
      |> or_fail_with("Expected the severity to be a string")
    }),
    it("rejects a rule exclude that is not an array", fn() {
      config.parse("[standards.Lint.NoErrorDiscard]\nexclude = \"src\"\n")
      |> should
      |> be_equal(Error(config.WrongType(key: "exclude", expected: "array")))
      |> or_fail_with("Expected the rule exclude to be an array")
    }),
    it("accepts warn_fails as a boolean", fn() {
      "[standards]\nwarn_fails = true\n"
      |> should
      |> parse_config()
      |> be_equal(config.Config(
        paths: [],
        exclude: [],
        warn_fails: True,
        departments: dict.new(),
        rules: dict.new(),
      ))
      |> or_fail_with("Expected warn_fails to parse as on")
    }),
    it("accepts warn_fails off", fn() {
      "[standards]\nwarn_fails = false\n"
      |> should
      |> parse_config()
      |> be_equal(config.Config(
        paths: [],
        exclude: [],
        warn_fails: False,
        departments: dict.new(),
        rules: dict.new(),
      ))
      |> or_fail_with("Expected warn_fails to parse as off")
    }),
    it("rejects warn_fails that is not a boolean", fn() {
      config.parse("[standards]\nwarn_fails = \"yes\"\n")
      |> should
      |> be_equal(
        Error(config.WrongType(key: "warn_fails", expected: "boolean")),
      )
      |> or_fail_with("Expected the wrong type for warn_fails")
    }),
    it("rejects inherit_from in v1", fn() {
      // Act: inherit_from is validated then ignored, so v1 rejects the key
      // outright. A validated no-op is worse than a missing feature.
      config.parse(
        "[standards]\ninherit_from = [\"preset:dream\", \"shared.toml\"]\n",
      )
      |> should
      |> be_equal(Error(config.UnknownKey(key: "inherit_from")))
      |> or_fail_with("Expected the unknown key to be inherit_from")
    }),
    it("rejects a doubly prefixed preset reference", fn() {
      // Act: preset:preset:dream must not parse as dream. With inherit_from
      // rejected in v1, the key itself is the error.
      config.parse("[standards]\ninherit_from = [\"preset:preset:dream\"]\n")
      |> should
      |> be_equal(Error(config.UnknownKey(key: "inherit_from")))
      |> or_fail_with("Expected the doubly prefixed reference to be rejected")
    }),
    it("maps a TOML syntax error to Unparseable", fn() {
      config.parse("[standards\npaths = []\n")
      |> should
      |> be_equal(
        Error(config.Unparseable(
          path: "dream_standards.toml",
          detail: "unexpected \n, expected =",
        )),
      )
      |> or_fail_with("Expected the tom error to be described")
    }),
    it("maps duplicate TOML keys to Unparseable", fn() {
      // Act: tom reports the repeated [standards] table as a duplicate key.
      config.parse("[standards]\n[standards]\n")
      |> should
      |> be_equal(
        Error(config.Unparseable(
          path: "dream_standards.toml",
          detail: "duplicate key: standards",
        )),
      )
      |> or_fail_with("Expected the duplicate key to be mapped")
    }),
    it("lets the rule severity beat the department severity", fn() {
      let source =
        "[standards.Lint]\nseverity = \"error\"\n"
        <> "[standards.Lint.NoNestedCase]\nseverity = \"warn\"\n"
      source
      |> should
      |> parse_config()
      |> severity_for("Lint.NoNestedCase", severity.Error)
      |> be_equal(severity.Warn)
      |> or_fail_with("Expected the rule setting to win")
    }),
    it("falls back to the department severity", fn() {
      "[standards.Lint]\nseverity = \"warn\"\n"
      |> should
      |> parse_config()
      |> severity_for("Lint.NoErrorDiscard", severity.Error)
      |> be_equal(severity.Warn)
      |> or_fail_with("Expected the department setting to apply")
    }),
    it("falls back to the department when the rule sets no severity", fn() {
      // Arrange: the rule has an exclude but no severity.
      let source =
        "[standards.Lint]\nseverity = \"off\"\n"
        <> "[standards.Lint.NoErrorDiscard]\nexclude = [\"src/x.gleam\"]\n"
      source
      |> should
      |> parse_config()
      |> severity_for("Lint.NoErrorDiscard", severity.Error)
      |> be_equal(severity.Off)
      |> or_fail_with("Expected the department severity to fill the gap")
    }),
    it("falls back to the default severity", fn() {
      "[standards]\n"
      |> should
      |> parse_config()
      |> severity_for("Lint.NoNestedCase", severity.Warn)
      |> be_equal(severity.Warn)
      |> or_fail_with("Expected the default severity")
    }),
    it("resolves a bare rule name to its own department", fn() {
      // Arrange: a name with no dot has no department, so nothing overrides.
      "[standards]\n"
      |> should
      |> parse_config()
      |> severity_for("Bare", severity.Error)
      |> be_equal(severity.Error)
      |> or_fail_with("Expected the default for a bare name")
    }),
    it("gives the rule exclude first, then the department", fn() {
      let source =
        "[standards.Lint]\nexclude = [\"src/dept/**\"]\n"
        <> "[standards.Lint.NoErrorDiscard]\nexclude = [\"src/rule/**\"]\n"
      source
      |> should
      |> parse_config()
      |> setting_exclude("Lint.NoErrorDiscard")
      |> be_equal(["src/rule/**"])
      |> or_fail_with("Expected the rule exclude")
    }),
    it("falls back to the department exclude", fn() {
      let source =
        "[standards.Lint]\nexclude = [\"src/dept/**\"]\n"
        <> "[standards.Lint.NoErrorDiscard]\nexclude = [\"src/rule/**\"]\n"
      source
      |> should
      |> parse_config()
      |> setting_exclude("Lint.NoNestedCase")
      |> be_equal(["src/dept/**"])
      |> or_fail_with("Expected the department exclude")
    }),
    it("gives no exclude when neither carries one", fn() {
      let source =
        "[standards.Lint]\nexclude = [\"src/dept/**\"]\n"
        <> "[standards.Lint.NoErrorDiscard]\nexclude = [\"src/rule/**\"]\n"
      source
      |> should
      |> parse_config()
      |> setting_exclude("Naming.NoModulePrefix")
      |> be_equal([])
      |> or_fail_with("Expected no exclude")
    }),
  ])
}
