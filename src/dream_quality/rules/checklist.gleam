//// The two rules of the checklist in a pull request. The standards add
//// them when a rule is checked by a reader and the checklist is in the
//// pull request, the default of `standards.set_checklist_moment`. They
//// read the text of the pull request that `--pull-request=<file>` gives,
//// and fail a box that is missing or open. The tick is the promise of the
//// author: the rules do not check the work.

import dream_quality.{
  type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
  OnMessages, PullRequest, create_message_finding, create_rule,
  create_texts_setting, get_texts, set_texts, set_why,
}
import dream_quality/internal/checklist/boxes.{type Box, get_boxes}
import gleam/list.{any, filter, filter_map, map}

/// Makes the rule `Checklist.MissingBox`: the text of the pull request has
/// a box for each item of the checklist.
///
/// Returns the rule, for the titles of the items in `items`. A pull request
/// whose text has no box for an item gets a problem at its first line.
///
/// ### The rules of the boxes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/checklist_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Problem, type RuleProblem, EmptyLineBelowTitle, Message, PullRequest,
///   SourceMessage, no_comments, run_rules_on_messages, validate_rules,
/// }
/// import dream_quality/rules/checklist.{missing_box, open_box}
/// import gleam/option.{None}
/// import gleam/result.{map}
///
/// /// The problems of the boxes in the text of a pull request, for a
/// /// checklist with one item.
/// pub fn check_boxes(body: String) -> Result(List(Problem), List(RuleProblem)) {
///   let items = ["Comments say what the code does"]
///   use rules <- map(validate_rules([missing_box(items:), open_box(items:)]))
///   run_rules_on_messages(
///     [
///       SourceMessage(
///         place: "pull request",
///         message: Message(
///           kind: PullRequest,
///           title: "fix: the price",
///           body:,
///           author: "",
///           labels: None,
///           comments: no_comments,
///           below_title: EmptyLineBelowTitle,
///         ),
///       ),
///     ],
///     rules,
///   )
/// }
/// ```
pub fn missing_box(items items: List(String)) -> Rule {
  create_rule(
    name: "Checklist.MissingBox",
    description: "The pull request has a box for each item of the checklist.",
    check: OnMessages([PullRequest], find_missing_boxes),
  )
  |> set_texts(setting: get_items_setting(), value: items)
  |> set_why(
    "The steps of the checklist reach the author only in the text of the pull request.",
  )
}

/// Makes the rule `Checklist.OpenBox`: each box of the checklist in the
/// text of the pull request has a tick.
///
/// Returns the rule, for the titles of the items in `items`. An open box
/// gets a problem at its line.
///
/// ### The rules of the boxes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/checklist_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Problem, type RuleProblem, EmptyLineBelowTitle, Message, PullRequest,
///   SourceMessage, no_comments, run_rules_on_messages, validate_rules,
/// }
/// import dream_quality/rules/checklist.{missing_box, open_box}
/// import gleam/option.{None}
/// import gleam/result.{map}
///
/// /// The problems of the boxes in the text of a pull request, for a
/// /// checklist with one item.
/// pub fn check_boxes(body: String) -> Result(List(Problem), List(RuleProblem)) {
///   let items = ["Comments say what the code does"]
///   use rules <- map(validate_rules([missing_box(items:), open_box(items:)]))
///   run_rules_on_messages(
///     [
///       SourceMessage(
///         place: "pull request",
///         message: Message(
///           kind: PullRequest,
///           title: "fix: the price",
///           body:,
///           author: "",
///           labels: None,
///           comments: no_comments,
///           below_title: EmptyLineBelowTitle,
///         ),
///       ),
///     ],
///     rules,
///   )
/// }
/// ```
pub fn open_box(items items: List(String)) -> Rule {
  create_rule(
    name: "Checklist.OpenBox",
    description: "Each box of the checklist in the pull request has a tick.",
    check: OnMessages([PullRequest], find_open_boxes),
  )
  |> set_texts(setting: get_items_setting(), value: items)
  |> set_why(
    "A tick says that the author did the check. An open box is a check that nobody did.",
  )
}

fn get_items_setting() -> TextsSetting {
  create_texts_setting(
    name: "items",
    description: "The title of each item of the checklist.",
    default: [],
  )
}

fn find_missing_boxes(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let titles = map(get_boxes(message), get_title)
  get_texts(settings, get_items_setting())
  |> filter(is_missing(_, titles))
  |> map(create_missing_finding)
}

fn find_open_boxes(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let items = get_texts(settings, get_items_setting())
  get_boxes(message)
  |> filter_map(get_open_box(_, items))
  |> map(create_open_finding)
}

fn get_title(box: Box) -> String {
  box.title
}

fn is_missing(item: String, titles: List(String)) -> Bool {
  !any(titles, is_same(_, item))
}

fn is_same(title: String, item: String) -> Bool {
  title == item
}

fn get_open_box(box: Box, items: List(String)) -> Result(Box, Nil) {
  case box.ticked, any(items, is_same(_, box.title)) {
    False, True -> Ok(box)
    True, _ | False, False -> Error(Nil)
  }
}

fn create_missing_finding(item: String) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the text has no box for \""
      <> item
      <> "\": copy the checklist of the pull request template into it",
  )
}

fn create_open_finding(box: Box) -> MessageFinding {
  create_message_finding(
    line: box.line,
    message: "the box of \""
      <> box.title
      <> "\" has no tick: do its check, then tick it",
  )
}
