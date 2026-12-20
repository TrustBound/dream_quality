import dream_quality/rules/code.{few_paths}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Functions.FewPaths`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(few_paths(max_paths: 3))
}
