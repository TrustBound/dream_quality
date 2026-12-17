import dream_quality/rules/imports.{
  allowed_dependencies, no_git_dependencies, no_path_dependencies,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a package that a shop publishes on Hex, with the
/// packages that it can use.
pub fn get_hex_standards() -> Standards {
  create_standards()
  |> add_rule(no_path_dependencies())
  |> add_rule(no_git_dependencies())
  |> add_rule(
    allowed_dependencies(["gleam_stdlib", "shop_money", "dream_test"]),
  )
}
