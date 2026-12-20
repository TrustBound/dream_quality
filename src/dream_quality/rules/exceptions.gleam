//// The four rules that look after the exceptions of a run: the `nolint`
//// comments. Unlike the optional rules, these four are on in each new
//// standards, because an exception hides a problem, and a reviewer must be
//// able to trust each one. A team changes one with `set_rule`, such as
//// `set_rule(unused() |> set_severity(Warn))`, or turns it off with
//// `set_severity(Off)`.
////
//// The checks of these rules find nothing by themselves. The run reports
//// their problems when it reads the `nolint` comments of a file, and only
//// for a rule that is on and covers the file.

import dream_quality.{
  type Files, type Finding, type Rule, type Settings, OnModules, create_rule,
  set_why,
}
import dream_quality/internal/exceptions/exception_rules

/// Makes the rule `Exceptions.NoReason`: each `nolint` comment gives its
/// reason after `--`.
///
/// Returns the rule. It has no setting.
///
/// ### Change the rules of the exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/exception_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/rules/exceptions.{no_reason, unused}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{type Standards, create_standards, set_rule}
///
/// /// The four rules of the exceptions are on in each new standards. This
/// /// team makes an exception that covers nothing a warning, and turns off
/// /// the rule that asks for a reason.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> set_rule(unused() |> set_severity(Warn))
///   |> set_rule(no_reason() |> set_severity(Off))
/// }
/// ```
pub fn no_reason() -> Rule {
  create_rule(
    name: exception_rules.no_reason,
    description: "A nolint comment gives its reason after --.",
    check: OnModules(find_nothing),
  )
  |> set_why(
    "A reviewer can only check an exception that says why the rule does not hold here.",
  )
}

/// Makes the rule `Exceptions.UnknownRule`: each `nolint` comment names a
/// rule of the run.
///
/// Returns the rule. It has no setting.
///
/// ### Change the rules of the exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/exception_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/rules/exceptions.{no_reason, unused}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{type Standards, create_standards, set_rule}
///
/// /// The four rules of the exceptions are on in each new standards. This
/// /// team makes an exception that covers nothing a warning, and turns off
/// /// the rule that asks for a reason.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> set_rule(unused() |> set_severity(Warn))
///   |> set_rule(no_reason() |> set_severity(Off))
/// }
/// ```
pub fn unknown_rule() -> Rule {
  create_rule(
    name: exception_rules.unknown_rule,
    description: "A nolint comment names a rule of the run.",
    check: OnModules(find_nothing),
  )
  |> set_why(
    "A comment with a misspelled rule name covers nothing, and the problem that it was meant for stays.",
  )
}

/// Makes the rule `Exceptions.Repeated`: no two `nolint` comments name the
/// same rule for the same line.
///
/// Returns the rule. It has no setting.
///
/// ### Change the rules of the exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/exception_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/rules/exceptions.{no_reason, unused}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{type Standards, create_standards, set_rule}
///
/// /// The four rules of the exceptions are on in each new standards. This
/// /// team makes an exception that covers nothing a warning, and turns off
/// /// the rule that asks for a reason.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> set_rule(unused() |> set_severity(Warn))
///   |> set_rule(no_reason() |> set_severity(Off))
/// }
/// ```
pub fn repeated() -> Rule {
  create_rule(
    name: exception_rules.repeated,
    description: "A nolint comment does not repeat another for the same rule and line.",
    check: OnModules(find_nothing),
  )
  |> set_why(
    "Two reasons for one exception leave a reviewer to guess which one is true.",
  )
}

/// Makes the rule `Exceptions.Unused`: each `nolint` comment covers a
/// problem of its rule. It needs the rule of the comment to run, so
/// `--only=Exceptions.Unused` cannot run it alone.
///
/// Returns the rule. It has no setting.
///
/// ### Change the rules of the exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/exception_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/rules/exceptions.{no_reason, unused}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{type Standards, create_standards, set_rule}
///
/// /// The four rules of the exceptions are on in each new standards. This
/// /// team makes an exception that covers nothing a warning, and turns off
/// /// the rule that asks for a reason.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> set_rule(unused() |> set_severity(Warn))
///   |> set_rule(no_reason() |> set_severity(Off))
/// }
/// ```
pub fn unused() -> Rule {
  create_rule(
    name: exception_rules.unused,
    description: "A nolint comment covers a problem of its rule.",
    check: OnModules(find_nothing),
  )
  |> set_why(
    "When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.",
  )
}

/// Gets the four rules, in the order of the docs. `create_standards` starts
/// with these.
///
/// Returns `no_reason`, `unknown_rule`, `repeated` and `unused`.
///
/// ### Change the rules of the exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/exception_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/rules/exceptions.{no_reason, unused}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{type Standards, create_standards, set_rule}
///
/// /// The four rules of the exceptions are on in each new standards. This
/// /// team makes an exception that covers nothing a warning, and turns off
/// /// the rule that asks for a reason.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> set_rule(unused() |> set_severity(Warn))
///   |> set_rule(no_reason() |> set_severity(Off))
/// }
/// ```
pub fn get_exception_rules() -> List(Rule) {
  [no_reason(), unknown_rule(), repeated(), unused()]
}

fn find_nothing(_files: Files, _settings: Settings) -> List(Finding) {
  []
}
