import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, AllFiles,
  OnModules, Source, Test, create_line_finding, create_rule, get_files, get_kind,
  get_module_name, set_allowed_scopes, set_scope, set_severity,
}
import dream_quality/severity.{Warn}
import gleam/list

/// A rule that sees all files together: every module under `src` has a
/// test module under `test`, so `src/app/user.gleam` needs
/// `test/app/user_test.gleam`. One file alone cannot answer that, so the
/// rule allows only the scope `AllFiles`. It is a warning.
pub fn tested_module() -> Rule {
  create_rule(
    name: "Team.TestedModule",
    description: "Every module under src has a test module under test.",
    check: OnModules(find_untested_modules),
  )
  |> set_scope(AllFiles)
  |> set_allowed_scopes([AllFiles])
  |> set_severity(Warn)
}

fn find_untested_modules(files: Files, _settings: Settings) -> List(Finding) {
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
  get_kind(module) == Test
}

fn is_untested(module: File, test_names: List(String)) -> Bool {
  case get_kind(module) {
    Source -> !list.contains(test_names, get_module_name(module) <> "_test")
    _ -> False
  }
}

fn create_untested_finding(module: File) -> Finding {
  create_line_finding(
    module,
    line: 1,
    message: "no test module for this module",
  )
}
