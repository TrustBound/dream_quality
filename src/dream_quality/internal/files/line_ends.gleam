//// Texts that differ only in their line ends. Git on Windows, with
//// `core.autocrlf`, writes each file of the standards with `\r\n`, and the
//// run writes `\n`. A file whose only difference is its line ends is up to
//// date: the run does not write it, and `check` does not fail for it.

import gleam/string.{replace}

/// Whether two texts are the same when each `\r\n` is `\n`.
pub fn is_same_text(a: String, b: String) -> Bool {
  get_unix_text(a) == get_unix_text(b)
}

fn get_unix_text(text: String) -> String {
  replace(text, each: "\r\n", with: "\n")
}
