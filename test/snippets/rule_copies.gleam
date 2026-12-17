import dream_standards.{
  default_rules, few_parameters, set_exclude, set_include, set_name,
}
import dream_standards/standards.{type Standards, add_rule, create_standards}

/// The default rules with two copies of the parameter rule: at most 2
/// parameters without a label outside the tests, and at most 4 in them.
/// `add_rule` keeps every rule, so each copy needs a name of its own.
pub fn get_standards_with_copies() -> Standards {
  let tests = ["test/**"]
  create_standards(default_rules())
  |> add_rule(few_parameters(max_unlabelled: 2) |> set_exclude(tests))
  |> add_rule(
    few_parameters(max_unlabelled: 4)
    |> set_name("Functions.FewParametersInTests")
    |> set_include(tests),
  )
}
