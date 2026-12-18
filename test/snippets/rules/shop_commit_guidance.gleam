import dream_quality.{set_guidance, set_part_guidance}
import dream_quality/rules/git.{
  LowerLetter, NeedsScope, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_sections, set_first_letter,
  set_free_types, set_scopes, text_before_sections, title_end, title_length,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Step 3 of the commit rules of a shop: the title and the template, with
/// the words of the team on how to write each part.
pub fn get_shop_guidance_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
    |> set_scopes(["cart", "pay", "stock"])
    |> set_first_letter(LowerLetter)
  let template =
    create_template(headings: ["## Why", "## What"])
    |> set_free_types(types: ["docs"], form: title)
  create_standards()
  |> add_rule(
    commit_title(title)
    |> set_guidance("The scope is the part of the shop that the change is in."),
  )
  |> add_rule(title_length(max: 72))
  |> add_rule(title_end(endings: ["."]))
  |> add_rule(
    commit_sections(template)
    |> set_part_guidance(
      part: "## Why",
      text: "The reason for the change, which the diff does not show.",
    )
    |> set_part_guidance(part: "## What", text: "Each change, one per line."),
  )
  |> add_rule(commit_section_order(template))
  |> add_rule(
    empty_commit_sections(template)
    |> set_part_guidance(
      part: "## Why",
      text: "The reason for the change, which the diff does not show.",
    ),
  )
  |> add_rule(text_before_sections(template))
}
