import dream_quality/rules/names.{name_words}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.MaxWords`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(name_words(max_words: 3))
}
