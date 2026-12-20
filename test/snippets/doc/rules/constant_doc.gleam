import dream_quality/rules/docs.{constant_doc}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Docs.ConstantDoc`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(constant_doc())
}
