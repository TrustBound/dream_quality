import dream_quality.{type Rule}
import dream_quality/rules/git.{AnyCase, required_footer, set_token_case}

/// The footer `Refs`, which the team may write in any case, as `refs: 12`.
pub fn create_references_rule() -> Rule {
  required_footer(tokens: ["Refs"])
  |> set_token_case(AnyCase)
}
