//// The four rules that look after the `nolint` comments of a run. Each one
//// reports one thing, so a report names what is wrong. The tool keeps
//// these names for itself.

import gleam/list
import gleam/string

/// One rule of the exceptions: its name and what it reports.
pub type ExceptionRule {
  ExceptionRule(name: String, description: String)
}

/// The rule of a `nolint` comment with no reason after `--`.
pub const no_reason = "Exceptions.NoReason"

/// The rule of a `nolint` comment for a rule that the run does not have.
pub const unknown_rule = "Exceptions.UnknownRule"

/// The rule of a second `nolint` comment for one rule and one line.
pub const repeated = "Exceptions.Repeated"

/// The rule of a `nolint` comment that covers no problem of its rule.
pub const unused = "Exceptions.Unused"

/// Gets the four rules, in the order of the docs.
pub fn get_exception_rules() -> List(ExceptionRule) {
  [
    ExceptionRule(
      name: no_reason,
      description: "A nolint comment gives its reason after --.",
    ),
    ExceptionRule(
      name: unknown_rule,
      description: "A nolint comment names a rule of the run.",
    ),
    ExceptionRule(
      name: repeated,
      description: "A nolint comment does not repeat another for the same rule and line.",
    ),
    ExceptionRule(
      name: unused,
      description: "A nolint comment covers a problem of its rule.",
    ),
  ]
}

/// Checks whether a name is one of the four, in any case.
pub fn is_exception_rule_name(name: String) -> Bool {
  list.any(get_exception_rules(), has_name(_, string.lowercase(name)))
}

fn has_name(rule: ExceptionRule, lowercase_name: String) -> Bool {
  string.lowercase(rule.name) == lowercase_name
}
