import dream_quality/rules/code.{no_echo}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.NoEcho`.
pub fn get_standards() -> Standards {
  create_standards()
  |> add_rule(no_echo())
}
