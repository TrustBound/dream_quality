import dream_quality/rules/git.{
  LowerLetter, NeedsScope, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_sections, set_first_letter,
  set_free_types, set_scopes, text_before_sections, title_end, title_length,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Step 2 of the commit rules of a shop: the title, and a template of two
/// sections that a commit of docs does not need.
pub fn get_shop_template_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
    |> set_scopes(["cart", "pay", "stock"])
    |> set_first_letter(LowerLetter)
  let template =
    create_template(headings: ["## Why", "## What"])
    |> set_free_types(types: ["docs"], form: title)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(title_length(max: 72))
  |> add_rule(title_end(endings: ["."]))
  |> add_rule(commit_sections(template))
  |> add_rule(commit_section_order(template))
  |> add_rule(empty_commit_sections(template))
  |> add_rule(text_before_sections(template))
}
