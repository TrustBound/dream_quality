import dream_quality/rules/docs.{
  fence_language, guide_contents, guide_example, link_target, link_text,
  readme_extra_section, readme_missing_section, readme_section_order,
  release_note_missing_section,
}
import dream_quality/rules/modules.{necessary_files}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The sections of the README of each package of the shop, in order.
const readme = ["What is *?", "Features", "Installation", "License"]

/// The standards of the docs of a shop.
pub fn get_docs_standards() -> Standards {
  create_standards()
  |> add_rule(
    necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
  )
  |> add_rule(readme_missing_section(readme))
  |> add_rule(readme_extra_section(readme))
  |> add_rule(readme_section_order(readme))
  |> add_rule(
    release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
  )
  |> add_rule(fence_language())
  |> add_rule(link_text(["click here", "here", "read more"]))
  |> add_rule(link_target())
  |> add_rule(guide_example(["docs/guides/*.md"]))
  |> add_rule(guide_contents(["docs/guides/*.md"]))
}
