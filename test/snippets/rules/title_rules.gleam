import dream_quality/rules/git.{title_end, title_length, title_pattern}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The titles of a shop that writes `[cart] Fix the total`, short, with no
/// full stop at the end.
pub fn get_title_standards() -> Standards {
  create_standards()
  |> add_rule(title_pattern(patterns: ["[{word}] {Add,Fix,Remove} *"]))
  |> add_rule(title_length(max: 50))
  |> add_rule(title_end(endings: ["."]))
}
