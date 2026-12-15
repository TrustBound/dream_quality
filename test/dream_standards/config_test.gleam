//// The strict config parse: every validation branch, the severity
//// precedence, and the error shapes. No filesystem here; the discovery
//// tests live in config_fs_test.

import dream_standards/internal/config
import dream_standards/severity
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{type AssertionResult, AssertionFailed, AssertionOk}
import dream_test/unit.{describe, it}
import gleam/dict
import gleam/option.{Some}

/// Runs every check and reports the first failure, so a test can hold more
/// than one assertion and still return the single Result `it` expects.
fn all(
  checks: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case checks {
    [] -> Ok(AssertionOk)
    [first, ..rest] -> continue_all(first, rest)
  }
}

fn continue_all(
  first: Result(AssertionResult, String),
  rest: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case first {
    Error(message) -> Error(message)
    // or_fail_with wraps a failed assertion in Ok, so the failure lives
    // inside the Ok: an AssertionFailed fails the test.
    Ok(AssertionFailed(failure)) -> Error(failure.message)
    Ok(_) -> all(rest)
  }
}

fn describe_error(error: config.ConfigError) -> String {
  case error {
    config.Unreadable(path:, detail:) -> "unreadable " <> path <> ": " <> detail
    config.Unparseable(path:, detail:) ->
      "unparseable " <> path <> ": " <> detail
    config.UnknownKey(key:) -> "unknown key " <> key
    config.UnknownRule(name:) -> "unknown rule " <> name
    config.UnknownDepartment(name:) -> "unknown department " <> name
    config.InvalidSeverity(value:) -> "invalid severity " <> value
    config.WrongType(key:, expected:) -> key <> " should be " <> expected
    config.NoPackage(path:) -> "no package at " <> path
    config.DifferentPackages(path:) -> "different package at " <> path
  }
}

pub fn tests() -> TestSuite {
  describe("internal/config", [
    it("describes every config error with its path and message", fn() {
      // Act
      let described = #(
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

      // Assert
      described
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
      // Arrange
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

      // Act
      let parsed = config.parse(source)

      // Assert
      case parsed {
        Ok(cfg) ->
          all([
            cfg.paths
              |> should
              |> be_equal(["src", "test"])
              |> or_fail_with("Expected the paths to parse in order"),
            cfg.exclude
              |> should
              |> be_equal(["test/fixtures/**"])
              |> or_fail_with("Expected the exclude globs"),
            dict.get(cfg.departments, "Lint")
              |> should
              |> be_equal(
                Ok(
                  config.RuleSetting(
                    severity: Some(severity.Error),
                    exclude: [],
                  ),
                ),
              )
              |> or_fail_with("Expected the Lint department setting"),
            dict.get(cfg.rules, "Lint.NoNestedCase")
              |> should
              |> be_equal(
                Ok(
                  config.RuleSetting(severity: Some(severity.Warn), exclude: []),
                ),
              )
              |> or_fail_with("Expected the rule setting"),
            dict.get(cfg.rules, "Naming.NoModulePrefix")
              |> should
              |> be_equal(
                Ok(
                  config.RuleSetting(severity: Some(severity.Off), exclude: [
                    "src/generated/**",
                  ]),
                ),
              )
              |> or_fail_with("Expected the rule exclude"),
          ])
        Error(cause) -> panic as { describe_error(cause) }
      }
    }),
    it("accepts a standards table with nothing in it", fn() {
      // Act
      let parsed = config.parse("[standards]\n")

      // Assert
      case parsed {
        Ok(cfg) ->
          all([
            cfg.paths
              |> should
              |> be_equal([])
              |> or_fail_with("Expected no paths"),
            dict.is_empty(cfg.departments)
              |> should
              |> be_equal(True)
              |> or_fail_with("Expected no departments"),
          ])
        Error(cause) -> panic as { describe_error(cause) }
      }
    }),
    it("accepts an inline standards table", fn() {
      // Act
      let parsed = config.parse("standards = { paths = [\"src\"] }\n")

      // Assert
      case parsed {
        Ok(cfg) ->
          cfg.paths
          |> should
          |> be_equal(["src"])
          |> or_fail_with("Expected src")
        Error(cause) -> panic as { describe_error(cause) }
      }
    }),
    it("accepts inline rules inside an inline department", fn() {
      // Act
      let parsed =
        config.parse(
          "standards = { Lint = { severity = \"off\", "
          <> "NoNestedCase = { severity = \"warn\" } } }\n",
        )

      // Assert
      case parsed {
        Ok(cfg) ->
          all([
            dict.get(cfg.departments, "Lint")
              |> should
              |> be_equal(
                Ok(
                  config.RuleSetting(severity: Some(severity.Off), exclude: []),
                ),
              )
              |> or_fail_with("Expected the inline department setting"),
            dict.get(cfg.rules, "Lint.NoNestedCase")
              |> should
              |> be_equal(
                Ok(
                  config.RuleSetting(severity: Some(severity.Warn), exclude: []),
                ),
              )
              |> or_fail_with("Expected the inline rule setting"),
          ])
        Error(cause) -> panic as { describe_error(cause) }
      }
    }),
    it("rejects a config with no standards table", fn() {
      // Act: an empty document has no top-level keys at all.
      let parsed = config.parse("")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownKey(key: "standards")))
      |> or_fail_with("Expected the missing standards table to be an error")
    }),
    it("rejects an unknown top-level key", fn() {
      // Act
      let parsed = config.parse("[tool]\nx = 1\n[standards]\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownKey(key: "tool")))
      |> or_fail_with("Expected the unknown top-level table to be an error")
    }),
    it("rejects standards that is not a table", fn() {
      // Act
      let parsed = config.parse("standards = 5\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.WrongType(key: "standards", expected: "table")))
      |> or_fail_with("Expected the wrong type for standards")
    }),
    it("rejects paths that is not an array", fn() {
      // Act
      let parsed = config.parse("[standards]\npaths = \"src\"\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.WrongType(key: "paths", expected: "array")))
      |> or_fail_with("Expected paths to be an array")
    }),
    it("rejects an array item that is not a string", fn() {
      // Act
      let parsed = config.parse("[standards]\npaths = [\"src\", 5]\n")

      // Assert
      parsed
      |> should
      |> be_equal(
        Error(config.WrongType(key: "paths", expected: "array of strings")),
      )
      |> or_fail_with("Expected the array item to be a string")
    }),
    it("rejects an unknown department", fn() {
      // Act
      let parsed = config.parse("[standards.Style]\nseverity = \"error\"\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownDepartment(name: "Style")))
      |> or_fail_with("Expected the unknown department to be an error")
    }),
    it("rejects an unknown rule", fn() {
      // Act
      let parsed = config.parse("[standards.Lint.Nope]\nseverity = \"error\"\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownRule(name: "Lint.Nope")))
      |> or_fail_with("Expected the unknown rule to be an error")
    }),
    it("rejects an unknown key inside a setting", fn() {
      // Act
      let parsed = config.parse("[standards.Lint]\nenabled = true\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownKey(key: "enabled")))
      |> or_fail_with("Expected the enabled key to be an error")
    }),
    it("rejects a setting that is not a table", fn() {
      // Act
      let parsed = config.parse("[standards]\nLint = 5\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.WrongType(key: "Lint", expected: "table")))
      |> or_fail_with("Expected the setting to be a table")
    }),
    it("accepts an inline setting", fn() {
      // Act
      let parsed = config.parse("[standards]\nLint = { severity = \"off\" }\n")

      // Assert
      case parsed {
        Ok(cfg) ->
          dict.get(cfg.departments, "Lint")
          |> should
          |> be_equal(
            Ok(config.RuleSetting(severity: Some(severity.Off), exclude: [])),
          )
          |> or_fail_with("Expected the inline department setting")
        Error(cause) -> panic as { describe_error(cause) }
      }
    }),
    it("maps each valid severity", fn() {
      // Act
      let assert Ok(a) =
        config.parse("[standards.Lint]\nseverity = \"error\"\n")
      let assert Ok(b) = config.parse("[standards.Lint]\nseverity = \"warn\"\n")
      let assert Ok(c) = config.parse("[standards.Lint]\nseverity = \"off\"\n")

      // Assert
      all([
        a.departments
          |> dict.get("Lint")
          |> should
          |> be_equal(
            Ok(config.RuleSetting(severity: Some(severity.Error), exclude: [])),
          )
          |> or_fail_with("Expected error severity"),
        b.departments
          |> dict.get("Lint")
          |> should
          |> be_equal(
            Ok(config.RuleSetting(severity: Some(severity.Warn), exclude: [])),
          )
          |> or_fail_with("Expected warn severity"),
        c.departments
          |> dict.get("Lint")
          |> should
          |> be_equal(
            Ok(config.RuleSetting(severity: Some(severity.Off), exclude: [])),
          )
          |> or_fail_with("Expected off severity"),
      ])
    }),
    it("rejects an invalid severity", fn() {
      // Act
      let parsed = config.parse("[standards.Lint]\nseverity = \"loud\"\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.InvalidSeverity(value: "loud")))
      |> or_fail_with("Expected the invalid severity to be an error")
    }),
    it("rejects a severity that is not a string", fn() {
      // Act
      let parsed = config.parse("[standards.Lint]\nseverity = 1\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.WrongType(key: "severity", expected: "string")))
      |> or_fail_with("Expected the severity to be a string")
    }),
    it("rejects a rule exclude that is not an array", fn() {
      // Act
      let parsed =
        config.parse("[standards.Lint.NoErrorDiscard]\nexclude = \"src\"\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.WrongType(key: "exclude", expected: "array")))
      |> or_fail_with("Expected the rule exclude to be an array")
    }),
    it("accepts warn_fails as a boolean", fn() {
      // Act
      let on = config.parse("[standards]\nwarn_fails = true\n")
      let off = config.parse("[standards]\nwarn_fails = false\n")

      // Assert
      all([
        case on {
          Ok(cfg) ->
            cfg.warn_fails
            |> should
            |> be_equal(True)
            |> or_fail_with("Expected warn_fails to parse as on")
          Error(cause) -> panic as { describe_error(cause) }
        },
        case off {
          Ok(cfg) ->
            cfg.warn_fails
            |> should
            |> be_equal(False)
            |> or_fail_with("Expected warn_fails to parse as off")
          Error(cause) -> panic as { describe_error(cause) }
        },
      ])
    }),
    it("rejects warn_fails that is not a boolean", fn() {
      // Act
      let parsed = config.parse("[standards]\nwarn_fails = \"yes\"\n")

      // Assert
      case parsed {
        Ok(_) -> panic as "expected a wrong-type error"
        Error(cause) ->
          describe_error(cause)
          |> should
          |> be_equal("warn_fails should be boolean")
          |> or_fail_with("Expected the wrong type for warn_fails")
      }
    }),
    it("rejects inherit_from in v1", fn() {
      // Act: inherit_from is validated then ignored, so v1 rejects the key
      // outright. A validated no-op is worse than a missing feature.
      let parsed =
        config.parse(
          "[standards]\ninherit_from = [\"preset:dream\", \"shared.toml\"]\n",
        )

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownKey(key: "inherit_from")))
      |> or_fail_with("Expected the unknown key to be inherit_from")
    }),
    it("rejects a doubly prefixed preset reference", fn() {
      // Act: preset:preset:dream must not parse as dream. With inherit_from
      // rejected in v1, the key itself is the error.
      let parsed =
        config.parse("[standards]\ninherit_from = [\"preset:preset:dream\"]\n")

      // Assert
      parsed
      |> should
      |> be_equal(Error(config.UnknownKey(key: "inherit_from")))
      |> or_fail_with("Expected the doubly prefixed reference to be rejected")
    }),
    it("maps a TOML syntax error to Unparseable", fn() {
      // Act
      let assert Error(config.Unparseable(path: "dream_standards.toml", detail:)) =
        config.parse("[standards\npaths = []\n")

      // Assert
      detail
      |> should
      |> be_equal("unexpected \n, expected =")
      |> or_fail_with("Expected the tom error to be described")
    }),
    it("maps duplicate TOML keys to Unparseable", fn() {
      // Act: tom reports the repeated [standards] table as a duplicate key.
      let parsed = config.parse("[standards]\n[standards]\n")

      // Assert
      parsed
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
      // Arrange
      let assert Ok(cfg) =
        config.parse(
          "[standards.Lint]\nseverity = \"error\"\n"
          <> "[standards.Lint.NoNestedCase]\nseverity = \"warn\"\n",
        )

      // Act
      let resolved =
        config.severity_for(cfg, "Lint.NoNestedCase", severity.Error)

      // Assert
      resolved
      |> should
      |> be_equal(severity.Warn)
      |> or_fail_with("Expected the rule setting to win")
    }),
    it("falls back to the department severity", fn() {
      // Arrange
      let assert Ok(cfg) =
        config.parse("[standards.Lint]\nseverity = \"warn\"\n")

      // Act
      let resolved =
        config.severity_for(cfg, "Lint.NoErrorDiscard", severity.Error)

      // Assert
      resolved
      |> should
      |> be_equal(severity.Warn)
      |> or_fail_with("Expected the department setting to apply")
    }),
    it("falls back to the department when the rule sets no severity", fn() {
      // Arrange: the rule has an exclude but no severity.
      let assert Ok(cfg) =
        config.parse(
          "[standards.Lint]\nseverity = \"off\"\n"
          <> "[standards.Lint.NoErrorDiscard]\nexclude = [\"src/x.gleam\"]\n",
        )

      // Act
      let resolved =
        config.severity_for(cfg, "Lint.NoErrorDiscard", severity.Error)

      // Assert
      resolved
      |> should
      |> be_equal(severity.Off)
      |> or_fail_with("Expected the department severity to fill the gap")
    }),
    it("falls back to the default severity", fn() {
      // Arrange
      let assert Ok(cfg) = config.parse("[standards]\n")

      // Act
      let resolved =
        config.severity_for(cfg, "Lint.NoNestedCase", severity.Warn)

      // Assert
      resolved
      |> should
      |> be_equal(severity.Warn)
      |> or_fail_with("Expected the default severity")
    }),
    it("resolves a bare rule name to its own department", fn() {
      // Arrange: a name with no dot has no department, so nothing overrides.
      let assert Ok(cfg) = config.parse("[standards]\n")

      // Act
      let resolved = config.severity_for(cfg, "Bare", severity.Error)

      // Assert
      resolved
      |> should
      |> be_equal(severity.Error)
      |> or_fail_with("Expected the default for a bare name")
    }),
    it("gives the rule exclude first, then the department", fn() {
      // Arrange
      let assert Ok(cfg) =
        config.parse(
          "[standards.Lint]\nexclude = [\"src/dept/**\"]\n"
          <> "[standards.Lint.NoErrorDiscard]\nexclude = [\"src/rule/**\"]\n",
        )

      // Act
      let rule_exclude = config.setting_exclude(cfg, "Lint.NoErrorDiscard")
      let dept_exclude = config.setting_exclude(cfg, "Lint.NoNestedCase")
      let none = config.setting_exclude(cfg, "Naming.NoModulePrefix")

      // Assert
      all([
        rule_exclude
          |> should
          |> be_equal(["src/rule/**"])
          |> or_fail_with("Expected the rule exclude"),
        dept_exclude
          |> should
          |> be_equal(["src/dept/**"])
          |> or_fail_with("Expected the department exclude"),
        none
          |> should
          |> be_equal([])
          |> or_fail_with("Expected no exclude"),
      ])
    }),
  ])
}
