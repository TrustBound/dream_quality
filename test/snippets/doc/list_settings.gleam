import dream_quality.{
  type Rule, type SettingValue, format_setting_value, get_setting_description,
  get_setting_name, get_setting_values,
}
import gleam/list.{map}

/// Lists the settings of a rule, one line each, as `explain` shows them.
pub fn list_settings(rule: Rule) -> List(String) {
  map(get_setting_values(rule), format_setting)
}

fn format_setting(value: SettingValue) -> String {
  get_setting_name(value)
  <> " = "
  <> format_setting_value(value)
  <> ": "
  <> get_setting_description(value)
}
