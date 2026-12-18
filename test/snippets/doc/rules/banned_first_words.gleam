import dream_quality/rules/names.{banned_first_words}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.BannedFirstWords`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(banned_first_words(words: ["handle", "process"]))
}
