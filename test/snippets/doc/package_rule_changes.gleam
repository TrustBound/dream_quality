import dream_quality.{type SettingChange, get_setting_changes, set_severity}
import dream_quality/severity.{Warn}
import shop_standards.{no_nested_case}

/// What a team changed in a rule of a package. The rule is a warning now,
/// so the list holds ValueChange(part: "severity", before: "error",
/// after: "warn").
pub fn get_changes_of_the_team() -> List(SettingChange) {
  no_nested_case()
  |> set_severity(Warn)
  |> get_setting_changes(from: no_nested_case())
}
