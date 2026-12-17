import dream_quality.{
  type Rule, set_exclude, set_include, set_name, set_severity,
}
import dream_quality/rules/code.{few_parameters}
import dream_quality/severity.{Warn}

/// Two copies of one rule: at most 2 parameters without a label outside
/// the tests, and at most 4 in the tests, as a warning.
pub fn get_parameter_rules() -> List(Rule) {
  let tests = ["test/**"]
  [
    few_parameters(max_unlabelled: 2) |> set_exclude(tests),
    few_parameters(max_unlabelled: 4)
      |> set_name("Functions.FewParametersInTests")
      |> set_include(tests)
      |> set_severity(Warn),
  ]
}
