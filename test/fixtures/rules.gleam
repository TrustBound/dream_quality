//// The rule values the suites run: the inline rule the engine suite composes
//// with the defaults, and the host rule the nolint suite runs alone.

import dream_standards.{type Rule, Finding, Rule}
import dream_standards/severity
import glance

/// The trivial rule with one finding, whatever the snapshot: the engine
/// suite runs it beside NoNestedCase to prove several rules can run over one
/// snapshot.
pub fn always_offending_rule() -> Rule {
  Rule(
    name: "Test.Always",
    department: "Test",
    description: "Always offends.",
    standards_url: "https://example.com/standards",
    default_severity: severity.Error,
    check: fn(_) {
      [
        Finding(span: glance.Span(start: 0, end: 1), message: "always"),
      ]
    },
  )
}

/// The host's own rule: nolint suppression works for rules the defaults do
/// not know, as long as the rule ran.
pub fn host_no_todo_rule() -> Rule {
  Rule(
    name: "Host.NoTodo",
    department: "Host",
    description: "The host's own rule: flag every constant one.",
    standards_url: "https://example.com/standards.md",
    default_severity: severity.Error,
    check: fn(_snapshot) {
      [
        Finding(
          span: glance.Span(start: 20, end: 21),
          message: "the host found something",
        ),
      ]
    },
  )
}
