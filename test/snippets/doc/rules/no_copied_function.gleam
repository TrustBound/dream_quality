import dream_quality/rules/code.{no_copied_function}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.NoCopiedFunction`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_copied_function(min_body_nodes: 12))
}
