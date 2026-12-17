import dream_quality.{default_rules, few_parameters, no_nested_case}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
  set_warn_fails,
}

/// Standards that allow one `case` inside another, add the parameter rule,
/// lint only `src`, leave out the fixtures, and fail on a warning.
pub fn get_strict_standards() -> Standards {
  create_standards(default_rules())
  |> set_rule(no_nested_case(max_depth: 2))
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> set_paths(["src"])
  |> set_exclude(["test/fixtures/**"])
  |> set_warn_fails(True)
}
