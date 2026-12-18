import dream_quality/rules/modules.{internal_folders}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Modules.InternalFolders`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(internal_folders())
}
