import dream_quality.{set_include}
import dream_quality/rules/modules.{forbidden_imports}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Imports.ForbiddenImports`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    forbidden_imports(modules: ["*/internal/**"]) |> set_include(["test/**"]),
  )
}
