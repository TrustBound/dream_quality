import dream_quality.{get_name, get_package_name, get_package_rules}
import gleam/list.{map}
import gleam/string.{join}
import shop_standards.{create_shop_standards}

/// The name of a rule package, and the names of its rules in their order:
/// "shop_standards: Lint.NoNestedCase, Lint.NoErrorDiscard, ...".
pub fn describe_package() -> String {
  let package = create_shop_standards()
  let names = map(get_package_rules(package), get_name)
  get_package_name(package) <> ": " <> join(names, ", ")
}
