//// A rule that fixes text files, for the tests of fixes outside the Gleam
//// modules.

import dream_quality.{
  type Finding, type Rule, type Safety, type TextFile, Edit, Fix, OnTexts,
  add_fix, create_rule, create_text_finding, get_text, get_text_files,
  get_text_path,
}
import glance.{Span}
import gleam/bit_array.{byte_size, from_string}
import gleam/list.{filter_map, length}
import gleam/string.{split, split_once}

/// `Fix.TextOneToTwo`: the first `1` of each text that `paths` names is a
/// problem, with a fix of this safety that puts a `2` there.
pub fn text_one_to_two(paths: List(String), safety: Safety) -> Rule {
  create_rule(
    name: "Fix.TextOneToTwo",
    description: "No 1 in the text.",
    check: OnTexts(paths:, find: fn(texts, _settings) {
      filter_map(get_text_files(texts), find_first_one(_, safety))
    }),
  )
}

fn find_first_one(file: TextFile, safety: Safety) -> Result(Finding, Nil) {
  case split_once(get_text(file), "1") {
    Ok(#(before, _)) -> Ok(create_one_finding(file, before:, safety:))
    Error(Nil) -> Error(Nil)
  }
}

fn create_one_finding(
  file: TextFile,
  before before: String,
  safety safety: Safety,
) -> Finding {
  let start = byte_size(from_string(before))
  create_text_finding(file, line: length(split(before, "\n")), message: "a 1")
  |> add_fix(
    Fix(title: "Put 2", safety:, edits: [
      Edit(path: get_text_path(file), span: Span(start, start + 1), text: "2"),
    ]),
  )
}
