import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
  set_warn_fails,
}

/// The standards that the team shares.
pub fn get_team_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(no_error_discard())
}

/// The standards of the team, with one `case` allowed inside another, the
/// parameter rule, only `src`, no fixtures, and a failure on a warning.
pub fn get_strict_standards() -> Standards {
  get_team_standards()
  |> set_rule(no_nested_case(max_depth: 2))
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> set_paths(["src"])
  |> set_exclude(["test/fixtures/**"])
  |> set_warn_fails(True)
}
