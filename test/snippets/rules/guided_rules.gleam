import dream_quality.{set_guidance, set_part_guidance}
import dream_quality/rules/git.{
  NeedsScope, commit_sections, commit_title, create_template, create_title_form,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The commit rules of a shop, with the guidance of the team for the scope
/// and for each heading of the template.
pub fn get_guided_standards() -> Standards {
  let title = create_title_form(types: ["feat", "fix"], scope: NeedsScope)
  let template = create_template(headings: ["## Why", "## What"])
  create_standards()
  |> add_rule(
    commit_title(title)
    |> set_guidance("The scope is the part of the shop: cart, pay or stock."),
  )
  |> add_rule(
    commit_sections(template)
    |> set_part_guidance(
      part: "## Why",
      text: "The reason for the change, which the diff does not show.",
    )
    |> set_part_guidance(part: "## What", text: "Each change, one per line."),
  )
}
