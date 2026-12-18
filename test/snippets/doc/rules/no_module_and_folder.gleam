import dream_quality/rules/modules.{no_module_and_folder}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Modules.NoModuleAndFolder`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_module_and_folder())
}
