//// Rules that read texts, for the tests of the check `OnTexts`.

import dream_quality.{
  type Finding, type Rule, type TextFile, type Texts, OnTexts,
  create_file_finding, create_rule, create_text_finding, get_paths,
  get_text_files, get_text_path,
}
import gleam/list.{contains, filter, map}
import gleam/string.{join}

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

/// A rule with no path that reports each file of `wanted` that the package
/// does not have, as a whole file.
pub fn missing_file_rule(wanted: List(String)) -> Rule {
  create_rule(
    name: "Test.Missing",
    description: "Reports the files that are not there.",
    check: OnTexts(paths: [], find: fn(texts, _settings) {
      let there = get_paths(texts)
      wanted
      |> filter(fn(path) { !contains(there, path) })
      |> map(fn(path) { create_file_finding(path, message: "no " <> path) })
    }),
  )
}

/// A rule that reads the Markdown files of `docs/`, and reports each file
/// of `wanted` that is not there, as a whole file.
pub fn missing_doc_rule(wanted: List(String)) -> Rule {
  create_rule(
    name: "Test.MissingDoc",
    description: "Reports the documents that are not there.",
    check: OnTexts(paths: ["docs/*.md"], find: fn(texts, _settings) {
      let there = map(get_text_files(texts), get_text_path)
      wanted
      |> filter(fn(path) { !contains(there, path) })
      |> map(fn(path) { create_file_finding(path, message: "no " <> path) })
    }),
  )
}

/// A rule with no path that reports the paths that it gets, all in one
/// message, on the whole file `gleam.toml`.
pub fn listed_paths_rule() -> Rule {
  create_rule(
    name: "Test.Paths",
    description: "Reports the paths of the package.",
    check: OnTexts(paths: [], find: fn(texts, _settings) {
      [create_file_finding("gleam.toml", message: join(get_paths(texts), " "))]
    }),
  )
}

/// A rule that reports each text that its paths name, as a whole file.
pub fn whole_text_rule(paths: List(String)) -> Rule {
  create_rule(
    name: "Test.Whole",
    description: "Reports each text as a whole.",
    check: OnTexts(paths:, find: fn(texts, _settings) {
      map(get_text_files(texts), fn(file) {
        create_file_finding(get_text_path(file), message: "whole")
      })
    }),
  )
}

fn find_line(texts: Texts, line: Int) -> List(Finding) {
  map(get_text_files(texts), create_line_finding(_, line))
}

fn create_line_finding(file: TextFile, line: Int) -> Finding {
  create_text_finding(file, line:, message: "line of " <> get_text_path(file))
}
