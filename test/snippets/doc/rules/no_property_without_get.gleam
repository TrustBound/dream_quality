import dream_quality/rules/names.{no_property_without_get}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.NoPropertyWithoutGet`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_property_without_get())
}
