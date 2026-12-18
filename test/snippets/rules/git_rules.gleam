import dream_quality/rules/git.{
  NeedsScope, branch_prefixes, commit_sections, commit_title,
  pull_request_labels,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of the messages of a shop.
pub fn get_message_standards() -> Standards {
  create_standards()
  |> add_rule(commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope))
  |> add_rule(commit_sections(["## Why", "## What"]))
  |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
  |> add_rule(pull_request_labels())
}
