import dream_quality.{
  type SettingChange, AllFiles, EachFile, ValueChange, format_input,
}
import gleam/list.{contains}

/// Whether a team made a rule read all files where its package read each
/// file.
pub fn is_input_widened(changes: List(SettingChange)) -> Bool {
  contains(
    changes,
    ValueChange(
      part: "input",
      before: format_input(EachFile),
      after: format_input(AllFiles),
    ),
  )
}
