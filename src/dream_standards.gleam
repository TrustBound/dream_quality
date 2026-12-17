//// The dream_standards engine: snapshots, rules, the runner, and the
//// reporting helpers. A rule is a Gleam value: its name, description,
//// severity, scope, files and settings, and a check function that reads the
//// same settings. The runner composes rules over module snapshots.

import dream_errors.{type Error as DreamError, Failed, Unavailable}
import dream_standards/internal/byte
import dream_standards/internal/nolint
import dream_standards/internal/walker
import dream_standards/severity.{type Severity}
import glance.{type Module, type Span, Span}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result
import gleam/string
import simplifile

/// One file, read and parsed, ready for the rules. The runner supplies the
/// path and the module name, because the glance AST carries neither. The kind
/// says what the file is, so rules never guess from the path string.
///
/// `name` is the module name as an `import` writes it: the path after the
/// first `src`, `test` or `dev` folder, without `.gleam`. `src/shop/cart.gleam`
/// is `shop/cart`, and so is `build/app/src/shop/cart.gleam`. A file in no
/// such folder keeps its whole path, without `.gleam`.
pub type ModuleSnapshot {
  ModuleSnapshot(
    path: String,
    name: String,
    kind: ModuleKind,
    source: String,
    ast: Module,
  )
}

/// What a file is in the project, from the first `src`, `test` or `dev`
/// folder in its path. A file in none of them is source.
pub type ModuleKind {
  /// A module under `src`, or a file in no such folder.
  Source
  /// A module under `test`.
  Test
  /// A module under `dev`.
  Dev
}

/// A raw result from one rule. No severity here, configuration decides that.
pub type Finding {
  Finding(span: Span, message: String)
}

/// A rule: its name in the form `Department.Name`, a one-line description,
/// the link to the standard it checks, its severity, its scope, the files
/// it covers and skips, its settings, and its check. Make one with
/// `create_rule` and change it with the `set_` functions. Built-in rules and
/// a team's own rules are the same type and run the same way.
pub opaque type Rule {
  Rule(
    name: String,
    description: String,
    standards_url: String,
    severity: Severity,
    scope: Scope,
    allowed_scopes: List(Scope),
    include: List(String),
    exclude: List(String),
    settings: Settings,
    check: fn(Files, Settings) -> List(FileFinding),
  )
}

/// A new rule: severity error, scope `EachFile`, both scopes allowed, every
/// file covered, and no settings. The check gets the files of one call and
/// the rule's settings.
pub fn create_rule(
  name name: String,
  description description: String,
  standards_url standards_url: String,
  check check: fn(Files, Settings) -> List(FileFinding),
) -> Rule {
  Rule(
    name: name,
    description: description,
    standards_url: standards_url,
    severity: severity.Error,
    scope: EachFile,
    allowed_scopes: [EachFile, AllFiles],
    include: [],
    exclude: [],
    settings: Settings([]),
    check: check,
  )
}

/// Gives the rule a name of its own, in place of the name that its author
/// gave it. Use it to run the same rule more than once, each copy with its
/// own settings, severity, scope and files. The name is what the reports,
/// `nolint` comments, `--explain` and the JSON form use. When two copies
/// cover the same file, both run and both report. A run reports an empty
/// name, a name with a character other than a letter, a digit, `.` or `_`,
/// and two rules with one name, with exit code 2.
pub fn set_name(rule: Rule, name: String) -> Rule {
  Rule(..rule, name: name)
}

/// Sets how serious an offense of the rule is. `Off` turns the rule off.
pub fn set_severity(rule: Rule, severity: Severity) -> Rule {
  Rule(..rule, severity: severity)
}

/// Sets which files one call of the check gets. A run reports a scope that
/// the rule does not allow, with exit code 2.
pub fn set_scope(rule: Rule, scope: Scope) -> Rule {
  Rule(..rule, scope: scope)
}

/// Sets the scopes that make sense for the rule. A rule such as "nothing
/// uses this function" allows only `AllFiles`.
pub fn set_allowed_scopes(rule: Rule, scopes: List(Scope)) -> Rule {
  Rule(..rule, allowed_scopes: scopes)
}

/// Sets the files the rule reports on, as path patterns relative to the
/// package root. An empty list, the default, covers every file. A run
/// reports a pattern that matches no file of the package, with exit code 2.
pub fn set_include(rule: Rule, patterns: List(String)) -> Rule {
  Rule(..rule, include: patterns)
}

/// Sets the files the rule does not report on, as path patterns relative to
/// the package root. A rule with the scope `AllFiles` still sees them. A run
/// reports a pattern that matches no file of the package, with exit code 2.
pub fn set_exclude(rule: Rule, patterns: List(String)) -> Rule {
  Rule(..rule, exclude: patterns)
}

/// Sets a whole-number setting of the rule. The rule's own function calls
/// it with the value of its labelled argument, and the check reads the same
/// value with `get_int`, so `--explain` shows exactly what the check uses. A
/// run reports a value below the setting's minimum, with exit code 2.
pub fn set_int(
  rule rule: Rule,
  setting setting: IntSetting,
  value value: Int,
) -> Rule {
  let Settings(stored) = rule.settings
  Rule(
    ..rule,
    settings: Settings([
      IntValue(setting:, value:),
      ..list.filter(stored, is_other_setting(_, setting.name))
    ]),
  )
}

fn is_other_setting(stored: SettingValue, name: String) -> Bool {
  get_setting_name(stored) != name
}

/// The rule's name, such as `Lint.NoNestedCase`.
pub fn get_name(rule: Rule) -> String {
  rule.name
}

/// The rule's one-line description.
pub fn get_description(rule: Rule) -> String {
  rule.description
}

/// The link to the standard that the rule checks.
pub fn get_standards_url(rule: Rule) -> String {
  rule.standards_url
}

/// The rule's severity.
pub fn get_severity(rule: Rule) -> Severity {
  rule.severity
}

/// The rule's scope.
pub fn get_scope(rule: Rule) -> Scope {
  rule.scope
}

/// The path patterns of the files that the rule reports on; empty for
/// every file.
pub fn get_include(rule: Rule) -> List(String) {
  rule.include
}

/// The path patterns of the files that the rule does not report on.
pub fn get_exclude(rule: Rule) -> List(String) {
  rule.exclude
}

/// The settings of the rule, in the order that they were set.
pub fn get_setting_values(rule: Rule) -> List(SettingValue) {
  let Settings(stored) = rule.settings
  list.reverse(stored)
}

/// A whole-number setting that a rule can have: its name, a one-line
/// description, its default and its minimum. Make it once in the rule's
/// module, and pass the same value to `set_int` and `get_int`.
pub opaque type IntSetting {
  IntSetting(name: String, description: String, default: Int, minimum: Int)
}

/// A new whole-number setting.
pub fn create_int_setting(
  name name: String,
  description description: String,
  default default: Int,
  minimum minimum: Int,
) -> IntSetting {
  IntSetting(name:, description:, default:, minimum:)
}

/// The settings that a rule's check gets.
pub opaque type Settings {
  Settings(values: List(SettingValue))
}

/// One setting of a rule with its value. Each kind of setting has its own
/// case, so a check reads each one with a function of its own type.
pub type SettingValue {
  /// A whole number.
  IntValue(setting: IntSetting, value: Int)
}

/// The value of a whole-number setting: the value that the rule set, or the
/// setting's default when the rule did not set it.
pub fn get_int(settings: Settings, setting: IntSetting) -> Int {
  case list.find(settings.values, is_int_value_of(_, setting.name)) {
    Ok(IntValue(value:, ..)) -> value
    Error(Nil) -> setting.default
  }
}

fn is_int_value_of(stored: SettingValue, name: String) -> Bool {
  get_setting_name(stored) == name
}

/// The name of a setting, such as `max_depth`.
pub fn get_setting_name(value: SettingValue) -> String {
  case value {
    IntValue(setting:, ..) -> setting.name
  }
}

/// The one-line description of a setting.
pub fn get_setting_description(value: SettingValue) -> String {
  case value {
    IntValue(setting:, ..) -> setting.description
  }
}

/// The value of a setting as Gleam source, such as `2`.
pub fn format_setting_value(value: SettingValue) -> String {
  case value {
    IntValue(value:, ..) -> int.to_string(value)
  }
}

/// What a run cannot run because of how its rules were set. The compiler
/// cannot catch these, so a run reports them with exit code 2 before it
/// reads any file.
pub type RuleProblem {
  /// Two rules of the run have the same name.
  DuplicateRule(name: String)
  /// A rule name that is empty, or that has a character other than a
  /// letter, a digit, `.` or `_`, so a nolint comment cannot name it.
  InvalidRuleName(name: String)
  /// A whole-number setting is below its minimum.
  SettingBelowMinimum(rule: String, setting: String, value: Int, minimum: Int)
  /// The rule's scope is not one that the rule allows.
  ScopeNotAllowed(rule: String, scope: Scope)
  /// `set_rule` found no rule with this name to replace.
  NoRuleToSet(name: String)
}

/// Checks the rules of a run: `Ok(Nil)`, or every problem, in the order
/// of the rules.
pub fn validate_rules(rules: List(Rule)) -> Result(Nil, List(RuleProblem)) {
  case get_rule_problems(rules) {
    [] -> Ok(Nil)
    problems -> Error(problems)
  }
}

fn get_rule_problems(rules: List(Rule)) -> List(RuleProblem) {
  list.flatten([
    list.filter_map(rules, get_name_problem),
    get_duplicate_problems(rules, []),
    list.flat_map(rules, get_setting_problems),
    list.flat_map(rules, get_scope_problems),
  ])
}

/// One problem for each rule whose name an earlier rule already has.
fn get_duplicate_problems(
  rules: List(Rule),
  seen: List(String),
) -> List(RuleProblem) {
  case rules {
    [] -> []
    [rule, ..rest] -> get_duplicate_problems_from(rule, rest, seen)
  }
}

fn get_duplicate_problems_from(
  rule rule: Rule,
  rest rest: List(Rule),
  seen seen: List(String),
) -> List(RuleProblem) {
  case list.contains(seen, rule.name) {
    True -> [DuplicateRule(rule.name), ..get_duplicate_problems(rest, seen)]
    False -> get_duplicate_problems(rest, [rule.name, ..seen])
  }
}

fn get_name_problem(rule: Rule) -> Result(RuleProblem, Nil) {
  case rule.name != "" && is_name_text(string.to_graphemes(rule.name)) {
    True -> Error(Nil)
    False -> Ok(InvalidRuleName(rule.name))
  }
}

fn is_name_text(characters: List(String)) -> Bool {
  list.all(characters, is_name_character)
}

fn is_name_character(character: String) -> Bool {
  string.contains(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._",
    character,
  )
}

fn get_setting_problems(rule: Rule) -> List(RuleProblem) {
  list.filter_map(get_setting_values(rule), get_setting_problem(_, rule.name))
}

fn get_setting_problem(
  value: SettingValue,
  rule: String,
) -> Result(RuleProblem, Nil) {
  case value {
    IntValue(setting:, value:) if value < setting.minimum ->
      Ok(SettingBelowMinimum(
        rule: rule,
        setting: setting.name,
        value: value,
        minimum: setting.minimum,
      ))
    IntValue(..) -> Error(Nil)
  }
}

fn get_scope_problems(rule: Rule) -> List(RuleProblem) {
  case list.contains(rule.allowed_scopes, rule.scope) {
    True -> []
    False -> [ScopeNotAllowed(rule: rule.name, scope: rule.scope)]
  }
}

/// Which files one call of a rule's check gets.
pub type Scope {
  /// The check runs once for each file, and gets a `Files` that holds that
  /// one file.
  EachFile
  /// The check runs once, and gets every file of the package together: for
  /// a check such as "nothing uses this function", which needs them all.
  AllFiles
}

/// The files that one call of a check gets: one file or many, as the
/// rule's scope says. A check reads them with `get_files`, so the same check
/// works for either scope. Only a run makes one, so a check sees exactly the
/// files that were read.
pub opaque type Files {
  Files(files: List(File))
}

/// One file that a check gets. Only a run makes one, so a finding can only
/// name a file that the check got.
pub opaque type File {
  File(snapshot: ModuleSnapshot)
}

/// A finding of a check, in the file that it belongs to.
pub type FileFinding {
  FileFinding(file: File, finding: Finding)
}

/// The files of one call of a check, in the order of their paths in the
/// package.
pub fn get_files(files: Files) -> List(File) {
  files.files
}

/// The snapshot of one file: its path, module name, kind, source and syntax
/// tree.
pub fn get_snapshot(file: File) -> ModuleSnapshot {
  file.snapshot
}

/// Runs a check of one snapshot on each file, and names the file of each
/// finding. A rule whose findings in a file depend only on that file uses
/// this as its whole check, for either scope.
pub fn get_file_findings(
  files: Files,
  check: fn(ModuleSnapshot) -> List(Finding),
) -> List(FileFinding) {
  list.flat_map(files.files, get_findings_in_file(_, check))
}

fn get_findings_in_file(
  file: File,
  check: fn(ModuleSnapshot) -> List(Finding),
) -> List(FileFinding) {
  list.map(check(file.snapshot), FileFinding(file, _))
}

/// One file of a package run. A rule with the scope `AllFiles` sees both
/// kinds; only a checked file reports offenses.
pub type PackageFile {
  /// A file that reports the offenses of the run's rules, except
  /// `skipped_rules`, with its nolint suppressions applied. `read_path` is
  /// where the file is read, `report_path` is the path that the module and
  /// its offenses carry.
  CheckedFile(read_path: String, report_path: String, skipped_rules: List(Rule))
  /// A file that a rule with the scope `AllFiles` sees and that reports
  /// nothing, such as a file outside the paths of the run.
  ContextFile(read_path: String, report_path: String)
}

/// What a package run found in one file, named by the path it was read
/// from: the report, or the error that stopped the file being read or
/// parsed. A context file's report has no offenses.
pub type FileOutcome {
  FileOutcome(
    read_path: String,
    report: Result(LintReport, DreamError(StandardsError)),
  )
}

/// An offense with the file, the rule, and the configured severity attached.
pub type Offense {
  Offense(
    path: String,
    rule: String,
    severity: Severity,
    span: Span,
    message: String,
  )
}

/// The tool's own errors, typed so that a caller can act on each one. The
/// CLI turns them into text at the console.
pub type StandardsError {
  /// A file could not be read.
  FileUnreadable(path: String, cause: simplifile.FileError)
  /// Gleam source could not be parsed. The line and the column, counted
  /// from 1 in characters, are where the parser stopped.
  SourceUnparseable(path: String, line: Int, column: Int, cause: glance.Error)
}

/// Maps a tool error to the shared Dream error, with the tool error as the
/// cause.
pub fn to_dream_error(error: StandardsError) -> DreamError(StandardsError) {
  case error {
    FileUnreadable(path:, ..) -> Unavailable("could not read " <> path, error)
    SourceUnparseable(path:, ..) -> Failed("could not parse " <> path, error)
  }
}

/// The setting of `no_nested_case`: how many levels of case may sit inside
/// one another.
fn max_depth_setting() -> IntSetting {
  create_int_setting(
    name: "max_depth",
    description: "The most levels of case inside one another.",
    default: 1,
    minimum: 1,
  )
}

/// The Lint.NoNestedCase rule: a case deeper than `max_depth` levels is
/// factored into a helper function. `max_depth: 1`, as in
/// `default_rules()`, allows no case inside another case.
pub fn no_nested_case(max_depth max_depth: Int) -> Rule {
  create_rule(
    name: "Lint.NoNestedCase",
    description: "Factor a nested case into a helper.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases",
    check: get_nested_case_findings,
  )
  |> set_int(max_depth_setting(), max_depth)
}

/// The Lint.NoErrorDiscard rule. The narrow, dangerous shape: an `Error`
/// pattern whose payload is an unbound discard, `_` or `_reason`, and whose
/// body is `Nil`. The clause swallows the failure whole: the reason never
/// reaches the body, and the clause reads as a success.
pub fn no_error_discard() -> Rule {
  create_rule(
    name: "Lint.NoErrorDiscard",
    description: "Never swallow a failure: an Error clause with a Nil body drops the reason entirely.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling",
    check: get_nil_body_findings,
  )
}

/// The Lint.NoErrorReasonDiscard rule. The clause recovers — it returns a
/// value or a new error — but the reason never reaches the body: `Error(_)`
/// with a value body, or `Error(_reason)` with any body that is not `Nil`.
pub fn no_error_reason_discard() -> Rule {
  create_rule(
    name: "Lint.NoErrorReasonDiscard",
    description: "Never discard the reason: an Error clause that recovers must bind the payload, pass it up, or match Error(Nil) when there is none.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling",
    check: get_reason_discard_findings,
  )
}

/// The Naming.NoModulePrefix rule. The module is the namespace: a function
/// whose name repeats the module's last segment says twice what the import
/// already says. `pool_open` in module `pool` fails; `open` passes; a
/// function named exactly after the module passes, the factory exception.
pub fn no_module_prefix() -> Rule {
  create_rule(
    name: "Naming.NoModulePrefix",
    description: "The module is the namespace: a public function does not start with the module name, except a conversion {module}_to_{other} from the module's own type.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md#module-namespace",
    check: get_module_prefix_findings,
  )
}

/// The setting of `few_parameters`: how many parameters without a label a
/// function may have.
fn max_unlabelled_setting() -> IntSetting {
  create_int_setting(
    name: "max_unlabelled",
    description: "The most parameters without a label in one function.",
    default: 2,
    minimum: 0,
  )
}

/// The Functions.FewParameters rule: a function with more than
/// `max_unlabelled` parameters without a label. Labels say what each
/// argument is at the call. The number is the team's choice, so the rule is
/// not in `default_rules()`: add it with `set_rule`.
pub fn few_parameters(max_unlabelled max_unlabelled: Int) -> Rule {
  create_rule(
    name: "Functions.FewParameters",
    description: "A function with many parameters labels them, or takes a record.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/reference/api-design.md#7-few-arguments",
    check: get_unlabelled_parameter_findings,
  )
  |> set_int(max_unlabelled_setting(), max_unlabelled)
}

fn get_unlabelled_parameter_findings(
  files: Files,
  settings: Settings,
) -> List(FileFinding) {
  let max_unlabelled = get_int(settings, max_unlabelled_setting())
  list.flat_map(files.files, get_unlabelled_parameter_file_findings(
    _,
    max_unlabelled,
  ))
}

fn get_unlabelled_parameter_file_findings(
  file: File,
  max_unlabelled: Int,
) -> List(FileFinding) {
  file.snapshot.ast.functions
  |> list.filter_map(get_unlabelled_parameter_finding(_, max_unlabelled))
  |> list.sort(get_finding_order)
  |> list.map(FileFinding(file, _))
}

fn get_unlabelled_parameter_finding(
  definition: glance.Definition(glance.Function),
  max_unlabelled: Int,
) -> Result(Finding, Nil) {
  let function = definition.definition
  let count = list.count(function.parameters, is_unlabelled)
  case count > max_unlabelled {
    True ->
      Ok(Finding(
        span: function.location,
        message: format_unlabelled_message(function.name, count, max_unlabelled),
      ))
    False -> Error(Nil)
  }
}

/// The findings in the order of the source.
fn get_finding_order(a: Finding, b: Finding) -> order.Order {
  int.compare(a.span.start, b.span.start)
}

fn is_unlabelled(parameter: glance.FunctionParameter) -> Bool {
  parameter.label == None
}

fn format_unlabelled_message(
  name name: String,
  count count: Int,
  most most: Int,
) -> String {
  name
  <> " has "
  <> int.to_string(count)
  <> " parameters without a label, the most is "
  <> int.to_string(most)
  <> ": label them, or take a record"
}

/// Run the rules over one module snapshot and return the offenses. Each
/// check gets the one snapshot, whatever its scope.
pub fn run_rules(rules: List(Rule), snapshot: ModuleSnapshot) -> List(Offense) {
  let file = File(snapshot)
  let running = list.filter(rules, is_on)
  run_rules_with_findings(
    running,
    snapshot,
    run_checks(running, [file], [#(file, running)]),
  )
}

/// A rule runs unless its severity is `Off`. A rule that is off stays a
/// valid name for a nolint comment, whose directive is then inert.
fn is_on(rule: Rule) -> Bool {
  rule.severity != severity.Off
}

fn run_rules_with_findings(
  rules rules: List(Rule),
  snapshot snapshot: ModuleSnapshot,
  rule_findings rule_findings: List(RuleFinding),
) -> List(Offense) {
  case rules {
    [] -> []
    [rule, ..rest] ->
      list.append(
        get_rule_offenses(rule, snapshot, rule_findings),
        run_rules_with_findings(rest, snapshot, rule_findings),
      )
  }
}

/// A finding of a rule, with the rule and the path of its file.
type RuleFinding {
  RuleFinding(rule: String, path: String, finding: Finding)
}

/// Runs each rule's check: a rule with the scope `AllFiles` once over
/// `all`, a rule with the scope `EachFile` once for each checked file that
/// runs it. `all` is empty when the package could not be read whole, and
/// then no `AllFiles` check runs.
fn run_checks(
  rules rules: List(Rule),
  all all: List(File),
  checked checked: List(#(File, List(Rule))),
) -> List(RuleFinding) {
  case rules {
    [] -> []
    [rule, ..rest] ->
      list.append(run_check(rule, all, checked), run_checks(rest, all, checked))
  }
}

fn run_check(
  rule rule: Rule,
  all all: List(File),
  checked checked: List(#(File, List(Rule))),
) -> List(RuleFinding) {
  case rule.scope, all {
    AllFiles, [] -> []
    AllFiles, _ -> run_check_on_files(rule, all)
    EachFile, _ ->
      checked
      |> list.filter(is_run_on(_, rule))
      |> list.flat_map(run_check_on_checked_file(_, rule))
  }
}

fn is_run_on(checked: #(File, List(Rule)), rule: Rule) -> Bool {
  list.any(checked.1, has_rule_name(_, rule.name))
}

fn run_check_on_checked_file(
  checked: #(File, List(Rule)),
  rule: Rule,
) -> List(RuleFinding) {
  run_check_on_files(rule, [checked.0])
}

fn run_check_on_files(rule: Rule, files: List(File)) -> List(RuleFinding) {
  list.map(
    rule.check(Files(files), rule.settings),
    file_finding_to_rule_finding(_, rule.name),
  )
}

fn file_finding_to_rule_finding(
  file_finding: FileFinding,
  rule: String,
) -> RuleFinding {
  RuleFinding(
    rule: rule,
    path: file_finding.file.snapshot.path,
    finding: file_finding.finding,
  )
}

/// Derive a 1-based line and grapheme column from a byte offset, for
/// reporting. Line boundaries are found by bytes, the line prefix is sliced
/// by bytes, and the column counts graphemes in that prefix.
pub fn byte_to_position(source: String, byte: Int) -> #(Int, Int) {
  get_position_in_lines(string.split(source, "\n"), byte, 1, 0)
}

fn get_nested_case_findings(
  files: Files,
  settings: Settings,
) -> List(FileFinding) {
  let max_depth = get_int(settings, max_depth_setting())
  list.flat_map(files.files, get_nested_case_file_findings(_, max_depth))
}

fn get_nested_case_file_findings(
  file: File,
  max_depth: Int,
) -> List(FileFinding) {
  walker.walk_case_sites(file.snapshot.ast)
  |> walker.get_nested_case_spans(max_depth)
  |> list.map(create_nested_case_finding)
  |> list.map(FileFinding(file, _))
}

fn get_nil_body_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_nil_body_snapshot_findings)
}

fn get_nil_body_snapshot_findings(snapshot: ModuleSnapshot) -> List(Finding) {
  walker.walk_case_sites(snapshot.ast)
  |> walker.get_error_discards
  |> list.filter_map(create_nil_body_finding)
}

fn get_reason_discard_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_reason_discard_snapshot_findings)
}

fn get_reason_discard_snapshot_findings(
  snapshot: ModuleSnapshot,
) -> List(Finding) {
  walker.walk_case_sites(snapshot.ast)
  |> walker.get_error_discards
  |> list.filter_map(create_reason_discard_finding)
}

fn get_module_prefix_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_module_prefix_snapshot_findings)
}

fn get_module_prefix_snapshot_findings(
  snapshot: ModuleSnapshot,
) -> List(Finding) {
  case snapshot.kind {
    Test | Dev -> []
    Source -> {
      let module_name = get_last_segment(snapshot.name)
      let own_types = get_own_type_names(snapshot.ast)
      get_module_prefix_functions(
        snapshot.ast.functions,
        module_name,
        own_types,
      )
    }
  }
}

fn get_module_prefix_functions(
  functions functions: List(glance.Definition(glance.Function)),
  module_name module_name: String,
  own_types own_types: List(String),
) -> List(Finding) {
  case functions {
    [] -> []
    [first, ..rest] ->
      list.append(
        get_module_prefix_finding(first, module_name, own_types),
        get_module_prefix_functions(rest, module_name, own_types),
      )
  }
}

fn get_last_segment(name: String) -> String {
  case string.split_once(name, "/") {
    Ok(#(_, rest)) -> get_last_segment(rest)
    Error(Nil) -> name
  }
}

/// The names of the types and type aliases the module declares, the types a
/// conversion `{module}_to_{other}` may start from.
fn get_own_type_names(module: Module) -> List(String) {
  list.append(
    get_custom_type_names(module.custom_types),
    get_type_alias_names(module.type_aliases),
  )
}

fn get_custom_type_names(
  definitions: List(glance.Definition(glance.CustomType)),
) -> List(String) {
  case definitions {
    [] -> []
    [first, ..rest] -> [first.definition.name, ..get_custom_type_names(rest)]
  }
}

fn get_type_alias_names(
  definitions: List(glance.Definition(glance.TypeAlias)),
) -> List(String) {
  case definitions {
    [] -> []
    [first, ..rest] -> [first.definition.name, ..get_type_alias_names(rest)]
  }
}

fn get_module_prefix_finding(
  definition definition: glance.Definition(glance.Function),
  module_name module_name: String,
  own_types own_types: List(String),
) -> List(Finding) {
  let function = definition.definition
  case
    function.publicity == glance.Public
    && string.starts_with(function.name, module_name <> "_")
    && function.name != "main"
    && !has_external_attribute(definition.attributes)
    && !is_own_conversion(function, module_name, own_types)
  {
    False -> []
    True -> [
      Finding(
        span: function.location,
        message: format_module_prefix_message(module_name),
      ),
    ]
  }
}

fn has_external_attribute(attributes: List(glance.Attribute)) -> Bool {
  case attributes {
    [] -> False
    [first, ..rest] -> first.name == "external" || has_external_attribute(rest)
  }
}

/// A clear conversion `{module}_to_{other}` may start with the module name
/// when its first argument is the module's own type: `vector_to_list(vector)`
/// in `vector.gleam`.
fn is_own_conversion(
  function function: glance.Function,
  module_name module_name: String,
  own_types own_types: List(String),
) -> Bool {
  let target = string.drop_start(function.name, string.length(module_name) + 1)
  case string.split_once(target, "to_"), function.parameters {
    Ok(#("", other)), [first, ..] ->
      other != "" && is_own_type(first.type_, module_name, own_types)
    _, _ -> False
  }
}

/// The type is declared in this module, without a module qualifier, and its
/// name is the module name in snake case: `Vector` in `vector`.
fn is_own_type(
  type_ type_: Option(glance.Type),
  module_name module_name: String,
  own_types own_types: List(String),
) -> Bool {
  case type_ {
    Some(glance.NamedType(name:, module: None, ..)) ->
      list.contains(own_types, name) && pascal_to_snake(name) == module_name
    _ -> False
  }
}

/// A Gleam type name starts with a capital letter, so the word break that
/// it gets in front is dropped.
fn pascal_to_snake(name: String) -> String {
  string.drop_start(add_word_breaks(string.to_graphemes(name)), 1)
}

fn add_word_breaks(graphemes: List(String)) -> String {
  case graphemes {
    [] -> ""
    [first, ..rest] -> add_word_break(first) <> add_word_breaks(rest)
  }
}

fn add_word_break(grapheme: String) -> String {
  let lower = string.lowercase(grapheme)
  case lower == grapheme {
    True -> grapheme
    False -> "_" <> lower
  }
}

fn format_module_prefix_message(module_name: String) -> String {
  "the function name starts with the module name "
  <> module_name
  <> ": remove it, or start the name with a verb"
}

fn create_nested_case_finding(span: Span) -> Finding {
  Finding(
    span: span,
    message: "case nested inside case, factor it into a helper",
  )
}

fn create_nil_body_finding(
  discard: walker.ErrorDiscard,
) -> Result(Finding, Nil) {
  case discard {
    walker.NilBodyDiscard(span) ->
      Ok(Finding(
        span: span,
        message: "Error payload discarded into a Nil body, the failure is swallowed: bind the reason or return it",
      ))
    walker.ReasonDiscard(_) -> Error(Nil)
  }
}

fn create_reason_discard_finding(
  discard: walker.ErrorDiscard,
) -> Result(Finding, Nil) {
  case discard {
    walker.ReasonDiscard(span) ->
      Ok(Finding(
        span: span,
        message: "Error payload discarded while recovering: bind the reason, pass it up, or match Error(Nil) when there is none",
      ))
    walker.NilBodyDiscard(_) -> Error(Nil)
  }
}

fn get_rule_offenses(
  rule rule: Rule,
  snapshot snapshot: ModuleSnapshot,
  rule_findings rule_findings: List(RuleFinding),
) -> List(Offense) {
  rule_findings
  |> list.filter(is_finding_of(_, rule.name, snapshot.path))
  |> list.map(get_finding)
  |> findings_to_offenses(rule, snapshot.path)
}

fn is_finding_of(
  finding finding: RuleFinding,
  rule rule: String,
  path path: String,
) -> Bool {
  finding.rule == rule && finding.path == path
}

fn get_finding(rule_finding: RuleFinding) -> Finding {
  rule_finding.finding
}

fn findings_to_offenses(
  findings findings: List(Finding),
  rule rule: Rule,
  path path: String,
) -> List(Offense) {
  case findings {
    [] -> []
    [finding, ..rest] ->
      list.append(
        [finding_to_offense(finding, rule, path)],
        findings_to_offenses(rest, rule, path),
      )
  }
}

fn finding_to_offense(
  finding finding: Finding,
  rule rule: Rule,
  path path: String,
) -> Offense {
  Offense(
    path: path,
    rule: rule.name,
    severity: rule.severity,
    span: finding.span,
    message: finding.message,
  )
}

/// `line_start` is the byte where the current line starts.
fn get_position_in_lines(
  lines lines: List(String),
  byte byte: Int,
  line line: Int,
  line_start line_start: Int,
) -> #(Int, Int) {
  case lines {
    [] -> #(line, byte - line_start + 1)
    [first, ..rest] -> get_position_in_line(first, rest, byte, line, line_start)
  }
}

fn get_position_in_line(
  first first: String,
  rest rest: List(String),
  byte byte: Int,
  line line: Int,
  line_start line_start: Int,
) -> #(Int, Int) {
  // Line boundaries and the line prefix are found by bytes. The column
  // counts graphemes in the prefix, the product decision of the position
  // contract.
  let line_bytes = byte.get_utf8_byte_count(first)
  case byte <= line_start + line_bytes {
    True -> #(line, get_prefix_grapheme_count(first, byte - line_start) + 1)
    False ->
      get_position_in_lines(rest, byte, line + 1, line_start + line_bytes + 1)
  }
}

fn get_prefix_grapheme_count(line: String, prefix_bytes: Int) -> Int {
  string.length(byte.get_utf8_slice(line, 0, prefix_bytes))
}

/// The result of linting one file: the source it was read from, so the
/// reporter can derive positions, and the offenses the rules found.
pub type LintReport {
  LintReport(source: String, offenses: List(Offense))
}

/// The default rule set, in order, with the default settings.
/// `few_parameters` is not in it, because its number is a team's choice.
pub fn default_rules() -> List(Rule) {
  [
    no_nested_case(max_depth: 1),
    no_error_discard(),
    no_error_reason_discard(),
    no_module_prefix(),
  ]
}

/// Reads one file, parses it, and runs the given rules over it with nolint
/// suppressions applied. Pass `default_rules()` for the standard rule set.
/// The module name and the kind come from the path, as `ModuleSnapshot`
/// says.
pub fn run_rules_on_file(
  path: String,
  rules: List(Rule),
) -> Result(LintReport, DreamError(StandardsError)) {
  run_rules_on_file_at(path, path, rules)
}

/// Reads one file, parses it, and runs the given rules over it with nolint
/// suppressions applied. The path read from and the path the snapshot
/// carries can differ: the CLI reads the file where the target named it and
/// gives the snapshot the path relative to the repo root, so the module kind
/// and the offense paths follow the package, not the command line.
pub fn run_rules_on_file_at(
  read_path read_path: String,
  snapshot_path snapshot_path: String,
  rules rules: List(Rule),
) -> Result(LintReport, DreamError(StandardsError)) {
  use snapshot <- result.map(load_module(read_path, snapshot_path))
  let file = File(snapshot)
  let running = list.filter(rules, is_on)
  create_lint_report(
    snapshot,
    running,
    run_checks(running, [file], [#(file, running)]),
    get_known_names(rules),
  )
}

/// Reads and parses every file, then runs the rules: a rule with the scope
/// `EachFile` on each checked file that does not skip it, and a rule with
/// the scope `AllFiles` once, over every file, context files included. Each
/// checked file reports the offenses of the rules that it does not skip,
/// with its nolint suppressions applied. A nolint comment may name any rule
/// of the run, so a directive for a rule that the file skips is inert. The
/// outcomes come in the order of the files, and an `AllFiles` check gets
/// the files in that order.
///
/// When a file cannot be read or parsed, its outcome is the error and no
/// `AllFiles` check runs, because it would see only a part of the package.
/// The `EachFile` checks of the other files still run.
pub fn run_rules_on_package(
  files: List(PackageFile),
  rules: List(Rule),
) -> List(FileOutcome) {
  let loaded = list.map(files, load_package_file)
  let all = case list.all(loaded, result.is_ok) {
    True -> list.map(result.values(loaded), File)
    False -> []
  }
  let running = list.filter(rules, is_on)
  let checked = get_checked_files(files, loaded, running)
  create_file_outcomes(
    files,
    loaded,
    running,
    run_checks(running, all, checked),
    get_known_names(rules),
  )
}

/// Each checked file that was read and parsed, with the rules it runs.
fn get_checked_files(
  files files: List(PackageFile),
  loaded loaded: List(Result(ModuleSnapshot, DreamError(StandardsError))),
  rules rules: List(Rule),
) -> List(#(File, List(Rule))) {
  case files, loaded {
    [CheckedFile(skipped_rules:, ..), ..files_rest], [Ok(snapshot), ..rest] -> [
      #(File(snapshot), list.filter(rules, is_unskipped(_, skipped_rules))),
      ..get_checked_files(files_rest, rest, rules)
    ]
    [_, ..files_rest], [_, ..rest] -> get_checked_files(files_rest, rest, rules)
    _, _ -> []
  }
}

/// The rule names that a nolint comment may name: the default rule set and
/// every rule of the run. A rule that is off, that the run leaves out, or
/// that does not run for a file stays a valid name, so its directive is
/// inert rather than unknown.
fn get_known_names(rules: List(Rule)) -> List(String) {
  add_missing_names(get_rule_names(default_rules()), get_rule_names(rules))
}

fn load_package_file(
  file: PackageFile,
) -> Result(ModuleSnapshot, DreamError(StandardsError)) {
  load_module(file.read_path, file.report_path)
}

fn load_module(
  read_path: String,
  report_path: String,
) -> Result(ModuleSnapshot, DreamError(StandardsError)) {
  use source <- result.try(load_source(read_path))
  use ast <- result.try(parse_file(read_path, source))
  Ok(ModuleSnapshot(
    path: report_path,
    name: path_to_module_name(report_path),
    kind: path_to_module_kind(report_path),
    source: source,
    ast: ast,
  ))
}

fn is_unskipped(rule: Rule, skipped_rules: List(Rule)) -> Bool {
  !list.any(skipped_rules, has_rule_name(_, rule.name))
}

fn has_rule_name(rule: Rule, name: String) -> Bool {
  rule.name == name
}

fn create_file_outcomes(
  files files: List(PackageFile),
  loaded loaded: List(Result(ModuleSnapshot, DreamError(StandardsError))),
  rules rules: List(Rule),
  rule_findings rule_findings: List(RuleFinding),
  known_names known_names: List(String),
) -> List(FileOutcome) {
  case files, loaded {
    [file, ..files_rest], [module, ..loaded_rest] -> [
      FileOutcome(
        read_path: file.read_path,
        report: result.map(module, create_file_report(
          _,
          file,
          FileRun(rules:, rule_findings:, known_names:),
        )),
      ),
      ..create_file_outcomes(
        files_rest,
        loaded_rest,
        rules,
        rule_findings,
        known_names,
      )
    ]
    _, _ -> []
  }
}

/// What every file of a package run shares: the run's rules, the findings
/// of their checks, and the rule names a nolint comment may name.
type FileRun {
  FileRun(
    rules: List(Rule),
    rule_findings: List(RuleFinding),
    known_names: List(String),
  )
}

fn create_file_report(
  snapshot snapshot: ModuleSnapshot,
  file file: PackageFile,
  run run: FileRun,
) -> LintReport {
  case file {
    CheckedFile(skipped_rules:, ..) ->
      create_lint_report(
        snapshot,
        list.filter(run.rules, is_unskipped(_, skipped_rules)),
        run.rule_findings,
        run.known_names,
      )
    ContextFile(..) -> LintReport(source: snapshot.source, offenses: [])
  }
}

fn create_lint_report(
  snapshot snapshot: ModuleSnapshot,
  rules rules: List(Rule),
  rule_findings rule_findings: List(RuleFinding),
  known_names known_names: List(String),
) -> LintReport {
  let offenses =
    run_rules_with_findings(rules, snapshot, rule_findings)
    |> run_suppressions(snapshot.source, snapshot.path, _, rules, known_names)
  LintReport(source: snapshot.source, offenses: offenses)
}

/// Apply the nolint suppressions to the offenses from one file. A
/// directive on its own line covers the next line of code; a directive after
/// code covers its own line. A suppression removes the offenses of its rule
/// whose span starts on the line that it covers. A stale suppression — one
/// whose rule ran and found nothing there — becomes an offense of its own
/// under the rule name nolint. A suppression for a rule that did not run,
/// turned off by the config or excluded for the file, is inert: the
/// directive is honest, the rule was never invited, and nothing is reported.
/// A dishonest directive, an unknown rule, a missing reason, or a duplicate,
/// is an offense.
fn run_suppressions(
  source source: String,
  path path: String,
  offenses offenses: List(Offense),
  ran_rules ran_rules: List(Rule),
  known_names known_names: List(String),
) -> List(Offense) {
  let ran_names = get_rule_names(ran_rules)
  let scan = nolint.parse_suppressions(source, known_names)
  let surviving =
    list.filter(offenses, is_unsuppressed(_, source, scan.suppressions))
  let stale =
    list.filter(scan.suppressions, is_stale(_, source, offenses, ran_names))
  list.flatten([
    surviving,
    list.map(stale, create_stale_suppression_offense(_, path)),
    list.map(scan.problems, create_suppression_problem_offense(_, path)),
  ])
}

fn get_rule_names(rules: List(Rule)) -> List(String) {
  case rules {
    [] -> []
    [rule, ..rest] -> [rule.name, ..get_rule_names(rest)]
  }
}

fn is_unsuppressed(
  offense offense: Offense,
  source source: String,
  suppressions suppressions: List(nolint.Suppression),
) -> Bool {
  !list.any(suppressions, is_match(offense, source, _))
}

/// A suppression is stale when its rule ran and no offense of that rule
/// starts on the line that it covers.
fn is_stale(
  suppression suppression: nolint.Suppression,
  source source: String,
  offenses offenses: List(Offense),
  ran_names ran_names: List(String),
) -> Bool {
  list.contains(ran_names, suppression.rule)
  && !list.any(offenses, is_match(_, source, suppression))
}

/// A suppression matches an offense when the rule is the same and the
/// offense's span starts on the line that the suppression covers.
fn is_match(
  offense offense: Offense,
  source source: String,
  suppression suppression: nolint.Suppression,
) -> Bool {
  offense.rule == suppression.rule
  && is_span_on_line(source, offense.span, suppression.line)
}

fn is_span_on_line(
  source source: String,
  span span: Span,
  line line: Int,
) -> Bool {
  let #(offense_line, _) = byte_to_position(source, span.start)
  offense_line == line
}

fn create_stale_suppression_offense(
  suppression: nolint.Suppression,
  path: String,
) -> Offense {
  Offense(
    path: path,
    rule: "nolint",
    severity: severity.Error,
    span: Span(start: suppression.byte, end: suppression.byte),
    message: "stale nolint suppression, no "
      <> suppression.rule
      <> " offense starts on line "
      <> int.to_string(suppression.line),
  )
}

fn create_suppression_problem_offense(
  problem: nolint.Problem,
  path: String,
) -> Offense {
  Offense(
    path: path,
    rule: "nolint",
    severity: severity.Error,
    span: Span(start: problem.byte, end: problem.byte),
    message: problem.message,
  )
}

fn path_to_module_name(path: String) -> String {
  let segments = string.split(remove_gleam_extension(path), "/")
  case get_module_place(segments) {
    Ok(#(_kind, name)) -> string.join(name, "/")
    Error(Nil) -> string.join(segments, "/")
  }
}

fn path_to_module_kind(path: String) -> ModuleKind {
  case get_module_place(string.split(path, "/")) {
    Ok(#(kind, _name)) -> kind
    Error(Nil) -> Source
  }
}

fn remove_gleam_extension(path: String) -> String {
  case string.ends_with(path, ".gleam") {
    True -> byte.get_utf8_slice(path, 0, byte.get_utf8_byte_count(path) - 6)
    False -> path
  }
}

/// The first `src`, `test` or `dev` folder with a file under it: the kind
/// that it gives, and the segments of the path after it.
fn get_module_place(
  segments: List(String),
) -> Result(#(ModuleKind, List(String)), Nil) {
  case segments {
    [] | [_] -> Error(Nil)
    ["src", ..rest] -> Ok(#(Source, rest))
    ["test", ..rest] -> Ok(#(Test, rest))
    ["dev", ..rest] -> Ok(#(Dev, rest))
    [_, ..rest] -> get_module_place(rest)
  }
}

fn load_source(path: String) -> Result(String, DreamError(StandardsError)) {
  case simplifile.read(path) {
    Ok(source) -> Ok(source)
    Error(cause) -> Error(to_dream_error(FileUnreadable(path:, cause:)))
  }
}

fn parse_file(
  path: String,
  source: String,
) -> Result(Module, DreamError(StandardsError)) {
  case glance.module(source) {
    Ok(ast) -> Ok(ast)
    Error(cause) -> {
      let #(line, column) =
        byte_to_position(source, get_parse_error_byte(source, cause))
      Error(to_dream_error(SourceUnparseable(path:, line:, column:, cause:)))
    }
  }
}

/// The byte where the parser stopped: the unexpected token, or the end of
/// the source.
fn get_parse_error_byte(source: String, error: glance.Error) -> Int {
  case error {
    glance.UnexpectedToken(position:, ..) -> position.byte_offset
    glance.UnexpectedEndOfInput -> byte.get_utf8_byte_count(source)
  }
}

/// The process entrypoint, in Erlang: it reads the plain arguments, calls
/// the CLI, prints the output, and halts with the exit code the run
/// decided. Keeping it here means `gleam run -m dream_standards` is the
/// tool, and the halt is the only place the exit code leaves the system.
@external(erlang, "dream_standards_main", "main")
pub fn main() -> Nil

fn add_missing_names(
  names names: List(String),
  more more: List(String),
) -> List(String) {
  case more {
    [] -> names
    [name, ..rest] -> add_missing_names(add_missing_name(names, name), rest)
  }
}

fn add_missing_name(names: List(String), name: String) -> List(String) {
  case list.contains(names, name) {
    True -> names
    False -> list.append(names, [name])
  }
}
