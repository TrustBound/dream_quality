import dream_quality/rules/git.{
  OptionalScope, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_sections, set_free_types,
  text_before_sections,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The commit template of a shop: one list of headings that each rule of
/// the template takes, so the four rules can never disagree.
pub fn get_template_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
  let template =
    create_template(headings: ["## Why", "## What"])
    |> set_free_types(types: ["docs"], form: title)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(commit_sections(template))
  |> add_rule(commit_section_order(template))
  |> add_rule(empty_commit_sections(template))
  |> add_rule(text_before_sections(template))
}
