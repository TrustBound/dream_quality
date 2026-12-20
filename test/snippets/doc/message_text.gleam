import dream_quality.{type BodyLine, Commit, create_message, get_body_lines}

/// The lines of the body of a commit message, each with its line in the
/// message.
pub fn get_commit_body(text: String) -> List(BodyLine) {
  create_message(kind: Commit, text:)
  |> get_body_lines
}
