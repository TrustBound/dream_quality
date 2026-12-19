//// Reads the values of the settings of a rule.

import dream_quality.{
  type Rule, type SettingValue, IntValue, TextsValue, get_setting_name,
  get_setting_values,
}
import gleam/list.{find_map}

/// The texts that the rule holds for the setting of that name, as the
/// check of the rule reads them, or `Error(Nil)` when the rule does not
/// hold the setting.
pub fn find_rule_texts(rule: Rule, name: String) -> Result(List(String), Nil) {
  find_map(get_setting_values(rule), get_named_texts(_, name))
}

fn get_named_texts(
  value: SettingValue,
  name: String,
) -> Result(List(String), Nil) {
  case value, get_setting_name(value) == name {
    TextsValue(value: texts, ..), True -> Ok(texts)
    TextsValue(..), False | IntValue(..), _ -> Error(Nil)
  }
}
