//// Reads the values of the settings of a rule.

import dream_quality.{type SettingValue, type TextsSetting, TextsValue}

/// The texts of a value when it is the value of the setting, else
/// `Error(Nil)`.
pub fn get_setting_texts(
  value: SettingValue,
  setting: TextsSetting,
) -> Result(List(String), Nil) {
  case value {
    TextsValue(setting: found, value:) if found == setting -> Ok(value)
    _ -> Error(Nil)
  }
}
