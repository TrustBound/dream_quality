import dream_quality/rules/git.{
  NeedsScope, branch_prefixes, commit_sections, commit_title, create_template,
  create_title_form, pull_request_labels,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of the messages of a shop.
pub fn get_message_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
  |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
  |> add_rule(pull_request_labels())
}
