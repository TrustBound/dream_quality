import dream_quality.{
  type Message, type MessageFinding, type MessageKind, type Problem, type Rule,
  type RuleProblem, type Settings, BranchName, Message, NothingBelowTitle,
  OnMessages, SourceMessage, create_message_finding, create_rule,
  get_message_kinds, no_comments, run_rules_on_messages, validate_rules,
}
import gleam/list.{any}
import gleam/option.{None}
import gleam/result.{map}
import gleam/string.{starts_with}

/// Reports a branch whose name does not start with `feature/` or `fix/`.
pub fn branch_name() -> Rule {
  create_rule(
    name: "Git.BranchPrefix",
    description: "A branch starts with feature/ or fix/.",
    check: OnMessages([BranchName], find_wrong_branch),
  )
}

/// The kinds of message that the rule reads: [BranchName].
pub fn get_branch_kinds() -> List(MessageKind) {
  get_message_kinds(branch_name())
}

/// The problems of the rule for the name of a branch.
pub fn check_branch(name: String) -> Result(List(Problem), List(RuleProblem)) {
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
  use rules <- map(validate_rules([branch_name()]))
  run_rules_on_messages(
    [SourceMessage(place: "branch " <> name, message:)],
    rules,
  )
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
