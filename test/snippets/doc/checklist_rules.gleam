import dream_quality.{
  type Problem, type RuleProblem, EmptyLineBelowTitle, Message, PullRequest,
  SourceMessage, no_comments, run_rules_on_messages, validate_rules,
}
import dream_quality/rules/checklist.{missing_box, open_box}
import gleam/option.{None}
import gleam/result.{map}

/// The problems of the boxes in the text of a pull request, for a
/// checklist with one item.
pub fn check_boxes(body: String) -> Result(List(Problem), List(RuleProblem)) {
  let items = ["Comments say what the code does"]
  use rules <- map(validate_rules([missing_box(items:), open_box(items:)]))
  run_rules_on_messages(
    [
      SourceMessage(
        place: "pull request",
        message: Message(
          kind: PullRequest,
          title: "fix: the price",
          body:,
          author: "",
          labels: None,
          comments: no_comments,
          below_title: EmptyLineBelowTitle,
        ),
      ),
    ],
    rules,
  )
}
