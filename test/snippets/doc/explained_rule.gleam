import dream_quality.{type Rule, set_link, set_why}
import dream_quality/rules/code.{no_nested_case}

/// An optional rule with the why and the link of a team.
pub fn no_nested_case_of_the_team() -> Rule {
  no_nested_case(max_depth: 1)
  |> set_why("A named function says what the inner choice is about.")
  |> set_link("https://example.com/standards#nested-case")
}
