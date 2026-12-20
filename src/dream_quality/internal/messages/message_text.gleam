//// The text of a commit message as Git keeps it. The `commit-msg` hook
//// gets the text before Git cleans it: it can have comment lines, and with
//// `git commit -v` the diff below a scissors line. So the tool cleans the
//// text as Git will, and a rule sees the message that the commit gets.

import gleam/list.{drop_while, filter, map, reverse, take_while}
import gleam/string.{join, split, starts_with, trim_end}

/// How Git cleans a message, from the setting `commit.cleanup`.
pub type Cleanup {
  /// `strip`: no comment lines, and the spaces of `whitespace`.
  Strip
  /// `whitespace`: no spaces at the end of a line, no empty line at the
  /// start or the end, and one empty line in place of more.
  Whitespace
  /// `verbatim`: the text as it is.
  Verbatim
  /// `scissors`: as `whitespace`, and the text from the scissors line on
  /// is cut when an editor opened.
  Scissors
  /// `default`, or no setting: `strip` when an editor opened, else
  /// `whitespace`.
  Default
}

/// What a cleanup does: cut at the scissors line, remove comment lines,
/// and clean the spaces.
type Steps {
  Steps(cut: Bool, strip: Bool, spaces: Bool)
}

/// The cleanup of a value of `commit.cleanup`. Git refuses another value,
/// so no commit gets made with it.
pub fn get_cleanup(setting: String) -> Cleanup {
  case setting {
    "strip" -> Strip
    "whitespace" -> Whitespace
    "verbatim" -> Verbatim
    "scissors" -> Scissors
    _ -> Default
  }
}

/// Cleans the text as Git does. `edited` is true when Git opened an
/// editor: Git then cuts the text at the scissors line. `comment` is the
/// sign of a comment line, `#` unless `core.commentChar` sets another.
pub fn apply_message_cleanup(
  text: String,
  cleanup cleanup: Cleanup,
  edited edited: Bool,
  comment comment: String,
) -> String {
  let steps = get_steps(cleanup, edited)
  split(text, "\n")
  |> trim_at_scissors(cut: steps.cut, comment:)
  |> omit_comments(strip: steps.strip, comment:)
  |> trim_spaces(spaces: steps.spaces)
  |> join("\n")
}

/// The lines that the cleanup removes as comments, as the person typed
/// them. The lines below the scissors line are not among them: Git cuts
/// them because of the scissors line, which says so.
pub fn get_comment_lines(
  text: String,
  cleanup cleanup: Cleanup,
  edited edited: Bool,
  comment comment: String,
) -> List(String) {
  let steps = get_steps(cleanup, edited)
  let lines =
    split(text, "\n")
    |> trim_at_scissors(cut: steps.cut, comment:)
  case steps.strip {
    True -> filter(lines, starts_with(_, comment))
    False -> []
  }
}

fn get_steps(cleanup: Cleanup, edited: Bool) -> Steps {
  case cleanup {
    Strip -> Steps(cut: edited, strip: True, spaces: True)
    Whitespace -> Steps(cut: False, strip: False, spaces: True)
    Verbatim -> Steps(cut: False, strip: False, spaces: False)
    Scissors -> Steps(cut: edited, strip: False, spaces: True)
    Default -> Steps(cut: edited, strip: edited, spaces: True)
  }
}

fn trim_at_scissors(
  lines: List(String),
  cut cut: Bool,
  comment comment: String,
) -> List(String) {
  let scissors =
    comment <> " ------------------------ >8 ------------------------"
  case cut {
    True -> take_while(lines, is_not(_, scissors))
    False -> lines
  }
}

fn is_not(line: String, text: String) -> Bool {
  line != text
}

fn omit_comments(
  lines: List(String),
  strip strip: Bool,
  comment comment: String,
) -> List(String) {
  case strip {
    True -> filter(lines, is_not_comment(_, comment))
    False -> lines
  }
}

fn is_not_comment(line: String, comment: String) -> Bool {
  !starts_with(line, comment)
}

/// No spaces at the end of a line, no empty line at the start or the end,
/// and one empty line in place of more, as `git stripspace` does.
fn trim_spaces(lines: List(String), spaces spaces: Bool) -> List(String) {
  case spaces {
    True ->
      lines
      |> map(trim_end)
      |> drop_while(is_empty)
      |> reverse
      |> drop_while(is_empty)
      |> join_empty_lines([])
    False -> lines
  }
}

fn is_empty(line: String) -> Bool {
  line == ""
}

/// Gets the reversed lines, and gives them in order with one empty line in
/// place of more.
fn join_empty_lines(
  reversed: List(String),
  lines: List(String),
) -> List(String) {
  case reversed, lines {
    [], _ -> lines
    ["", ..rest], ["", ..] -> join_empty_lines(rest, lines)
    [line, ..rest], _ -> join_empty_lines(rest, [line, ..lines])
  }
}
