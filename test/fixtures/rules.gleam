//// The rule values the suites run: the inline rule the engine suite composes
//// with the defaults, the host rule the nolint suite runs alone, and the
//// rule that sees all files, which the scope suite runs, and the rule with
//// two settings, which the settings suite runs.

import dream_standards.{
  type File, type FileFinding, type Files, type Finding, type IntSetting,
  type ModuleSnapshot, type Rule, type Settings, AllFiles, Dev, FileFinding,
  Finding, Source, Test, create_int_setting, create_rule, get_file_findings,
  get_files, get_int, get_snapshot, set_scope,
}
import glance
import gleam/int
import gleam/list
import gleam/string

/// The trivial rule with one finding, whatever the snapshot: the engine
/// suite runs it beside NoNestedCase to prove several rules can run over one
/// snapshot.
pub fn always_offending_rule() -> Rule {
  create_rule(
    name: "Test.Always",
    description: "Always offends.",
    standards_url: "https://example.com/standards",
    check: get_always_file_findings,
  )
}

/// The host's own rule: nolint suppression works for rules the defaults do
/// not know, as long as the rule ran.
pub fn host_no_todo_rule() -> Rule {
  create_rule(
    name: "Host.NoTodo",
    description: "The host's own rule: flag every constant one.",
    standards_url: "https://example.com/standards.md",
    check: get_host_file_findings,
  )
}

/// A rule that sees all files together, with one finding in every file. The
/// message names every file of the call, in order, so a test can read what
/// the check saw from any one offense.
pub fn every_module_rule() -> Rule {
  create_rule(
    name: "Test.EveryModule",
    description: "Offends once in every module of the package.",
    standards_url: "https://example.com/standards",
    check: get_every_module_findings,
  )
  |> set_scope(AllFiles)
}

fn get_always_file_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_always_findings)
}

fn get_host_file_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_host_findings)
}

fn get_every_module_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  let modules = get_files(files)
  let message =
    "seen: " <> string.join(list.map(modules, get_module_path), ", ")
  list.map(modules, create_every_module_finding(_, message))
}

fn get_module_path(module: File) -> String {
  get_snapshot(module).path
}

fn create_every_module_finding(module: File, message: String) -> FileFinding {
  FileFinding(
    file: module,
    finding: Finding(span: glance.Span(start: 0, end: 1), message: message),
  )
}

fn get_always_findings(_snapshot: ModuleSnapshot) -> List(Finding) {
  [Finding(span: glance.Span(start: 0, end: 1), message: "always")]
}

fn get_host_findings(_snapshot: ModuleSnapshot) -> List(Finding) {
  [
    Finding(
      span: glance.Span(start: 20, end: 21),
      message: "the host found something",
    ),
  ]
}

/// The first setting of `limit_rule`. Its minimum is below 0, so a test can
/// prove that a negative value passes when the setting allows it.
pub fn limit_setting() -> IntSetting {
  create_int_setting(
    name: "limit",
    description: "The limit that the message names.",
    default: 7,
    minimum: -3,
  )
}

/// The second setting of `limit_rule`.
pub fn size_setting() -> IntSetting {
  create_int_setting(
    name: "size",
    description: "The size that the message names.",
    default: 1,
    minimum: 1,
  )
}

/// A rule with one finding in each file, whose message names the values
/// that the check reads, so a test sees what the check got. It sets no
/// setting itself: a test sets them with `set_int`.
pub fn limit_rule() -> Rule {
  create_rule(
    name: "Test.Limit",
    description: "Names the values of its settings.",
    standards_url: "https://example.com/standards#limit",
    check: get_limit_findings,
  )
}

fn get_limit_findings(files: Files, settings: Settings) -> List(FileFinding) {
  let message =
    "limit "
    <> int.to_string(get_int(settings, limit_setting()))
    <> ", size "
    <> int.to_string(get_int(settings, size_setting()))
  list.map(get_files(files), create_every_module_finding(_, message))
}

/// A rule that sees all files and reports each one with its module name and
/// kind, so a test reads what a rule author gets.
pub fn module_names_rule() -> Rule {
  create_rule(
    name: "Test.ModuleNames",
    description: "Names the module and the kind of each file.",
    standards_url: "https://example.com/standards#module-names",
    check: get_module_name_findings,
  )
  |> set_scope(AllFiles)
}

fn get_module_name_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  list.map(get_files(files), create_module_name_finding)
}

fn create_module_name_finding(module: File) -> FileFinding {
  let snapshot = get_snapshot(module)
  let kind = case snapshot.kind {
    Source -> "source"
    Test -> "test"
    Dev -> "dev"
  }
  create_every_module_finding(module, snapshot.name <> " " <> kind)
}

/// A rule that sees all files: a source module that no other module
/// imports. It matches the `import` lines against the module names.
pub fn unimported_module_rule() -> Rule {
  create_rule(
    name: "Test.UnimportedModule",
    description: "Every source module is imported somewhere.",
    standards_url: "https://example.com/standards#unimported-module",
    check: get_unimported_findings,
  )
  |> set_scope(AllFiles)
}

fn get_unimported_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  let modules = get_files(files)
  let imported = list.flat_map(modules, get_imported_names)
  modules
  |> list.filter(is_unimported_source(_, imported))
  |> list.map(create_every_module_finding(_, "nothing imports this module"))
}

fn get_imported_names(module: File) -> List(String) {
  list.map(get_snapshot(module).ast.imports, get_import_name)
}

fn get_import_name(definition: glance.Definition(glance.Import)) -> String {
  definition.definition.module
}

fn is_unimported_source(module: File, imported: List(String)) -> Bool {
  let snapshot = get_snapshot(module)
  snapshot.kind == Source && !list.contains(imported, snapshot.name)
}
