import dream_quality.{set_severity}
import dream_quality/command.{run_command}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/severity.{Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_exclude,
}
import snippets/no_float_total.{no_float_total}

/// The command of the package: `gleam run -m our_standards`. It runs the
/// standards of the team, prints the report, and exits with the code of
/// the run.
pub fn main() -> Nil {
  run_command(get_team_standards())
}

/// Four optional rules, one of them as a warning, a rule of the team, and
/// the fixtures left out of the package.
pub fn get_team_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(no_error_discard())
  |> add_rule(no_module_prefix() |> set_severity(Warn))
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> add_rule(no_float_total())
  |> set_exclude(["test/fixtures/**"])
}
