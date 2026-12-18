import dream_quality/rules/docs.{constructor_doc}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Docs.ConstructorDoc`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(constructor_doc())
}
