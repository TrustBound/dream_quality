import dream_quality.{set_exclude, set_include, set_name}
import dream_quality/rules/code.{few_parameters}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Two copies of the parameter rule: at most 2 parameters without a label
/// outside the tests, and at most 4 in them. Each copy needs a name of its
/// own.
pub fn get_standards_with_copies() -> Standards {
  let tests = ["test/**"]
  create_standards()
  |> add_rule(few_parameters(max_unlabelled: 2) |> set_exclude(tests))
  |> add_rule(
    few_parameters(max_unlabelled: 4)
    |> set_name("Functions.FewParametersInTests")
    |> set_include(tests),
  )
}
