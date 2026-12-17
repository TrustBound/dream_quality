import dream_quality.{
  type FileFinding, type Files, type Rule, type Settings, AllFiles, FileFinding,
  Finding, create_rule, get_files, set_allowed_scopes, set_scope,
}
import glance.{Span}
import gleam/list

/// A rule that needs the whole package: it has at most 50 modules. One
/// file alone cannot answer that, so the rule allows only `AllFiles`.
pub fn few_modules() -> Rule {
  create_rule(
    name: "Team.FewModules",
    description: "The package has at most 50 modules.",
    standards_url: "https://example.com/standards#few-modules",
    check: get_module_count_findings,
  )
  |> set_scope(AllFiles)
  |> set_allowed_scopes([AllFiles])
}

fn get_module_count_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  let modules = get_files(files)
  case list.length(modules) > 50, modules {
    True, [first, ..] -> [
      FileFinding(
        file: first,
        finding: Finding(span: Span(start: 0, end: 0), message: "split it"),
      ),
    ]
    _, _ -> []
  }
}
