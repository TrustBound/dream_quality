import dream_errors.{get_message}
import dream_quality.{FileUnreadable, quality_error_to_dream_error}
import simplifile.{Enoent}

/// Turns a missing file into a `dream_errors` error, and reads its message.
pub fn describe_missing_file() -> String {
  FileUnreadable(path: "src/app.gleam", cause: Enoent)
  |> quality_error_to_dream_error
  |> get_message
}
