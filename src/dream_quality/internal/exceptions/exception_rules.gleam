//// The names of the four rules that look after the exceptions of a run.
//// The engine reports each kind of problem of a `nolint` comment under one
//// of them, and only when that rule runs.

/// The rule of a `nolint` comment with no reason after `--`.
pub const no_reason = "Exceptions.NoReason"

/// The rule of a `nolint` comment for a rule that the run does not have.
pub const unknown_rule = "Exceptions.UnknownRule"

/// The rule of a second `nolint` comment for one rule and one line.
pub const repeated = "Exceptions.Repeated"

/// The rule of a `nolint` comment that covers no problem of its rule.
pub const unused = "Exceptions.Unused"

/// The names of the four, in the order of the docs.
pub const names = [no_reason, unknown_rule, repeated, unused]
