import dream_quality/rules/names.{banned_words}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.BannedWords`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(banned_words(words: ["ctx", "req"]))
}
