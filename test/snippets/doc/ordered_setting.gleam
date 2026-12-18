import dream_quality.{
  type SettingValue, type TextsSetting, create_texts_setting, get_setting_name,
  is_ordered_setting, set_ordered,
}

/// The package names of each level, from the lowest. The order is the
/// meaning of the list, so the setting is ordered.
pub fn levels_setting() -> TextsSetting {
  create_texts_setting(
    name: "levels",
    description: "The package names of each level, from the lowest.",
    default: [],
  )
  |> set_ordered
}

/// The name of a setting, with "in order" when its order is its meaning.
pub fn describe_setting(value: SettingValue) -> String {
  case is_ordered_setting(value) {
    True -> get_setting_name(value) <> ", in order"
    False -> get_setting_name(value)
  }
}
