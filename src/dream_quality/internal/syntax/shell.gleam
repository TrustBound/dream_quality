//// Text for a shell to read.
////
//// The hooks and the guidance of the agent document write commands that a
//// shell runs, so a name in them must reach the shell as one word.

import gleam/string.{replace}

/// The text in single quotes, with each single quote of it closed, escaped
/// and opened again, so that a POSIX shell reads it as one word.
pub fn serialize_shell_text(text: String) -> String {
  "'" <> replace(text, "'", "'\\''") <> "'"
}
