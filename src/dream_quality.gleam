//// The engine of Dream Quality: rules, the files that a check gets, and
//// the functions that run the rules. A rule is a Gleam value with a name,
//// a description, a severity, a scope, its files and its settings, and a
//// check that reads the same settings.

import dream_errors.{type Error as DreamError, Failed, Unavailable}
import dream_quality/internal/byte
import dream_quality/internal/nolint
import dream_quality/internal/walker
import dream_quality/severity.{type Severity}
import glance.{type Module, type Span, Span}
import gleam/int
import gleam/list
import gleam/option.{None}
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
  /// A file with its path, module name, kind, source and syntax tree.
  ModuleSnapshot(
    /// The path of the file, relative to the package root in a run.
    path: String,
    /// The module name as an `import` writes it, such as `shop/cart`.
    name: String,
    /// What the file is: `Source`, `Test` or `Dev`.
    kind: ModuleKind,
    /// The text of the file.
    source: String,
    /// The syntax tree of the file, from glance.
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

/// A place in a file that a check reports, with its message. It has no
/// severity: the run gives it the severity of the rule.
pub type Finding {
  /// One finding of a check.
  Finding(
    /// The bytes of the source that the finding covers. The report gives
    /// the line and the column of its start.
    span: Span,
    /// What is wrong and how to fix it.
    message: String,
  )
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

/// Makes a rule from its name, description, link and check.
///
/// The name has the form `Department.Name`. Returns a rule at error
/// severity, with the scope `EachFile`, both scopes allowed, every file
/// covered, and no settings. The check gets the files of one call and the
/// settings of the rule, and returns one `FileFinding` for each offense.
/// This function cannot fail. A run checks the name before it reads a file,
/// and reports a bad name with exit code 2.
///
/// ### Make a rule of your own <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/create_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileFinding, type Files, type Finding, type ModuleSnapshot, type Rule,
///   type Settings, Finding, create_rule, get_file_findings,
/// }
/// import glance.{Span}
/// import gleam/string
///
/// /// A rule of your own: a module holds no `TODO`.
/// pub fn no_todo() -> Rule {
///   create_rule(
///     name: "Team.NoTodo",
///     description: "A module holds no TODO.",
///     standards_url: "https://example.com/standards#no-todo",
///     check: get_todo_findings,
///   )
/// }
///
/// fn get_todo_findings(files: Files, _settings: Settings) -> List(FileFinding) {
///   get_file_findings(files, get_todo_findings_in_module)
/// }
///
/// fn get_todo_findings_in_module(snapshot: ModuleSnapshot) -> List(Finding) {
///   case string.contains(snapshot.source, "TODO") {
///     True -> [Finding(span: Span(start: 0, end: 0), message: "finish the TODO")]
///     False -> []
///   }
/// }
/// ```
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
/// gave it.
///
/// Returns the rule with the new name. Use it to run the same rule more than
/// once, each copy with its own settings, severity, scope and files.
/// Reports, `nolint` comments, `--explain` and the JSON form use the name.
/// When two copies cover the same file, both run and both report. A run
/// reports an empty name, a name with a character other than a letter, a
/// digit, `.` or `_`, and two rules with one name, with exit code 2.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_name(rule: Rule, name: String) -> Rule {
  Rule(..rule, name: name)
}

/// Sets how serious an offense of the rule is.
///
/// Returns the rule with the new severity. `Off` turns the rule off, and its
/// `nolint` comments then do nothing.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_severity(rule: Rule, severity: Severity) -> Rule {
  Rule(..rule, severity: severity)
}

/// Sets which files one call of the check gets.
///
/// Returns the rule with the new scope. A run reports a scope that the rule
/// does not allow, with exit code 2.
///
/// ### Check all files in one call <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/no_dev_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type FileFinding, type Files, type Rule, type Settings, AllFiles,
///   Dev, FileFinding, Finding, create_rule, get_files, get_snapshot, set_scope,
/// }
/// import glance.{Span}
/// import gleam/list
///
/// /// A rule that reports each module under `dev`, once over all files.
/// pub fn no_dev_modules() -> Rule {
///   create_rule(
///     name: "Team.NoDevModules",
///     description: "The package has no modules under dev.",
///     standards_url: "https://example.com/standards#no-dev-modules",
///     check: get_dev_findings,
///   )
///   |> set_scope(AllFiles)
/// }
///
/// fn get_dev_findings(files: Files, _settings: Settings) -> List(FileFinding) {
///   get_files(files)
///   |> list.filter(is_dev_module)
///   |> list.map(create_dev_finding)
/// }
///
/// fn is_dev_module(file: File) -> Bool {
///   get_snapshot(file).kind == Dev
/// }
///
/// fn create_dev_finding(file: File) -> FileFinding {
///   FileFinding(
///     file: file,
///     finding: Finding(span: Span(start: 0, end: 0), message: "move it to src"),
///   )
/// }
/// ```
pub fn set_scope(rule: Rule, scope: Scope) -> Rule {
  Rule(..rule, scope: scope)
}

/// Sets the scopes that the rule allows.
///
/// Returns the rule with the new list. A rule such as "nothing uses this
/// function" allows only `AllFiles`. A run reports a rule whose scope is not
/// in the list, with exit code 2.
///
/// ### Allow only one scope <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/few_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileFinding, type Files, type Rule, type Settings, AllFiles, FileFinding,
///   Finding, create_rule, get_files, set_allowed_scopes, set_scope,
/// }
/// import glance.{Span}
/// import gleam/list
///
/// /// A rule that needs the whole package: it has at most 50 modules. One
/// /// file alone cannot answer that, so the rule allows only `AllFiles`.
/// pub fn few_modules() -> Rule {
///   create_rule(
///     name: "Team.FewModules",
///     description: "The package has at most 50 modules.",
///     standards_url: "https://example.com/standards#few-modules",
///     check: get_module_count_findings,
///   )
///   |> set_scope(AllFiles)
///   |> set_allowed_scopes([AllFiles])
/// }
///
/// fn get_module_count_findings(
///   files: Files,
///   _settings: Settings,
/// ) -> List(FileFinding) {
///   let modules = get_files(files)
///   case list.length(modules) > 50, modules {
///     True, [first, ..] -> [
///       FileFinding(
///         file: first,
///         finding: Finding(span: Span(start: 0, end: 0), message: "split it"),
///       ),
///     ]
///     _, _ -> []
///   }
/// }
/// ```
pub fn set_allowed_scopes(rule: Rule, scopes: List(Scope)) -> Rule {
  Rule(..rule, allowed_scopes: scopes)
}

/// Sets the files that the rule reports on, as path patterns relative to the
/// package root.
///
/// Returns the rule with the new patterns. An empty list, the default,
/// covers every file. A run reports a pattern that matches no file of the
/// package, with exit code 2.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_include(rule: Rule, patterns: List(String)) -> Rule {
  Rule(..rule, include: patterns)
}

/// Sets the files that the rule does not report on, as path patterns
/// relative to the package root.
///
/// Returns the rule with the new patterns. A rule with the scope `AllFiles`
/// still sees these files. A run reports a pattern that matches no file of
/// the package, with exit code 2.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_exclude(rule: Rule, patterns: List(String)) -> Rule {
  Rule(..rule, exclude: patterns)
}

/// Sets a whole-number setting of the rule.
///
/// Returns the rule with the value. A second call for the same setting
/// replaces the first value. The function that makes the rule calls it with
/// the value of its labelled argument, and the check reads the same value
/// with `get_int`, so `--explain` shows the value that the check uses. A run
/// reports a value below the minimum of the setting, with exit code 2.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileFinding, type Files, type Finding, type IntSetting,
///   type ModuleSnapshot, type Rule, type Settings, Finding, create_int_setting,
///   create_rule, get_file_findings, get_int, set_int,
/// }
/// import glance.{Span}
/// import gleam/list
/// import gleam/string
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     standards_url: "https://example.com/standards#max-lines",
///     check: get_long_module_findings,
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn get_long_module_findings(
///   files: Files,
///   settings: Settings,
/// ) -> List(FileFinding) {
///   get_file_findings(files, get_long_module_finding(
///     _,
///     get_int(settings, most_setting()),
///   ))
/// }
///
/// fn get_long_module_finding(
///   snapshot: ModuleSnapshot,
///   most: Int,
/// ) -> List(Finding) {
///   case list.length(string.split(snapshot.source, "\n")) > most {
///     True -> [Finding(span: Span(start: 0, end: 0), message: "split the module")]
///     False -> []
///   }
/// }
/// ```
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

/// Gets the name of the rule, such as `Lint.NoNestedCase`.
///
/// Returns the name from `create_rule`, or from `set_name` when it changed
/// the name.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_name, get_standards_url}
///
/// /// Describes a rule in one line, as a help page can show it.
/// pub fn describe_rule(rule: Rule) -> String {
///   get_name(rule)
///   <> ": "
///   <> get_description(rule)
///   <> " See "
///   <> get_standards_url(rule)
/// }
/// ```
pub fn get_name(rule: Rule) -> String {
  rule.name
}

/// Gets the one-line description of the rule.
///
/// Returns the description from `create_rule`.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_name, get_standards_url}
///
/// /// Describes a rule in one line, as a help page can show it.
/// pub fn describe_rule(rule: Rule) -> String {
///   get_name(rule)
///   <> ": "
///   <> get_description(rule)
///   <> " See "
///   <> get_standards_url(rule)
/// }
/// ```
pub fn get_description(rule: Rule) -> String {
  rule.description
}

/// Gets the link to the standard that the rule checks.
///
/// Returns the link from `create_rule`.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_name, get_standards_url}
///
/// /// Describes a rule in one line, as a help page can show it.
/// pub fn describe_rule(rule: Rule) -> String {
///   get_name(rule)
///   <> ": "
///   <> get_description(rule)
///   <> " See "
///   <> get_standards_url(rule)
/// }
/// ```
pub fn get_standards_url(rule: Rule) -> String {
  rule.standards_url
}

/// Gets the severity of the rule.
///
/// Returns `Error`, unless `set_severity` changed it.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type Scope, get_exclude, get_include, get_scope, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its scope, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Scope, List(String), List(String)) {
///   #(get_severity(rule), get_scope(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_severity(rule: Rule) -> Severity {
  rule.severity
}

/// Gets the scope of the rule.
///
/// Returns `EachFile`, unless `set_scope` changed it.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type Scope, get_exclude, get_include, get_scope, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its scope, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Scope, List(String), List(String)) {
///   #(get_severity(rule), get_scope(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_scope(rule: Rule) -> Scope {
  rule.scope
}

/// Gets the path patterns of the files that the rule reports on.
///
/// Returns an empty list when the rule covers every file.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type Scope, get_exclude, get_include, get_scope, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its scope, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Scope, List(String), List(String)) {
///   #(get_severity(rule), get_scope(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_include(rule: Rule) -> List(String) {
  rule.include
}

/// Gets the path patterns of the files that the rule does not report on.
///
/// Returns an empty list when the rule skips no file.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type Scope, get_exclude, get_include, get_scope, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its scope, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Scope, List(String), List(String)) {
///   #(get_severity(rule), get_scope(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_exclude(rule: Rule) -> List(String) {
  rule.exclude
}

/// Gets the settings of the rule.
///
/// Returns each setting with its value, in the order that they were set. A
/// setting that the rule never set is not in the list.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list
///
/// /// Lists the settings of a rule, one line each, as `--explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   list.map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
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

/// Makes a whole-number setting from its name, description, default and
/// minimum.
///
/// Returns the setting. Make it once in the module of the rule, and give the
/// same value to `set_int` and `get_int`.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileFinding, type Files, type Finding, type IntSetting,
///   type ModuleSnapshot, type Rule, type Settings, Finding, create_int_setting,
///   create_rule, get_file_findings, get_int, set_int,
/// }
/// import glance.{Span}
/// import gleam/list
/// import gleam/string
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     standards_url: "https://example.com/standards#max-lines",
///     check: get_long_module_findings,
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn get_long_module_findings(
///   files: Files,
///   settings: Settings,
/// ) -> List(FileFinding) {
///   get_file_findings(files, get_long_module_finding(
///     _,
///     get_int(settings, most_setting()),
///   ))
/// }
///
/// fn get_long_module_finding(
///   snapshot: ModuleSnapshot,
///   most: Int,
/// ) -> List(Finding) {
///   case list.length(string.split(snapshot.source, "\n")) > most {
///     True -> [Finding(span: Span(start: 0, end: 0), message: "split the module")]
///     False -> []
///   }
/// }
/// ```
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
  IntValue(
    /// The setting.
    setting: IntSetting,
    /// The value that the rule set.
    value: Int,
  )
}

/// Gets the value of a whole-number setting.
///
/// Returns the value that the rule set, or the default of the setting when
/// the rule did not set it.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileFinding, type Files, type Finding, type IntSetting,
///   type ModuleSnapshot, type Rule, type Settings, Finding, create_int_setting,
///   create_rule, get_file_findings, get_int, set_int,
/// }
/// import glance.{Span}
/// import gleam/list
/// import gleam/string
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     standards_url: "https://example.com/standards#max-lines",
///     check: get_long_module_findings,
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn get_long_module_findings(
///   files: Files,
///   settings: Settings,
/// ) -> List(FileFinding) {
///   get_file_findings(files, get_long_module_finding(
///     _,
///     get_int(settings, most_setting()),
///   ))
/// }
///
/// fn get_long_module_finding(
///   snapshot: ModuleSnapshot,
///   most: Int,
/// ) -> List(Finding) {
///   case list.length(string.split(snapshot.source, "\n")) > most {
///     True -> [Finding(span: Span(start: 0, end: 0), message: "split the module")]
///     False -> []
///   }
/// }
/// ```
pub fn get_int(settings: Settings, setting: IntSetting) -> Int {
  case list.find(settings.values, is_int_value_of(_, setting.name)) {
    Ok(IntValue(value:, ..)) -> value
    Error(Nil) -> setting.default
  }
}

fn is_int_value_of(stored: SettingValue, name: String) -> Bool {
  get_setting_name(stored) == name
}

/// Gets the name of a setting, such as `max_depth`.
///
/// Returns the name from `create_int_setting`.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list
///
/// /// Lists the settings of a rule, one line each, as `--explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   list.map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
pub fn get_setting_name(value: SettingValue) -> String {
  case value {
    IntValue(setting:, ..) -> setting.name
  }
}

/// Gets the one-line description of a setting.
///
/// Returns the description from `create_int_setting`.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list
///
/// /// Lists the settings of a rule, one line each, as `--explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   list.map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
pub fn get_setting_description(value: SettingValue) -> String {
  case value {
    IntValue(setting:, ..) -> setting.description
  }
}

/// Formats the value of a setting as Gleam source, such as `2`.
///
/// Returns the text that `--explain` shows for the value.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list
///
/// /// Lists the settings of a rule, one line each, as `--explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   list.map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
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
  DuplicateRule(
    /// The name of the two rules.
    name: String,
  )
  /// A rule name that is empty, or that has a character other than a
  /// letter, a digit, `.` or `_`, so a nolint comment cannot name it.
  InvalidRuleName(
    /// The name of the rule.
    name: String,
  )
  /// A whole-number setting is below its minimum.
  SettingBelowMinimum(
    /// The name of the rule.
    rule: String,
    /// The name of the setting.
    setting: String,
    /// The value that the rule set.
    value: Int,
    /// The least value of the setting.
    minimum: Int,
  )
  /// The rule's scope is not one that the rule allows.
  ScopeNotAllowed(
    /// The name of the rule.
    rule: String,
    /// The scope that the rule has.
    scope: Scope,
  )
  /// `set_rule` found no rule with this name to replace.
  NoRuleToSet(
    /// The name of the rule that `set_rule` got.
    name: String,
  )
}

/// Checks the rules of a run before the run reads a file.
///
/// Returns `Ok(Nil)` when the rules can run. Otherwise returns `Error` with
/// every problem: first each bad name, then each duplicate name, then each
/// setting below its minimum, then each scope that a rule does not allow. In
/// each group, the problems come in the order of the rules.
///
/// ### Find two rules with one name <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/check_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type RuleProblem, no_nested_case, validate_rules}
///
/// /// Checks two copies of one rule that have the same name.
/// pub fn check_twin_rules() -> Result(Nil, List(RuleProblem)) {
///   validate_rules([no_nested_case(max_depth: 1), no_nested_case(max_depth: 2)])
/// }
/// ```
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
  /// A finding with its file.
  FileFinding(
    /// The file that the finding belongs to. It is one of the files that
    /// the check got.
    file: File,
    /// The place and the message.
    finding: Finding,
  )
}

/// Gets the files of one call of a check.
///
/// Returns one file for a rule with the scope `EachFile`. Returns every file
/// of the package for a rule with the scope `AllFiles`, in the order of the
/// run.
///
/// ### Check all files in one call <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/no_dev_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type FileFinding, type Files, type Rule, type Settings, AllFiles,
///   Dev, FileFinding, Finding, create_rule, get_files, get_snapshot, set_scope,
/// }
/// import glance.{Span}
/// import gleam/list
///
/// /// A rule that reports each module under `dev`, once over all files.
/// pub fn no_dev_modules() -> Rule {
///   create_rule(
///     name: "Team.NoDevModules",
///     description: "The package has no modules under dev.",
///     standards_url: "https://example.com/standards#no-dev-modules",
///     check: get_dev_findings,
///   )
///   |> set_scope(AllFiles)
/// }
///
/// fn get_dev_findings(files: Files, _settings: Settings) -> List(FileFinding) {
///   get_files(files)
///   |> list.filter(is_dev_module)
///   |> list.map(create_dev_finding)
/// }
///
/// fn is_dev_module(file: File) -> Bool {
///   get_snapshot(file).kind == Dev
/// }
///
/// fn create_dev_finding(file: File) -> FileFinding {
///   FileFinding(
///     file: file,
///     finding: Finding(span: Span(start: 0, end: 0), message: "move it to src"),
///   )
/// }
/// ```
pub fn get_files(files: Files) -> List(File) {
  files.files
}

/// Gets the snapshot of one file.
///
/// Returns its path, its module name, its kind, its source and its syntax
/// tree.
///
/// ### Check all files in one call <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/no_dev_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type FileFinding, type Files, type Rule, type Settings, AllFiles,
///   Dev, FileFinding, Finding, create_rule, get_files, get_snapshot, set_scope,
/// }
/// import glance.{Span}
/// import gleam/list
///
/// /// A rule that reports each module under `dev`, once over all files.
/// pub fn no_dev_modules() -> Rule {
///   create_rule(
///     name: "Team.NoDevModules",
///     description: "The package has no modules under dev.",
///     standards_url: "https://example.com/standards#no-dev-modules",
///     check: get_dev_findings,
///   )
///   |> set_scope(AllFiles)
/// }
///
/// fn get_dev_findings(files: Files, _settings: Settings) -> List(FileFinding) {
///   get_files(files)
///   |> list.filter(is_dev_module)
///   |> list.map(create_dev_finding)
/// }
///
/// fn is_dev_module(file: File) -> Bool {
///   get_snapshot(file).kind == Dev
/// }
///
/// fn create_dev_finding(file: File) -> FileFinding {
///   FileFinding(
///     file: file,
///     finding: Finding(span: Span(start: 0, end: 0), message: "move it to src"),
///   )
/// }
/// ```
pub fn get_snapshot(file: File) -> ModuleSnapshot {
  file.snapshot
}

/// Runs a check of one snapshot on each file.
///
/// Returns the findings of every file, each with the file that it belongs
/// to. A rule whose findings in a file depend only on that file uses this as
/// its whole check, for either scope.
///
/// ### Make a rule of your own <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/create_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileFinding, type Files, type Finding, type ModuleSnapshot, type Rule,
///   type Settings, Finding, create_rule, get_file_findings,
/// }
/// import glance.{Span}
/// import gleam/string
///
/// /// A rule of your own: a module holds no `TODO`.
/// pub fn no_todo() -> Rule {
///   create_rule(
///     name: "Team.NoTodo",
///     description: "A module holds no TODO.",
///     standards_url: "https://example.com/standards#no-todo",
///     check: get_todo_findings,
///   )
/// }
///
/// fn get_todo_findings(files: Files, _settings: Settings) -> List(FileFinding) {
///   get_file_findings(files, get_todo_findings_in_module)
/// }
///
/// fn get_todo_findings_in_module(snapshot: ModuleSnapshot) -> List(Finding) {
///   case string.contains(snapshot.source, "TODO") {
///     True -> [Finding(span: Span(start: 0, end: 0), message: "finish the TODO")]
///     False -> []
///   }
/// }
/// ```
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
  CheckedFile(
    /// Where the run reads the file.
    read_path: String,
    /// The path that the module and its offenses carry.
    report_path: String,
    /// The rules that do not report in this file.
    skipped_rules: List(Rule),
  )
  /// A file that a rule with the scope `AllFiles` sees and that reports
  /// nothing, such as a file outside the paths of the run.
  ContextFile(
    /// Where the run reads the file.
    read_path: String,
    /// The path that the module carries.
    report_path: String,
  )
}

/// What a package run found in one file, named by the path it was read
/// from: the report, or the error that stopped the file being read or
/// parsed. A context file's report has no offenses.
pub type FileOutcome {
  /// The outcome of one file.
  FileOutcome(
    /// Where the run read the file.
    read_path: String,
    /// The report of the file, or the error that stopped the file being
    /// read or parsed.
    report: Result(LintReport, DreamError(StandardsError)),
  )
}

/// A finding that a run reports, with its file, its rule and its severity.
pub type Offense {
  /// One offense.
  Offense(
    /// The path of the file.
    path: String,
    /// The name of the rule, or `nolint` for a problem of a `nolint`
    /// comment.
    rule: String,
    /// The severity of the rule in the run.
    severity: Severity,
    /// The bytes of the source that the offense covers. Give its start to
    /// `byte_to_position` for the line and the column.
    span: Span,
    /// What is wrong and how to fix it.
    message: String,
  )
}

/// The tool's own errors, typed so that a caller can act on each one. The
/// CLI turns them into text at the console.
pub type StandardsError {
  /// A file could not be read.
  FileUnreadable(
    /// The path of the file.
    path: String,
    /// Why the file could not be read.
    cause: simplifile.FileError,
  )
  /// Gleam source could not be parsed.
  SourceUnparseable(
    /// The path of the file.
    path: String,
    /// The line where the parser stopped, counted from 1.
    line: Int,
    /// The column where the parser stopped, counted from 1 in characters.
    column: Int,
    /// The error of the parser.
    cause: glance.Error,
  )
}

/// Turns a tool error into the shared Dream error.
///
/// Returns `Unavailable` for `FileUnreadable` and `Failed` for
/// `SourceUnparseable`. The message names the path, and the cause is the
/// tool error.
///
/// ### Read the message of a tool error <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/dream_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{message}
/// import dream_quality.{FileUnreadable, to_dream_error}
/// import simplifile.{Enoent}
///
/// /// Turns a missing file into the shared Dream error, and reads its message.
/// pub fn describe_missing_file() -> String {
///   FileUnreadable(path: "src/app.gleam", cause: Enoent)
///   |> to_dream_error
///   |> message
/// }
/// ```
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

/// Makes the `Lint.NoNestedCase` rule, which reports a `case` more than
/// `max_depth` levels deep.
///
/// Returns the rule at error severity. `max_depth: 1`, as in
/// `default_rules()`, allows no `case` inside another `case`. A `case` in
/// the subject of another `case` counts as one level down. The least value
/// is 1, and a run reports a smaller value with exit code 2.
///
/// ### Pick the built-in rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, no_error_discard, no_module_prefix, no_nested_case,
/// }
///
/// /// The built-in rules, with one `case` allowed inside another, and at most
/// /// three parameters without a label.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_nested_case(max_depth max_depth: Int) -> Rule {
  create_rule(
    name: "Lint.NoNestedCase",
    description: "Factor a nested case into a helper.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#no-nested-cases",
    check: get_nested_case_findings,
  )
  |> set_int(max_depth_setting(), max_depth)
}

/// Makes the `Lint.NoErrorDiscard` rule, which reports a pattern that drops
/// the reason of an `Error`.
///
/// Returns the rule at error severity. The rule looks only at a `case`
/// directly on a function call, also through a pipe. It reports `Error(_)`,
/// `Error(_reason)`, and a `_` next to `Ok(..)` when no pattern names
/// `Error`. The value of a call has no name, so the reason is lost.
///
/// A `case` on a name gets no report, because the name can keep the reason.
/// A module with its own `Error` or `Ok` constructor gets no report for that
/// constructor.
///
/// ### Pick the built-in rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, no_error_discard, no_module_prefix, no_nested_case,
/// }
///
/// /// The built-in rules, with one `case` allowed inside another, and at most
/// /// three parameters without a label.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_error_discard() -> Rule {
  create_rule(
    name: "Lint.NoErrorDiscard",
    description: "A case directly on a call names the reason of each Error.",
    standards_url: "https://github.com/TrustBound/dream/blob/main/docs/contributing/testing.md#error-handling",
    check: get_dropped_reason_findings,
  )
}

/// Makes the `Naming.NoModulePrefix` rule, which reports a public function
/// whose name repeats the module name.
///
/// Returns the rule at error severity. The rule reports a public function in
/// `src` whose name starts with the last part of the module name and `_`,
/// and has no `_to_`. `pool_open` in module `pool` gets a report, and `open`
/// and `pool` do not. A name with `_to_` gets no report, because it can be a
/// conversion from the type of the module, such as `vector_to_list`.
/// External functions get no report.
///
/// ### Pick the built-in rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, no_error_discard, no_module_prefix, no_nested_case,
/// }
///
/// /// The built-in rules, with one `case` allowed inside another, and at most
/// /// three parameters without a label.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_module_prefix() -> Rule {
  create_rule(
    name: "Naming.NoModulePrefix",
    description: "A public function does not start with the module name, except a conversion {module}_to_{other}.",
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

/// Makes the `Functions.FewParameters` rule, which reports a function with
/// more than `max_unlabelled` parameters without a label.
///
/// Returns the rule at error severity. Labels say what each argument is at
/// the call. The number is the choice of each team, so the rule is not in
/// `default_rules()`: add it with `standards.add_rule`. The least value is
/// 0, and a run reports a smaller value with exit code 2.
///
/// ### Pick the built-in rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, few_parameters, no_error_discard, no_module_prefix, no_nested_case,
/// }
///
/// /// The built-in rules, with one `case` allowed inside another, and at most
/// /// three parameters without a label.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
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

/// Runs the rules over one module snapshot.
///
/// Returns the offenses, rule by rule in the order of the rules. A rule that
/// is `Off` does not run. Each check gets the one snapshot, whatever its
/// scope. This function reads no file, and it does not apply `nolint`
/// comments.
///
/// ### Lint source that is not in a file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/lint_source.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Offense, ModuleSnapshot, Source, default_rules, run_rules,
/// }
/// import glance
/// import gleam/result
///
/// /// Lints Gleam source that is not in a file, as the module `app`.
/// pub fn lint_source(source: String) -> Result(List(Offense), glance.Error) {
///   use ast <- result.map(glance.module(source))
///   let snapshot =
///     ModuleSnapshot(
///       path: "src/app.gleam",
///       name: "app",
///       kind: Source,
///       source: source,
///       ast: ast,
///     )
///   run_rules(default_rules(), snapshot)
/// }
/// ```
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

/// Converts a byte offset in the source to a line and a column.
///
/// Returns `#(line, column)`, both counted from 1. The column counts
/// graphemes, so `é` is one column.
///
/// ### Find the line and column of each offense <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/positions.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type LintReport, type Offense, byte_to_position}
/// import gleam/list
///
/// /// Gives the line and the column of each offense in a report.
/// pub fn get_positions(report: LintReport) -> List(#(Int, Int)) {
///   list.map(report.offenses, get_position(_, report.source))
/// }
///
/// fn get_position(offense: Offense, source: String) -> #(Int, Int) {
///   byte_to_position(source, offense.span.start)
/// }
/// ```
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

fn get_dropped_reason_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  get_file_findings(files, get_dropped_reason_snapshot_findings)
}

fn get_dropped_reason_snapshot_findings(
  snapshot: ModuleSnapshot,
) -> List(Finding) {
  walker.get_dropped_reason_spans(snapshot.ast)
  |> list.map(create_dropped_reason_finding)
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
      get_module_prefix_functions(snapshot.ast.functions, module_name)
    }
  }
}

fn get_module_prefix_functions(
  functions: List(glance.Definition(glance.Function)),
  module_name: String,
) -> List(Finding) {
  case functions {
    [] -> []
    [first, ..rest] ->
      list.append(
        get_module_prefix_finding(first, module_name),
        get_module_prefix_functions(rest, module_name),
      )
  }
}

fn get_last_segment(name: String) -> String {
  case string.split_once(name, "/") {
    Ok(#(_, rest)) -> get_last_segment(rest)
    Error(Nil) -> name
  }
}

fn get_module_prefix_finding(
  definition: glance.Definition(glance.Function),
  module_name: String,
) -> List(Finding) {
  case is_reported_name(definition, module_name) {
    False -> []
    True -> [
      Finding(
        span: definition.definition.location,
        message: format_module_prefix_message(module_name),
      ),
    ]
  }
}

/// A public Gleam function whose name repeats the module name.
fn is_reported_name(
  definition: glance.Definition(glance.Function),
  module_name: String,
) -> Bool {
  is_public_gleam_function(definition)
  && has_module_prefix(definition.definition.name, module_name)
}

/// An external function gets its name from the code that it calls.
fn is_public_gleam_function(
  definition: glance.Definition(glance.Function),
) -> Bool {
  definition.definition.publicity == glance.Public
  && !has_external_attribute(definition.attributes)
}

/// A name with `_to_` can be a conversion from the module's own type, which
/// 4.2 allows. The rule cannot see the type, so it skips the name.
fn has_module_prefix(name: String, module_name: String) -> Bool {
  string.starts_with(name, module_name <> "_") && !string.contains(name, "_to_")
}

fn has_external_attribute(attributes: List(glance.Attribute)) -> Bool {
  case attributes {
    [] -> False
    [first, ..rest] -> first.name == "external" || has_external_attribute(rest)
  }
}

fn format_module_prefix_message(module_name: String) -> String {
  "the function name starts with the module name "
  <> module_name
  <> ": remove it, or name the module after its subject"
}

fn create_nested_case_finding(span: Span) -> Finding {
  Finding(
    span: span,
    message: "case nested inside case, factor it into a helper",
  )
}

fn create_dropped_reason_finding(span: Span) -> Finding {
  Finding(
    span: span,
    message: "This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`.",
  )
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
  /// The report of one file.
  LintReport(
    /// The text of the file.
    source: String,
    /// The offenses that the rules found, after the `nolint` comments.
    offenses: List(Offense),
  )
}

/// Gets the built-in rules that are on by default, each with its default
/// settings.
///
/// Returns `no_nested_case(max_depth: 1)`, `no_error_discard()` and
/// `no_module_prefix()`, in that order. `few_parameters` is not in the list,
/// because its number is the choice of each team.
///
/// ### Run the default rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{type Error}
/// import dream_quality.{
///   type Offense, type StandardsError, default_rules, run_rules_on_file,
/// }
/// import gleam/list
/// import gleam/result
///
/// /// Runs the default rules over one file and returns the rule of each
/// /// offense, in the order of the file.
/// pub fn get_rule_names_in_file(
///   path: String,
/// ) -> Result(List(String), Error(StandardsError)) {
///   use report <- result.map(run_rules_on_file(path, default_rules()))
///   list.map(report.offenses, get_rule)
/// }
///
/// fn get_rule(offense: Offense) -> String {
///   offense.rule
/// }
/// ```
pub fn default_rules() -> List(Rule) {
  [
    no_nested_case(max_depth: 1),
    no_error_discard(),
    no_module_prefix(),
  ]
}

/// Reads one file, parses it, and runs the rules over it.
///
/// Returns a `LintReport` with the source and the offenses, after the
/// `nolint` comments of the file are applied. Returns an `Error` with the
/// cause `FileUnreadable` when the file cannot be read, and with the cause
/// `SourceUnparseable` when it does not parse. The module name and the kind
/// come from the path, as `ModuleSnapshot` says.
///
/// ### Run the default rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{type Error}
/// import dream_quality.{
///   type Offense, type StandardsError, default_rules, run_rules_on_file,
/// }
/// import gleam/list
/// import gleam/result
///
/// /// Runs the default rules over one file and returns the rule of each
/// /// offense, in the order of the file.
/// pub fn get_rule_names_in_file(
///   path: String,
/// ) -> Result(List(String), Error(StandardsError)) {
///   use report <- result.map(run_rules_on_file(path, default_rules()))
///   list.map(report.offenses, get_rule)
/// }
///
/// fn get_rule(offense: Offense) -> String {
///   offense.rule
/// }
/// ```
pub fn run_rules_on_file(
  path: String,
  rules: List(Rule),
) -> Result(LintReport, DreamError(StandardsError)) {
  run_rules_on_file_at(path, path, rules)
}

/// Reads one file from `read_path`, and runs the rules as if the file were
/// at `snapshot_path`.
///
/// Returns a `LintReport`, the same as `run_rules_on_file`, with the errors
/// of `run_rules_on_file` for the file at `read_path`. The module name, the
/// kind and the path of each offense come from `snapshot_path`. The command
/// line uses it to read a file where the command names it, and to report it
/// at its path in the package.
///
/// ### Lint a copy of a file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/lint_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{type Error}
/// import dream_quality.{
///   type Offense, type StandardsError, default_rules, run_rules_on_file_at,
/// }
/// import gleam/list
/// import gleam/result
///
/// /// Lints a copy of a file, and reports each offense at the path of the
/// /// original.
/// pub fn get_offense_paths(
///   copy: String,
///   original: String,
/// ) -> Result(List(String), Error(StandardsError)) {
///   use report <- result.map(run_rules_on_file_at(
///     read_path: copy,
///     snapshot_path: original,
///     rules: default_rules(),
///   ))
///   list.map(report.offenses, get_path)
/// }
///
/// fn get_path(offense: Offense) -> String {
///   offense.path
/// }
/// ```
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

/// Reads and parses every file, then runs the rules over them.
///
/// Returns one `FileOutcome` for each file, in the order of the files. A
/// rule with the scope `EachFile` runs on each checked file that does not
/// skip it. A rule with the scope `AllFiles` runs once, over every file,
/// context files included, in the order of the files. Each checked file
/// reports the offenses of the rules that it does not skip, with its
/// `nolint` comments applied. A `nolint` comment can name any rule of the
/// run, so a comment for a rule that the file skips does nothing. A context
/// file reports no offense.
///
/// When a file cannot be read or parsed, its outcome is the error, and no
/// `AllFiles` check runs, because it would see only a part of the package.
/// The `EachFile` checks of the other files still run.
///
/// ### Lint a file with a context file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/lint_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileOutcome, CheckedFile, ContextFile, default_rules,
///   run_rules_on_package,
/// }
///
/// /// Lints one file. A rule with the scope `AllFiles` also sees a second
/// /// file, which reports nothing.
/// pub fn lint_with_context(
///   checked: String,
///   context: String,
/// ) -> List(FileOutcome) {
///   run_rules_on_package(
///     [
///       CheckedFile(read_path: checked, report_path: checked, skipped_rules: []),
///       ContextFile(read_path: context, report_path: context),
///     ],
///     default_rules(),
///   )
/// }
/// ```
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
///
/// Each directive holds the text `nolint:`. A source without it has no
/// directive, so the run skips the lexer for that file.
fn run_suppressions(
  source source: String,
  path path: String,
  offenses offenses: List(Offense),
  ran_rules ran_rules: List(Rule),
  known_names known_names: List(String),
) -> List(Offense) {
  case string.contains(source, "nolint:") {
    False -> offenses
    True ->
      apply_suppressions(
        source: source,
        path: path,
        offenses: offenses,
        ran_rules: ran_rules,
        known_names: known_names,
      )
  }
}

fn apply_suppressions(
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

/// Runs the built-in command: the default rules over the paths of the
/// command line.
///
/// Returns nothing. It prints the output and halts with the exit code of the
/// run: 0, 1 or 2. `gleam run -m dream_quality` runs it. The tests compile
/// the example below, but they do not call it, because it halts.
///
/// ### Run the built-in command from your own module <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/own_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality
///
/// /// A module of your own that runs the built-in command. It is the same as
/// /// `gleam run -m dream_quality`.
/// pub fn main() -> Nil {
///   dream_quality.main()
/// }
/// ```
@external(erlang, "dream_quality_main", "main")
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
