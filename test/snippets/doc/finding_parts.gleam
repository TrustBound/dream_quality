import dream_quality.{
  type Message, type MessageFinding, type Problem, type Rule, type Settings,
  type TextsSetting, Commit, OnMessages, SourceMessage, create_message,
  create_message_finding, create_pattern_setting, create_rule, get_part,
  get_suggestion, get_texts, run_rules_on_messages, set_part, set_parts,
  set_suggestion,
}
import gleam/list.{filter, map}
import gleam/option.{type Option}
import gleam/string.{drop_end, ends_with, length}

/// A rule that reports a title that ends with one of its endings. Each
/// problem names the ending as its part, and gives the title without it.
pub fn create_ending_rule() -> Rule {
  create_rule(
    name: "Team.TitleEnding",
    description: "A title does not end with a full stop.",
    check: OnMessages([Commit], get_ending_findings),
  )
  |> set_parts(setting: get_endings_setting())
}

/// The part of each problem of the title.
pub fn get_ending_parts(title: String) -> List(Option(String)) {
  run_ending_rule(title)
  |> map(get_part)
}

/// The better title of each problem of the title.
pub fn get_ending_suggestions(title: String) -> List(Option(String)) {
  run_ending_rule(title)
  |> map(get_suggestion)
}

fn run_ending_rule(title: String) -> List(Problem) {
  let message = create_message(kind: Commit, text: title)
  run_rules_on_messages([SourceMessage(place: "commit", message:)], [
    create_ending_rule(),
  ])
}

fn get_endings_setting() -> TextsSetting {
  create_pattern_setting(
    name: "endings",
    description: "The texts that a title does not end with.",
    default: ["."],
  )
}

fn get_ending_findings(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  get_texts(settings, get_endings_setting())
  |> filter(ends_with(message.title, _))
  |> map(create_ending_finding(_, message.title))
}

fn create_ending_finding(ending: String, title: String) -> MessageFinding {
  create_message_finding(line: 1, message: "the title ends with " <> ending)
  |> set_part(ending)
  |> set_suggestion(drop_end(title, length(ending)))
}
