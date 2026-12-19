//// The settings of choices of the rules. Each setting has one list of
//// pairs, a text and its meaning: the declaration of the setting, its
//// check and its getter read that list, so they cannot disagree about
//// what is allowed.

import dream_quality.{
  type Rule, type RuleProblem, type Settings, type TextsSetting,
  SettingValueUnknown, create_choice_setting, get_name, get_texts,
}
import dream_quality/internal/settings/setting_texts.{find_rule_texts}
import gleam/list.{key_find, map}
import gleam/pair.{first}
import gleam/result.{map_error, replace_error, try}
import gleam/string.{join}

/// The choices of a setting: its default and the other texts, each with
/// its meaning.
pub type Choices(meaning) {
  Choices(
    name: String,
    description: String,
    default: #(String, meaning),
    others: List(#(String, meaning)),
  )
}

/// A value of a setting of choices that is not one of its choices.
pub type UnknownChoice {
  UnknownChoice(setting: String, value: List(String), allowed: List(String))
}

/// The setting that holds one of the choices.
pub fn create_choices_setting(choices: Choices(meaning)) -> TextsSetting {
  create_choice_setting(
    name: choices.name,
    description: choices.description,
    default: first(choices.default),
    others: map(choices.others, first),
  )
}

/// The meaning of the value that the check of a rule gets, or the unknown
/// choice. `validate_rules` refuses a rule with an unknown choice, so a
/// run gets only known ones.
pub fn read_choice(
  settings: Settings,
  choices: Choices(meaning),
) -> Result(meaning, UnknownChoice) {
  find_choice(get_texts(settings, create_choices_setting(choices)), choices)
}

/// The meaning of the value that the rule holds, or the problem that
/// `validate_rules` gives for it, also for a rule without the setting.
pub fn find_rule_choice(
  rule: Rule,
  choices: Choices(meaning),
) -> Result(meaning, RuleProblem) {
  find_rule_texts(rule, choices.name)
  |> unwrap_or_none
  |> find_choice(choices)
  |> map_error(convert_unknown_choice(_, rule: get_name(rule)))
}

/// The words of an unknown choice, such as
/// `callers is ["Own"], it must be one of any, own`.
pub fn format_unknown_choice(unknown: UnknownChoice) -> String {
  unknown.setting
  <> " is ["
  <> join(map(unknown.value, format_quoted_text), ", ")
  <> "], it must be one of "
  <> join(unknown.allowed, ", ")
}

fn find_choice(
  texts: List(String),
  choices: Choices(meaning),
) -> Result(meaning, UnknownChoice) {
  let all = [choices.default, ..choices.others]
  get_one_text(texts)
  |> try(key_find(all, _))
  |> replace_error(UnknownChoice(
    setting: choices.name,
    value: texts,
    allowed: map(all, first),
  ))
}

fn convert_unknown_choice(
  unknown: UnknownChoice,
  rule rule: String,
) -> RuleProblem {
  SettingValueUnknown(
    rule:,
    setting: unknown.setting,
    value: unknown.value,
    allowed: unknown.allowed,
  )
}

fn get_one_text(texts: List(String)) -> Result(String, Nil) {
  case texts {
    [text] -> Ok(text)
    [] | [_, _, ..] -> Error(Nil)
  }
}

fn format_quoted_text(text: String) -> String {
  "\"" <> text <> "\""
}

/// The texts of the setting, or none for a rule without it: no text is
/// not a choice, so the rule gets `SettingValueUnknown` with `value: []`.
fn unwrap_or_none(found: Result(List(String), Nil)) -> List(String) {
  case found {
    Ok(texts) -> texts
    Error(Nil) -> []
  }
}
