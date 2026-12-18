import dream_quality.{
  type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
  Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
  get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
  set_texts,
}
import gleam/option.{type Option}

/// A rule whose parts are the first words that a title can have, with the
/// guidance of the team for the rule and for the part `Fix`.
pub fn create_first_word_rule() -> Rule {
  create_rule(
    name: "Team.FirstWord",
    description: "A title starts with a word of the list.",
    check: OnMessages([Commit], get_no_findings),
  )
  |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
  |> set_parts(setting: get_words_setting())
  |> set_guidance("Say what the commit does for the user.")
  |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
}

/// What the rule holds: its parts, its guidance, and the guidance of each
/// part.
pub fn get_first_word_guidance() -> #(
  List(String),
  Option(String),
  List(#(String, String)),
) {
  let rule = create_first_word_rule()
  #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
}

fn get_words_setting() -> TextsSetting {
  create_texts_setting(
    name: "words",
    description: "The words that a title can start with.",
    default: ["Add", "Fix"],
  )
}

fn get_no_findings(
  _message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  []
}
