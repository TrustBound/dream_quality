import dream_quality.{
  type Message, type MessageFinding, type MessageKind, type Problem, type Rule,
  type Settings, BranchName, Message, NothingBelowTitle, OnMessages,
  SourceMessage, create_message_finding, create_rule, get_message_kinds,
  no_comments, run_rules_on_messages,
}
import gleam/list.{any}
import gleam/option.{None}
import gleam/string.{starts_with}

/// Reports a branch whose name does not start with `feature/` or `fix/`.
pub fn branch_name() -> Rule {
  create_rule(
    name: "Git.BranchName",
    description: "A branch starts with feature/ or fix/.",
    check: OnMessages([BranchName], find_wrong_branch),
  )
}

/// The kinds of message that the rule reads: [BranchName].
pub fn get_branch_kinds() -> List(MessageKind) {
  get_message_kinds(branch_name())
}

/// The problems of the rule for the name of a branch.
pub fn check_branch(name: String) -> List(Problem) {
  let message =
    Message(
      kind: BranchName,
      title: name,
      body: "",
      author: "",
      labels: None,
      comments: no_comments,
      below_title: NothingBelowTitle,
    )
  run_rules_on_messages([SourceMessage(place: "branch " <> name, message:)], [
    branch_name(),
  ])
}

fn find_wrong_branch(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  case any(["feature/", "fix/"], starts_with(message.title, _)) {
    True -> []
    False -> [
      create_message_finding(
        line: 1,
        message: "the name does not start with feature/ or fix/",
      ),
    ]
  }
}
