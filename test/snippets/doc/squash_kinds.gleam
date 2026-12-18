import dream_quality.{
  type MessageKind, type Rule, Commit, PullRequest, get_message_kinds,
  set_message_kinds,
}
import dream_quality/rules/git.{NeedsScope, commit_title, create_title_form}

/// The title rule of a team that squashes: it reads the title of each
/// commit, and the title of the pull request, which becomes the commit on
/// the main branch.
pub fn squashed_title() -> Rule {
  commit_title(create_title_form(types: ["feat", "fix"], scope: NeedsScope))
  |> set_message_kinds([Commit, PullRequest])
}

/// The kinds of message that the rule reads: [Commit, PullRequest].
pub fn get_squashed_kinds() -> List(MessageKind) {
  get_message_kinds(squashed_title())
}
