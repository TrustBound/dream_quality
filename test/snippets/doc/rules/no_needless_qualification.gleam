import dream_quality/rules/modules.{no_needless_qualification}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Imports.NoNeedlessQualification`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_needless_qualification())
}
