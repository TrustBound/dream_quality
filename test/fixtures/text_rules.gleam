//// Rules that read texts, for the tests of the check `OnTexts`.

import dream_quality.{
  type Finding, type Rule, type TextFile, OnTexts, create_rule,
  create_text_finding, get_text_path,
}
import gleam/list.{map}

/// A rule that reports line 1 of each text that it gets, with the path of
/// the text in the message.
pub fn line_one_text_rule(paths: List(String)) -> Rule {
  create_rule(
    name: "Test.LineOne",
    description: "Reports line 1 of each text.",
    check: OnTexts(paths:, find: fn(files, _settings) { find_line(files, 1) }),
  )
}

/// A rule that reports a line that the text does not have.
pub fn outside_text_rule() -> Rule {
  create_rule(
    name: "Test.Outside",
    description: "Reports line 99.",
    check: OnTexts(paths: ["gleam.toml"], find: fn(files, _settings) {
      find_line(files, 99)
    }),
  )
}

fn find_line(files: List(TextFile), line: Int) -> List(Finding) {
  map(files, create_line_finding(_, line))
}

fn create_line_finding(file: TextFile, line: Int) -> Finding {
  create_text_finding(file, line:, message: "line of " <> get_text_path(file))
}
