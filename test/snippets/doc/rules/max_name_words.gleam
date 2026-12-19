import dream_quality/rules/names.{max_name_words}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.MaxNameWords`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(max_name_words(max_words: 3))
}
