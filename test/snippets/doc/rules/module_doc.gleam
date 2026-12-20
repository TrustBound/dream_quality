import dream_quality/rules/docs.{module_doc}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Docs.ModuleDoc`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(module_doc())
}
