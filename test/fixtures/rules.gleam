//// The rule values the suites run: the inline rule the engine suite runs
//// beside the core rules, the host rule the nolint suite runs alone, and the
//// rule that sees all files, which the input suite runs, and the rule with
//// two settings, which the settings suite runs.

import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type ModuleKind,
  type Rule, type Settings, AllFiles, Dev, OnModules, Source, Test,
  create_finding, create_int_setting, create_line_finding, create_rule,
  get_files, get_int, get_kind, get_module_name, get_path, get_source,
  get_syntax, set_input,
}
import glance.{type Definition, type Import, type Span, Span}
import gleam/int.{to_string}
import gleam/list.{filter, flat_map, length, map}
import gleam/string.{join, split, trim_end}

/// The trivial rule with one finding, whatever the snapshot: the engine
/// suite runs it beside NoNestedCase to prove several rules can run over one
/// snapshot.
pub fn always_offending_rule() -> Rule {
  create_rule(
    name: "Test.Always",
    description: "Always offends.",
    check: OnModules(get_always_file_findings),
  )
}

/// The host's own rule: nolint exception works for rules the defaults do
/// not know, as long as the rule ran.
pub fn host_no_todo_rule() -> Rule {
  create_rule(
    name: "Host.NoTodo",
    description: "The host's own rule: flag every constant one.",
    check: OnModules(get_host_file_findings),
  )
}

/// A rule that sees all files together, with one finding in every file. The
/// message names every file of the call, in order, so a test can read what
/// the check saw from any one problem.
pub fn every_module_rule() -> Rule {
  create_rule(
    name: "Test.EveryModule",
    description: "Offends once in every module of the package.",
    check: OnModules(get_every_module_findings),
  )
  |> set_input(AllFiles)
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

/// A setting of `limit_rule` whose default, 0, is below its minimum, 1:
/// the run would read 0 for a rule that does not set it.
pub fn low_default_setting() -> IntSetting {
  create_int_setting(
    name: "floor",
    description: "A floor whose default is below its minimum.",
    default: 0,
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
    check: OnModules(get_limit_findings),
  )
}

/// A rule that sees all files and reports each one with its module name and
/// kind, so a test reads what a rule author gets.
pub fn module_names_rule() -> Rule {
  create_rule(
    name: "Test.ModuleNames",
    description: "Names the module and the kind of each file.",
    check: OnModules(get_module_name_findings),
  )
  |> set_input(AllFiles)
}

/// A rule that sees all files: a source module that no other module
/// imports. It matches the `import` lines against the module names.
pub fn unimported_module_rule() -> Rule {
  create_rule(
    name: "Test.UnimportedModule",
    description: "Every source module is imported somewhere.",
    check: OnModules(get_unimported_findings),
  )
  |> set_input(AllFiles)
}

/// A rule that reports the given bytes in each file, so a test can name a
/// place that is in the file or outside it.
pub fn span_rule(start start: Int, end end: Int) -> Rule {
  create_rule(
    name: "Test.Span",
    description: "Reports the given bytes.",
    check: OnModules(fn(files, _settings) {
      find_span(files, Span(start: start, end: end))
    }),
  )
}

/// A rule that reports the given line in each file.
pub fn line_rule(line: Int) -> Rule {
  create_rule(
    name: "Test.Line",
    description: "Reports the given line.",
    check: OnModules(fn(files, _settings) { find_line(files, line) }),
  )
}

/// A rule that reports each file whose source holds the word `bad`, so the
/// examples of a test choose what the rule reports.
pub fn bad_word_rule() -> Rule {
  create_rule(
    name: "Test.BadWord",
    description: "A module does not hold the word bad.",
    check: OnModules(find_bad_word),
  )
}

/// A rule that reports line 1 of each file with the given message, so a
/// test chooses the text of the problem.
pub fn message_rule(message: String) -> Rule {
  create_rule(
    name: "Test.Message",
    description: "Reports line 1 with the given message.",
    check: OnModules(fn(files, _settings) { find_message(files, message) }),
  )
}

/// A rule that reports every line of each file, so a test chooses how many
/// problems one rule has by the length of its file.
pub fn every_line_rule() -> Rule {
  create_rule(
    name: "Test.EveryLine",
    description: "Reports every line.",
    check: OnModules(find_every_line),
  )
}

fn get_always_file_findings(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  map(get_files(files), create_finding(
    _,
    at: Span(start: 0, end: 1),
    message: "always",
  ))
}

fn get_host_file_findings(files: Files, _settings: Settings) -> List(Finding) {
  map(get_files(files), create_finding(
    _,
    at: Span(start: 20, end: 21),
    message: "the host found something",
  ))
}

fn get_every_module_findings(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  let modules = get_files(files)
  let message = "seen: " <> join(map(modules, get_module_path), ", ")
  map(modules, create_every_module_finding(_, message))
}

fn get_module_path(module: File) -> String {
  get_path(module)
}

fn create_every_module_finding(module: File, message: String) -> Finding {
  create_finding(module, at: Span(start: 0, end: 1), message: message)
}

fn get_limit_findings(files: Files, settings: Settings) -> List(Finding) {
  let message =
    "limit "
    <> to_string(get_int(settings, limit_setting()))
    <> ", size "
    <> to_string(get_int(settings, size_setting()))
  map(get_files(files), create_every_module_finding(_, message))
}

fn get_module_name_findings(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  map(get_files(files), create_module_name_finding)
}

fn create_module_name_finding(module: File) -> Finding {
  let kind = get_kind_word(get_kind(module))
  create_every_module_finding(module, get_module_name(module) <> " " <> kind)
}

fn get_kind_word(kind: ModuleKind) -> String {
  case kind {
    Source -> "source"
    Test -> "test"
    Dev -> "dev"
  }
}

fn get_unimported_findings(files: Files, _settings: Settings) -> List(Finding) {
  let modules = get_files(files)
  let imported = flat_map(modules, get_imported_names)
  modules
  |> filter(is_unimported_source(_, imported))
  |> map(create_every_module_finding(_, "nothing imports this module"))
}

fn get_imported_names(module: File) -> List(String) {
  map(get_syntax(module).imports, get_import_name)
}

fn get_import_name(definition: Definition(Import)) -> String {
  definition.definition.module
}

fn is_unimported_source(module: File, imported: List(String)) -> Bool {
  get_kind(module) == Source
  && !list.contains(imported, get_module_name(module))
}

fn find_span(files: Files, span: Span) -> List(Finding) {
  map(get_files(files), create_finding(_, at: span, message: "span"))
}

fn find_line(files: Files, line: Int) -> List(Finding) {
  map(get_files(files), create_line_finding(_, line: line, message: "line"))
}

fn find_bad_word(files: Files, _settings: Settings) -> List(Finding) {
  get_files(files)
  |> filter(has_bad_word)
  |> map(create_line_finding(_, line: 1, message: "bad"))
}

fn has_bad_word(file: File) -> Bool {
  string.contains(get_source(file), "bad")
}

fn find_message(files: Files, message: String) -> List(Finding) {
  map(get_files(files), create_line_finding(_, line: 1, message: message))
}

fn find_every_line(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_lines_of_file)
}

fn find_lines_of_file(file: File) -> List(Finding) {
  let count = length(split(trim_end(get_source(file)), "\n"))
  create_line_findings(file, count)
}

fn create_line_findings(file: File, line: Int) -> List(Finding) {
  case line {
    0 -> []
    _ -> [
      create_line_finding(file, line: line, message: "line"),
      ..create_line_findings(file, line - 1)
    ]
  }
}
