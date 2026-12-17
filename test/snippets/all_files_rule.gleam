import dream_standards.{
  type File, type FileFinding, type Files, type Rule, type Settings, AllFiles,
  FileFinding, Finding, Source, Test, create_rule, get_files, get_snapshot,
  set_allowed_scopes, set_scope, set_severity,
}
import dream_standards/severity.{Warn}
import glance
import gleam/list

/// A rule of your own that sees all files together: every module under
/// `src` has a test module under `test`, so `src/app/user.gleam` needs
/// `test/app/user_test.gleam`. One file alone cannot answer that, so the
/// rule allows only the scope `AllFiles`.
pub fn tested_module() -> Rule {
  create_rule(
    name: "Team.TestedModule",
    description: "Every module under src has a test module under test.",
    standards_url: "https://example.com/standards#tested-module",
    check: get_untested_findings,
  )
  |> set_scope(AllFiles)
  |> set_allowed_scopes([AllFiles])
  |> set_severity(Warn)
}

fn get_untested_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  let modules = get_files(files)
  let test_names =
    modules
    |> list.filter(is_test_module)
    |> list.map(get_module_name)
  modules
  |> list.filter(is_untested(_, test_names))
  |> list.map(create_untested_finding)
}

fn is_test_module(module: File) -> Bool {
  get_snapshot(module).kind == Test
}

fn get_module_name(module: File) -> String {
  get_snapshot(module).name
}

fn is_untested(module: File, test_names: List(String)) -> Bool {
  let snapshot = get_snapshot(module)
  case snapshot.kind, snapshot.name {
    Source, name -> !list.contains(test_names, name <> "_test")
    _, _ -> False
  }
}

fn create_untested_finding(module: File) -> FileFinding {
  FileFinding(
    file: module,
    finding: Finding(
      span: glance.Span(start: 0, end: 0),
      message: "no test module for this module",
    ),
  )
}
