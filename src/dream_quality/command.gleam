//// The command of a package. A module in `dev/` builds the standards of the
//// team and gives them to `run_command`, and the team runs it with
//// `gleam run -m <module>`.

import dream_quality/standards.{type Standards}

/// Runs the command line with the rules and the settings of `standards`, over
/// the plain arguments of the program.
///
/// Returns nothing. It prints the report and halts with the exit code of the
/// run: 0 when the run is clean, or has only warnings with `warn_fails` off; 1
/// for an offense that fails the run; 2 when no rule is on, for a rule or
/// path problem, and for a file that cannot be read or parsed. The tests
/// compile the example below, but they do not call it, because it halts.
///
/// ### Run the standards of your team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/team_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/command.{run_command}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
/// import dream_quality/severity.{Warn}
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude,
/// }
/// import snippets/no_float_total.{no_float_total}
///
/// /// The command of the package: `gleam run -m our_standards`. It runs the
/// /// standards of the team, prints the report, and exits with the code of
/// /// the run.
/// pub fn main() -> Nil {
///   run_command(get_team_standards())
/// }
///
/// /// Four optional rules, one of them as a warning, a rule of the team, and
/// /// the fixtures left out of the package.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
///   |> add_rule(no_module_prefix() |> set_severity(Warn))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> add_rule(no_float_total())
///   |> set_exclude(["test/fixtures/**"])
/// }
/// ```
@external(erlang, "dream_quality_main", "run_command")
pub fn run_command(standards: Standards) -> Nil
