import dream_quality.{
  type FileFinding, type Files, type Finding, type ModuleSnapshot, type Rule,
  type Settings, Finding, create_rule, get_file_findings,
}
import glance.{Span}
import gleam/string

/// A rule of your own: a module holds no `TODO`.
pub fn no_todo() -> Rule {
  create_rule(
    name: "Team.NoTodo",
    description: "A module holds no TODO.",
    standards_url: "https://example.com/standards#no-todo",
    check: get_todo_findings,
  )
}

fn get_todo_findings(files: Files, _settings: Settings) -> List(FileFinding) {
  get_file_findings(files, get_todo_findings_in_module)
}

fn get_todo_findings_in_module(snapshot: ModuleSnapshot) -> List(Finding) {
  case string.contains(snapshot.source, "TODO") {
    True -> [Finding(span: Span(start: 0, end: 0), message: "finish the TODO")]
    False -> []
  }
}
