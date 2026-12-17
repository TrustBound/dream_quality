import dream_errors.{message}
import dream_quality.{FileUnreadable, to_dream_error}
import simplifile.{Enoent}

/// Turns a missing file into a `dream_errors` error, and reads its message.
pub fn describe_missing_file() -> String {
  FileUnreadable(path: "src/app.gleam", cause: Enoent)
  |> to_dream_error
  |> message
}
