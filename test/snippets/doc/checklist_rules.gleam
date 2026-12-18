import dream_quality.{
  type Problem, EmptyLineBelowTitle, Message, PullRequest, SourceMessage,
  no_comments, run_rules_on_messages,
}
import dream_quality/rules/checklist.{missing_box, open_box}
import gleam/option.{None}

/// The problems of the boxes in the text of a pull request, for a
/// checklist with one item.
pub fn check_boxes(body: String) -> List(Problem) {
  let items = ["Comments say what the code does"]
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
    [missing_box(items:), open_box(items:)],
  )
}
