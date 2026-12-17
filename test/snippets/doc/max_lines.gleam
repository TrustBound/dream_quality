import dream_quality.{
  type FileFinding, type Files, type Finding, type IntSetting,
  type ModuleSnapshot, type Rule, type Settings, Finding, create_int_setting,
  create_rule, get_file_findings, get_int, set_int,
}
import glance.{Span}
import gleam/list
import gleam/string

/// A rule with a setting: a module has at most `most` lines. The check
/// reads back the value that the rule set.
pub fn max_lines(most most: Int) -> Rule {
  create_rule(
    name: "Team.MaxLines",
    description: "A module is short enough to read.",
    standards_url: "https://example.com/standards#max-lines",
    check: get_long_module_findings,
  )
  |> set_int(most_setting(), most)
}

fn most_setting() -> IntSetting {
  create_int_setting(
    name: "most",
    description: "The most lines in one module.",
    default: 400,
    minimum: 1,
  )
}

fn get_long_module_findings(
  files: Files,
  settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_long_module_finding(
    _,
    get_int(settings, most_setting()),
  ))
}

fn get_long_module_finding(
  snapshot: ModuleSnapshot,
  most: Int,
) -> List(Finding) {
  case list.length(string.split(snapshot.source, "\n")) > most {
    True -> [Finding(span: Span(start: 0, end: 0), message: "split the module")]
    False -> []
  }
}
