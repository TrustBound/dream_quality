import dream_quality/rules/names.{no_get_from_storage}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.NoGetFromStorage`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_get_from_storage(storage: ["simplifile"]))
}
