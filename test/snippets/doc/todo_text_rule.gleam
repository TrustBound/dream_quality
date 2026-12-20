import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
  create_rule, create_text_span_finding, get_text, get_text_files,
}
import glance.{Span}
import gleam/bit_array.{byte_size, from_string}
import gleam/list.{flat_map, map}
import gleam/string.{split}

/// Reports each TODO of README.md at its line and column.
pub fn no_todo_in_readme() -> Rule {
  create_rule(
    name: "Docs.NoTodo",
    description: "README.md has no TODO.",
    check: OnTexts(paths: ["README.md"], find: find_todos),
  )
}

fn find_todos(texts: Texts, _settings: Settings) -> List(Finding) {
  flat_map(get_text_files(texts), find_file_todos)
}

fn find_file_todos(file: TextFile) -> List(Finding) {
  get_text(file)
  |> split("TODO")
  |> get_todo_starts(offset: 0)
  |> map(create_todo_finding(file, _))
}

/// The byte of each TODO: the end of each part of the text before it.
fn get_todo_starts(parts: List(String), offset offset: Int) -> List(Int) {
  case parts {
    [] | [_] -> []
    [part, ..rest] -> {
      let start = offset + byte_size(from_string(part))
      [start, ..get_todo_starts(rest, offset: start + 4)]
    }
  }
}

fn create_todo_finding(file: TextFile, start: Int) -> Finding {
  create_text_span_finding(
    file,
    at: Span(start:, end: start + 4),
    message: "this is a TODO: make it an issue, and remove it",
  )
}
