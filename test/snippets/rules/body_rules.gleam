import dream_quality/rules/git.{
  FooterNeeded, blank_line_after_title, body_line_length, breaking_change_footer,
  required_footers,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// A body that starts after an empty line, with short lines, a footer
/// Refs, and the footer BREAKING CHANGE for each title with the mark !.
pub fn get_body_standards() -> Standards {
  create_standards()
  |> add_rule(blank_line_after_title())
  |> add_rule(body_line_length(max: 72))
  |> add_rule(required_footers(tokens: ["Refs"]))
  |> add_rule(breaking_change_footer(footer: FooterNeeded))
}
