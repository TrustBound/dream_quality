//// Where the checklist goes for the standards of a run: the template of a
//// pull request, or each commit.

import dream_quality/internal/checklist/checklist_text.{get_items}
import dream_quality/standards.{
  type Standards, AtEachCommit, InPullRequest, get_checklist_moment,
  get_checklist_template, get_rules,
}
import gleam/option.{type Option, None, Some}

/// The template that a full run writes: the template of the standards when
/// the checklist is in the pull request and has an item, and else `None`.
pub fn get_template_path(standards: Standards) -> Option(String) {
  case get_checklist_moment(standards), get_items(get_rules(standards)) {
    InPullRequest, [_, ..] -> Some(get_checklist_template(standards))
    InPullRequest, [] | AtEachCommit, _ -> None
  }
}

/// True when the checklist is at each commit and has an item.
pub fn is_asked_at_each_commit(standards: Standards) -> Bool {
  get_checklist_moment(standards) == AtEachCommit
  && get_items(get_rules(standards)) != []
}
