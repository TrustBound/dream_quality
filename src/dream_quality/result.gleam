//// The result of a run, as one typed value. Each reporter is a function of
//// it, and the exit code is too: `get_exit_code` gives the number that the
//// command exits with.
////
//// ### Write a reporter of your own <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/count_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
////
//// ```gleam
//// import dream_quality/reporter.{type Reporter, create_reporter}
//// import dream_quality/result.{type RunResult, get_problems}
//// import gleam/int.{to_string}
//// import gleam/list.{length}
////
//// /// A reporter that prints only the number of problems, for a script that
//// /// counts them. `--reporter=count` chooses it.
//// pub fn count_reporter() -> Reporter {
////   create_reporter(name: "count", format: format_count)
//// }
////
//// fn format_count(run: RunResult) -> String {
////   run
////   |> get_problems
////   |> length
////   |> to_string
//// }
//// ```

import dream_quality.{
  type Exception, type MessageKind, type Problem, type ProblemFix, type Rule,
  type SettingChange, type SettingValue, AllFiles, EachFile, get_description,
  get_exclude, get_guidance, get_ignore_paths, get_include, get_input, get_link,
  get_message_kinds, get_name, get_part_guidances, get_reader_fix,
  get_reader_good, get_reader_steps, get_setting_values, get_severity,
  get_text_paths, get_why, is_reader_check, is_repository_check, is_text_check,
}
import dream_quality/severity.{type Severity, Warn}
import gleam/int.{to_string}
import gleam/list.{any, append, filter, flatten, length, map, sort, unique}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order, break_tie}
import gleam/string

/// A line and a column in a file, both counted from 1.
pub type Place {
  /// One place.
  Place(
    /// The line, counted from 1.
    line: Int,
    /// The column, counted in graphemes from 1.
    column: Int,
  )
}

/// Why a part of the run did not happen.
pub type Diagnostic {
  /// One diagnostic.
  Diagnostic(
    /// The path that the problem is at, or `""` for a problem of the
    /// standards or of the command line.
    path: String,
    /// The place in the file, when the problem has one.
    place: Option(Place),
    /// What went wrong, and what to do.
    message: String,
  )
}

/// A rule that ran, with the files that its check looked at and the time
/// that it took.
pub type RuleResult {
  /// One rule that ran.
  RuleResult(
    /// What the run knows about the rule, with the settings that the run
    /// gave it.
    facts: RuleFacts,
    /// The number of files, or of messages, that the check looked at.
    files: Int,
    /// The time that the check took, in microseconds.
    microseconds: Int,
  )
}

/// What a run knows about a rule: its name, its texts, its severity, what
/// its check reads, its files and its settings. It holds no check, so a
/// saved run gives the same facts back. Build it with `create_rule_facts`
/// or `get_rule_facts`, and read it with the `get_fact_` functions.
pub opaque type RuleFacts {
  RuleFacts(
    name: String,
    description: String,
    input: RuleInput,
    severity: Severity,
    why: Option(String),
    link: Option(String),
    include: List(String),
    exclude: List(String),
    settings: List(SettingValue),
    guidance: Option(String),
    part_guidances: List(#(String, String)),
    package: Option(String),
  )
}

/// What the check of a rule reads.
pub type RuleInput {
  /// The check reads each Gleam module of the package on its own.
  EachModule
  /// The check reads every Gleam module of the package at once.
  AllModules
  /// The check reads these text files, or each text file when the list is
  /// empty.
  TextFiles(paths: List(String))
  /// The check reads the messages of these kinds.
  Messages(kinds: List(MessageKind))
  /// A person checks the rule: the steps, what good looks like, and the
  /// fix.
  Reader(steps: List(String), good: String, fix: String)
  /// The check reads the files that Git holds for the package, and asks
  /// Git whether it ignores these paths.
  Repository(paths: List(String))
}

/// A rule of a rule package that the standards changed, with what changed.
pub type RuleChange {
  /// One changed rule.
  RuleChange(
    /// The name of the rule.
    rule: String,
    /// The name of the rule package that gave the rule.
    package: String,
    /// The parts that are not the same as in the package, in the order of
    /// `dream_quality.get_setting_changes`.
    changes: List(SettingChange),
  )
}

/// The state of a file of the standards after a full run, such as
/// `STANDARDS.md`, or of the folder of the baseline.
pub type DocumentState {
  /// The run wrote the file, because the rules changed its text.
  DocumentWritten(path: String)
  /// The run made the file or the folder of the baseline, because it was
  /// not there. A file can be outside the package, such as `../AGENTS.md`.
  DocumentCreated(path: String)
  /// The file already had the text of the rules, so the run did not
  /// touch it.
  DocumentUpToDate(path: String)
  /// The run did not change the folder of the baseline, because it found
  /// a problem that the baseline does not have.
  DocumentKept(path: String)
  /// `check` found that the file does not have the text of the rules. A
  /// full run writes it.
  DocumentOutOfDate(path: String)
  /// `check` found the conflict signs of Git, such as `<<<<<<<`, in this
  /// small file of the baseline. A full run reads both sides, and writes
  /// the file without them.
  DocumentConflicted(
    /// The path of the file.
    path: String,
    /// Whether the branch put the signs there. Then they fail the check.
    /// Signs that the file had where the branch began do not.
    caused: Bool,
  )
  /// A full run in a branch could not compare with the commit where the
  /// branch began, so each problem with no line fails, as on the base
  /// branch. It does not stop the run.
  DocumentNotCompared(
    /// The path of the folder of the baseline.
    path: String,
    /// Why the run could not compare, such as a package that is not in Git.
    reason: String,
  )
  /// The code at the commit where the branch began does not compile, so
  /// the rules that read types were not compared with it. Each of their
  /// problems that has its line counts as old. The other rules were
  /// compared. It does not stop the run.
  DocumentTypesNotCompared(
    /// The path of the folder of the baseline.
    path: String,
    /// Why, with the first line of the error of the compiler and its place.
    reason: String,
  )
  /// The run could not read the folder of the baseline, so it did not
  /// compare its problems with the baseline, and does not show them. The
  /// diagnostics of the run say why.
  DocumentUnread(
    /// The path of the folder.
    path: String,
    /// The number of problems that the run did not compare.
    problems: Int,
  )
}

/// A place where the baseline has more lines than problems, which `check`
/// found. The next full run removes the lines.
pub type StaleLines {
  /// The lines of one rule in one place.
  StaleLines(
    /// The path of the file, from the root of the package.
    path: String,
    /// The place, such as `fn load_cart`, `module` or `file`.
    place: String,
    /// The name of the rule.
    rule: String,
    /// The number of lines with no problem.
    lines: Int,
    /// Whether the branch made the lines old. Then they fail the check.
    caused: Bool,
  )
}

/// A place that the baseline has lines for, and that is gone now. When
/// it has a new name, `baseline rename` carries its lines.
pub type GonePlace {
  /// A file that is not there now.
  GoneFile(
    /// The path of the file, from the root of the package.
    path: String,
    /// The number of lines that the baseline has for the file.
    lines: Int,
  )
  /// A definition that its file does not have now.
  GoneItem(
    /// The path of the file, from the root of the package.
    path: String,
    /// The number of lines that the baseline has for the definition.
    lines: Int,
    /// The definition, such as `fn load_cart`.
    place: String,
  )
}

/// The count and the percentage of one rule in a run.
pub type RuleNumbers {
  /// The numbers of one rule. A file with an exception counts as a file
  /// with a problem, so that an exception does not make the number better.
  RuleNumbers(
    /// The name of the rule.
    rule: String,
    /// The problems of the rule: the problems that fail, the problems that
    /// the baseline has, and the old problems of `check`. Exceptions are not
    /// in this count.
    problems: Int,
    /// The files that the rule looked at, with the files that have none.
    files: FileCount,
  )
}

/// The numbers of each rule where the branch began, for the change that
/// a branch makes.
pub type StartNumbers {
  /// The numbers of each rule at the commit where the branch began. The
  /// run computed them with the same rules on the files of that commit.
  NumbersAtStart(numbers: List(RuleNumbers))
  /// The run has no numbers of the start of the branch, and says why,
  /// such as on the base branch or when the branch changes the rules.
  NoStartNumbers(reason: String)
}

/// The files that a rule looked at, for its percentage.
pub type FileCount {
  /// The files that the rule looked at, as `RuleResult` counts them, and
  /// the files of them that have no problem and no exception of the rule.
  FileCount(clean: Int, whole: Int)
  /// The rule reads no text, and gets only the paths of the package, such
  /// as a rule that names the files that must exist. The run does not know
  /// the paths that it names, so it gives no percentage.
  UnknownFiles
}

/// Which problems the report of a pull request shows.
pub type ShownProblems {
  /// Only the problems that this branch must answer for: the new ones and
  /// the worse ones. The summary counts the others. This is the default.
  NewProblems
  /// Also the problems that the baseline holds, and the old problems that
  /// have no line in the baseline. They do not fail the branch, and the
  /// report says so for each one.
  AllProblems
}

/// The result of one run.
pub opaque type RunResult {
  RunResult(
    rules: List(RuleResult),
    rule_changes: List(RuleChange),
    off_rules: List(String),
    rules_not_run: List(String),
    notes: List(String),
    problems: List(Problem),
    exceptions: List(Exception),
    diagnostics: List(Diagnostic),
    warn_fails: Bool,
    quiet: Bool,
    timed: Bool,
    exceptions_listed: Bool,
    settings_listed: Bool,
    documents: List(DocumentState),
    recorded: List(Problem),
    gone_places: List(GonePlace),
    old_problems: List(Problem),
    stale_lines: List(StaleLines),
    strict: Bool,
    package_folder: String,
    numbered: Bool,
    start_numbers: StartNumbers,
    fixes: List(ProblemFix),
    shown_problems: ShownProblems,
  )
}

/// Makes the result of a run from the rules that ran, the problems and the
/// diagnostics.
///
/// Returns a result with the problems in order of path, line, column,
/// message and rule, and the diagnostics in order of path and message. It
/// has no rule that is off, no rule that did not run and no exception, and
/// the run asked for none of `--quiet`, `--times` and `--exceptions`. A
/// warning does not fail it. Use it to test a reporter of your own.
///
/// ### Try a reporter on a result <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/try_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Problem}
/// import dream_quality/reporter.{format_result, get_name}
/// import dream_quality/result.{create_run_result, set_quiet}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/option.{None}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// Gives a reporter a result made by hand, as a test of the reporter does,
/// /// and returns the name of the reporter and its text.
/// pub fn try_count_reporter() -> #(String, String) {
///   let problem =
///     Problem(
///       suggestion: None,
///       part: None,
///       rule: "Lint.NoNestedCase",
///       severity: Error,
///       path: "src/grade.gleam",
///       span: Span(start: 60, end: 110),
///       line: 3,
///       column: 10,
///       message: "case nested inside case, factor it into a helper",
///       code: "    case score {",
///     )
///   let run =
///     create_run_result(rules: [], problems: [problem], diagnostics: [])
///     |> set_quiet(True)
///   let reporter = count_reporter()
///   #(get_name(reporter), format_result(reporter, run))
/// }
/// ```
pub fn create_run_result(
  rules rules: List(RuleResult),
  problems problems: List(Problem),
  diagnostics diagnostics: List(Diagnostic),
) -> RunResult {
  RunResult(
    rules: rules,
    rule_changes: [],
    off_rules: [],
    rules_not_run: [],
    notes: [],
    problems: sort(problems, compare_problems),
    exceptions: [],
    diagnostics: sort(diagnostics, compare_diagnostics),
    warn_fails: False,
    quiet: False,
    timed: False,
    exceptions_listed: False,
    settings_listed: False,
    documents: [],
    recorded: [],
    gone_places: [],
    old_problems: [],
    stale_lines: [],
    strict: False,
    package_folder: "",
    numbered: False,
    start_numbers: NoStartNumbers("this run made none"),
    fixes: [],
    shown_problems: NewProblems,
  )
}

/// Sets the fixes of the problems of the run. A reporter shows the fixes
/// of the problems that it shows, and leaves out the others, such as the
/// fixes of problems that the baseline records.
///
/// Returns the result with the fixes.
///
/// ### A run with a fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/fixed_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type ProblemFix, Edit, Fix, Problem, ProblemFix, Safe}
/// import dream_quality/result.{
///   type RunResult, create_run_result, get_fixes, set_fixes,
/// }
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/list.{map}
/// import gleam/option.{None}
///
/// /// A run with one problem and a safe fix of it, as a test of a reporter
/// /// makes it.
/// pub fn create_fixed_run() -> RunResult {
///   let problem =
///     Problem(
///       suggestion: None,
///       part: None,
///       rule: "Shop.NoFloatTotal",
///       severity: Error,
///       path: "src/cart.gleam",
///       span: Span(start: 31, end: 36),
///       line: 2,
///       column: 10,
///       message: "this total is a Float",
///       code: "  total: Float,",
///     )
///   let fix =
///     Fix(title: "Count cents", safety: Safe, edits: [
///       Edit(path: "src/cart.gleam", span: Span(start: 31, end: 36), text: "Int"),
///     ])
///   create_run_result(rules: [], problems: [problem], diagnostics: [])
///   |> set_fixes([ProblemFix(problem:, fix:)])
/// }
///
/// /// The title of each fix of the run.
/// pub fn get_fix_titles(run: RunResult) -> List(String) {
///   map(get_fixes(run), get_title)
/// }
///
/// fn get_title(fixed: ProblemFix) -> String {
///   fixed.fix.title
/// }
/// ```
pub fn set_fixes(run: RunResult, fixes: List(ProblemFix)) -> RunResult {
  RunResult(..run, fixes:)
}

/// Gets the fixes of the problems of the run, each with its problem.
///
/// Returns an empty list, unless `set_fixes` changed it. The command line
/// sets the fixes that the rules found.
///
/// ### A run with a fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/fixed_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type ProblemFix, Edit, Fix, Problem, ProblemFix, Safe}
/// import dream_quality/result.{
///   type RunResult, create_run_result, get_fixes, set_fixes,
/// }
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/list.{map}
/// import gleam/option.{None}
///
/// /// A run with one problem and a safe fix of it, as a test of a reporter
/// /// makes it.
/// pub fn create_fixed_run() -> RunResult {
///   let problem =
///     Problem(
///       suggestion: None,
///       part: None,
///       rule: "Shop.NoFloatTotal",
///       severity: Error,
///       path: "src/cart.gleam",
///       span: Span(start: 31, end: 36),
///       line: 2,
///       column: 10,
///       message: "this total is a Float",
///       code: "  total: Float,",
///     )
///   let fix =
///     Fix(title: "Count cents", safety: Safe, edits: [
///       Edit(path: "src/cart.gleam", span: Span(start: 31, end: 36), text: "Int"),
///     ])
///   create_run_result(rules: [], problems: [problem], diagnostics: [])
///   |> set_fixes([ProblemFix(problem:, fix:)])
/// }
///
/// /// The title of each fix of the run.
/// pub fn get_fix_titles(run: RunResult) -> List(String) {
///   map(get_fixes(run), get_title)
/// }
///
/// fn get_title(fixed: ProblemFix) -> String {
///   fixed.fix.title
/// }
/// ```
pub fn get_fixes(run: RunResult) -> List(ProblemFix) {
  run.fixes
}

/// Sets the exceptions of the run: the problems that a `nolint` comment
/// covers, each with its reason.
///
/// Returns the result with the exceptions in the order of their problems.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_exceptions(
  run: RunResult,
  exceptions: List(Exception),
) -> RunResult {
  RunResult(..run, exceptions: sort(exceptions, compare_exceptions))
}

/// Sets whether the run asked for the list of its exceptions, with
/// `--exceptions`.
///
/// Returns the result. A reporter lists each exception with its reason when
/// this is `True`, and gives only their count when it is `False`.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_exceptions_listed(run: RunResult, listed: Bool) -> RunResult {
  RunResult(..run, exceptions_listed: listed)
}

/// Gets the exceptions of the run.
///
/// Returns each problem that a `nolint` comment covers, with its reason, in
/// the order of the problems, or `[]`.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_exceptions(run: RunResult) -> List(Exception) {
  run.exceptions
}

/// Checks whether the run asked for the list of its exceptions.
///
/// Returns `True` after `--exceptions`.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn is_exceptions_listed(run: RunResult) -> Bool {
  run.exceptions_listed
}

/// Sets the names of the rules that are off in the standards.
///
/// Returns the result with these names. A rule that is off did not run.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_off_rules(run: RunResult, names: List(String)) -> RunResult {
  RunResult(..run, off_rules: names)
}

/// Sets the names of the rules that are on in the standards but did not
/// run, such as the rules that `--only` left out.
///
/// Returns the result with these names. A result with such a name is not
/// the result of the whole standards, and a reporter must say so.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_rules_not_run(run: RunResult, names: List(String)) -> RunResult {
  RunResult(..run, rules_not_run: names)
}

/// Sets the notes of a run: one sentence for each part that the run left
/// out, such as the rules of the branch name when Git checked out no
/// branch. A note does not change the exit code.
///
/// Returns the result with these notes. A reporter shows each note.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_notes(run: RunResult, notes: List(String)) -> RunResult {
  RunResult(..run, notes:)
}

/// Sets whether a warning fails the run.
///
/// Returns the result. With `True`, a problem at severity `Warn` gives exit
/// code 1.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_warn_fails(run: RunResult, warn_fails: Bool) -> RunResult {
  RunResult(..run, warn_fails: warn_fails)
}

/// Sets which problems the report of a pull request shows: `NewProblems`,
/// the default, or `AllProblems`.
///
/// Returns the result with the choice.
///
/// ### A run that shows each problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/shown_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, AllProblems, NewProblems, create_run_result,
///   get_shown_problems, set_shown_problems,
/// }
///
/// /// A run whose report shows each problem: also the problems that do not
/// /// fail the branch.
/// pub fn create_full_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_shown_problems(AllProblems)
/// }
///
/// /// "all problems" for `create_full_run()`, and "new problems" for a run
/// /// that kept the default.
/// pub fn describe_shown(run: RunResult) -> String {
///   case get_shown_problems(run) {
///     AllProblems -> "all problems"
///     NewProblems -> "new problems"
///   }
/// }
/// ```
pub fn set_shown_problems(run: RunResult, shown: ShownProblems) -> RunResult {
  RunResult(..run, shown_problems: shown)
}

/// Gets which problems the report of a pull request shows.
///
/// Returns `NewProblems`, unless `set_shown_problems` changed it.
///
/// ### A run that shows each problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/shown_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, AllProblems, NewProblems, create_run_result,
///   get_shown_problems, set_shown_problems,
/// }
///
/// /// A run whose report shows each problem: also the problems that do not
/// /// fail the branch.
/// pub fn create_full_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_shown_problems(AllProblems)
/// }
///
/// /// "all problems" for `create_full_run()`, and "new problems" for a run
/// /// that kept the default.
/// pub fn describe_shown(run: RunResult) -> String {
///   case get_shown_problems(run) {
///     AllProblems -> "all problems"
///     NewProblems -> "new problems"
///   }
/// }
/// ```
pub fn get_shown_problems(run: RunResult) -> ShownProblems {
  run.shown_problems
}

/// Tells whether a warning fails the run, as `warn_fails` asks.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn is_warn_failing(run: RunResult) -> Bool {
  run.warn_fails
}

/// Sets whether the run asked for less text, with `--quiet`.
///
/// Returns the result. A reporter that shows the why of a rule leaves it
/// out when this is `True`.
///
/// ### Try a reporter on a result <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/try_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Problem}
/// import dream_quality/reporter.{format_result, get_name}
/// import dream_quality/result.{create_run_result, set_quiet}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/option.{None}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// Gives a reporter a result made by hand, as a test of the reporter does,
/// /// and returns the name of the reporter and its text.
/// pub fn try_count_reporter() -> #(String, String) {
///   let problem =
///     Problem(
///       suggestion: None,
///       part: None,
///       rule: "Lint.NoNestedCase",
///       severity: Error,
///       path: "src/grade.gleam",
///       span: Span(start: 60, end: 110),
///       line: 3,
///       column: 10,
///       message: "case nested inside case, factor it into a helper",
///       code: "    case score {",
///     )
///   let run =
///     create_run_result(rules: [], problems: [problem], diagnostics: [])
///     |> set_quiet(True)
///   let reporter = count_reporter()
///   #(get_name(reporter), format_result(reporter, run))
/// }
/// ```
pub fn set_quiet(run: RunResult, quiet: Bool) -> RunResult {
  RunResult(..run, quiet: quiet)
}

/// Sets whether the run asked for the time of each rule, with `--times`.
///
/// Returns the result. A reporter shows the time of each rule when this is
/// `True`.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_timed(run: RunResult, timed: Bool) -> RunResult {
  RunResult(..run, timed: timed)
}

/// Gets the rules that ran, with their files and their times.
///
/// Returns the rules in the order of the standards. A run that stopped
/// before it read a file has none.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_rules(run: RunResult) -> List(RuleResult) {
  run.rules
}

/// Gets the names of the rules that are off in the standards.
///
/// Returns the names in the order of the standards.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_off_rules(run: RunResult) -> List(String) {
  run.off_rules
}

/// Gets the names of the rules that are on in the standards but did not
/// run, such as the rules that `--only` left out.
///
/// Returns the names in the order of the standards, or `[]` when each rule
/// that is on ran.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_rules_not_run(run: RunResult) -> List(String) {
  run.rules_not_run
}

/// Gets the notes of a run: one sentence for each part that the run left
/// out.
///
/// Returns the notes in the order of the run, or `[]` when the run left
/// out nothing.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_notes(run: RunResult) -> List(String) {
  run.notes
}

/// Gets the problems that the rules found.
///
/// Returns the problems in order of path, line, column, message and rule.
///
/// ### Write a reporter of your own <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/count_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{type Reporter, create_reporter}
/// import dream_quality/result.{type RunResult, get_problems}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
///
/// /// A reporter that prints only the number of problems, for a script that
/// /// counts them. `--reporter=count` chooses it.
/// pub fn count_reporter() -> Reporter {
///   create_reporter(name: "count", format: format_count)
/// }
///
/// fn format_count(run: RunResult) -> String {
///   run
///   |> get_problems
///   |> length
///   |> to_string
/// }
/// ```
pub fn get_problems(run: RunResult) -> List(Problem) {
  run.problems
}

/// Gets the diagnostics: why a part of the run did not happen.
///
/// Returns the diagnostics in order of path and message, or `[]` when the
/// whole run happened.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_diagnostics(run: RunResult) -> List(Diagnostic) {
  run.diagnostics
}

/// Gets the exit code of the run.
///
/// Returns 2 when the run has a diagnostic, because then a part of it did
/// not happen. Otherwise it returns 1 for a problem at severity `Error`, or
/// for a problem at severity `Warn` when a warning fails the run, and 0 for
/// the rest.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn get_exit_code(run: RunResult) -> Int {
  case run.diagnostics, is_failed_run(run) {
    [], True -> 1
    [], False -> 0
    _, _ -> 2
  }
}

/// Checks whether the run asked for less text, with `--quiet`.
///
/// Returns `False`, unless `set_quiet` changed it.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn is_quiet(run: RunResult) -> Bool {
  run.quiet
}

/// Checks whether the run asked for the time of each rule, with `--times`.
///
/// Returns `False`, unless `set_timed` changed it.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn is_timed(run: RunResult) -> Bool {
  run.timed
}

/// Sets whether the run asked for `--config`: the reporters show the
/// final settings of each rule that ran, and the rules that are off.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn set_settings_listed(run: RunResult, listed: Bool) -> RunResult {
  RunResult(..run, settings_listed: listed)
}

/// Checks whether the run asked for `--config`, so the reporters show the
/// final settings of each rule that ran.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn is_settings_listed(run: RunResult) -> Bool {
  run.settings_listed
}

/// Checks whether the run checked a file: whether a rule that ran looked at
/// one file or more. A run that stopped on a wrong argument or a problem of
/// the rules checked nothing, and so did a run whose every file failed to
/// parse. A reporter says that no count is known for such a run.
///
/// Returns `True` when a rule that ran has a file count above 0.
///
/// ### Describe a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Exception, Problem}
/// import dream_quality/result.{
///   type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
///   create_run_result, get_diagnostics, get_exceptions, get_exit_code,
///   get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
///   get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
///   is_settings_listed, is_timed, is_warn_failing, set_exceptions,
///   set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
///   set_settings_listed, set_timed, set_warn_fails,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// Makes a run that stopped on a file it could not parse, with one rule
/// /// that ran, one rule that is off, one rule that `--only` left out, one
/// /// note and one exception that `--exceptions` lists.
/// pub fn create_stopped_run() -> RunResult {
///   let ran =
///     RuleResult(
///       facts: get_rule_facts(no_nested_case(max_depth: 1)),
///       files: 4,
///       microseconds: 1200,
///     )
///   let broken =
///     Diagnostic(
///       path: "src/broken.gleam",
///       place: Some(Place(line: 1, column: 16)),
///       message: "could not parse: unexpected token \"{\"",
///     )
///   let kept =
///     Exception(
///       problem: Problem(
///         suggestion: None,
///         part: None,
///         rule: "Lint.NoNestedCase",
///         severity: Error,
///         path: "src/legacy.gleam",
///         span: Span(start: 70, end: 120),
///         line: 3,
///         column: 5,
///         message: "case nested inside case, factor it into a helper",
///         code: "    case b {",
///       ),
///       reason: "the old parser goes in the next release",
///     )
///   create_run_result(rules: [ran], problems: [], diagnostics: [broken])
///   |> set_exceptions([kept])
///   |> set_exceptions_listed(True)
///   |> set_off_rules(["Lint.NoErrorDiscard"])
///   |> set_rules_not_run(["Functions.FewParameters"])
///   |> set_notes([
///     "Git checked out no branch, so the rules of the branch name did not run.",
///   ])
///   |> set_warn_fails(True)
///   |> set_timed(True)
///   |> set_settings_listed(True)
/// }
///
/// /// Describes a run in one line, with every reader of a result.
/// pub fn describe_run(run: RunResult) -> String {
///   let ran = map(get_rules(run), get_rule_line)
///   join(
///     [
///       "ran " <> join(ran, ", "),
///       "off " <> join(get_off_rules(run), ", "),
///       "not run " <> join(get_rules_not_run(run), ", "),
///       to_string(length(get_notes(run))) <> " notes",
///       to_string(length(get_problems(run))) <> " problems",
///       to_string(length(get_diagnostics(run))) <> " diagnostics",
///       to_string(length(get_exceptions(run))) <> " exceptions",
///       "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
///       "quiet " <> bool_to_word(is_quiet(run)),
///       "timed " <> bool_to_word(is_timed(run)),
///       "settings listed " <> bool_to_word(is_settings_listed(run)),
///       "warn fails " <> bool_to_word(is_warn_failing(run)),
///       "checked " <> bool_to_word(is_checked(run)),
///       "exit code " <> to_string(get_exit_code(run)),
///     ],
///     "; ",
///   )
/// }
///
/// fn get_rule_line(ran: RuleResult) -> String {
///   get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
/// }
///
/// fn bool_to_word(value: Bool) -> String {
///   case value {
///     True -> "yes"
///     False -> "no"
///   }
/// }
/// ```
pub fn is_checked(run: RunResult) -> Bool {
  any(run.rules, has_files)
}

/// Sets the rules of rule packages that the standards changed.
///
/// Returns the result with these changes. The command sets them from the
/// rule packages of the standards. A rule that only became `Off` is not a
/// change here, because the result lists it with the rules that are off.
///
/// ### Describe what a team changed <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_changes.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{ValueChange}
/// import dream_quality/result.{
///   type RuleChange, type RunResult, RuleChange, create_run_result,
///   get_rule_changes, set_rule_changes,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
///
/// /// A run in which the team made a rule of a package a warning.
/// pub fn create_changed_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_rule_changes([
///     RuleChange(rule: "Lint.NoNestedCase", package: "shop_standards", changes: [
///       ValueChange(part: "severity", before: "error", after: "warn"),
///     ]),
///   ])
/// }
///
/// /// One line for each changed rule: "Lint.NoNestedCase of shop_standards,
/// /// 1 change".
/// pub fn describe_changes(run: RunResult) -> List(String) {
///   map(get_rule_changes(run), describe_change)
/// }
///
/// fn describe_change(change: RuleChange) -> String {
///   change.rule
///   <> " of "
///   <> change.package
///   <> ", "
///   <> to_string(length(change.changes))
///   <> " change"
/// }
/// ```
pub fn set_rule_changes(
  run: RunResult,
  changes: List(RuleChange),
) -> RunResult {
  RunResult(..run, rule_changes: changes)
}

/// Gets the rules of rule packages that the standards changed.
///
/// Returns the changes in the order of the rules, or `[]` when the team
/// changed no rule of a package.
///
/// ### Describe what a team changed <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_changes.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{ValueChange}
/// import dream_quality/result.{
///   type RuleChange, type RunResult, RuleChange, create_run_result,
///   get_rule_changes, set_rule_changes,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
///
/// /// A run in which the team made a rule of a package a warning.
/// pub fn create_changed_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_rule_changes([
///     RuleChange(rule: "Lint.NoNestedCase", package: "shop_standards", changes: [
///       ValueChange(part: "severity", before: "error", after: "warn"),
///     ]),
///   ])
/// }
///
/// /// One line for each changed rule: "Lint.NoNestedCase of shop_standards,
/// /// 1 change".
/// pub fn describe_changes(run: RunResult) -> List(String) {
///   map(get_rule_changes(run), describe_change)
/// }
///
/// fn describe_change(change: RuleChange) -> String {
///   change.rule
///   <> " of "
///   <> change.package
///   <> ", "
///   <> to_string(length(change.changes))
///   <> " change"
/// }
/// ```
pub fn get_rule_changes(run: RunResult) -> List(RuleChange) {
  run.rule_changes
}

/// Sets the state of each file of the standards that the run wrote or
/// compared.
///
/// Returns the result with the states in the order given. A full run of
/// the command line sets them. Use it to test a reporter of your own.
///
/// ### Say what a run wrote <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/document_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type DocumentState, type RunResult, DocumentConflicted, DocumentCreated,
///   DocumentKept, DocumentNotCompared, DocumentOutOfDate, DocumentTypesNotCompared,
///   DocumentUnread, DocumentUpToDate, DocumentWritten, create_run_result,
///   get_document_states, set_document_states,
/// }
/// import gleam/list.{map}
///
/// /// A run that wrote STANDARDS.md, and found AGENTS.md up to date.
/// pub fn create_written_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_document_states([
///     DocumentWritten(path: "STANDARDS.md"),
///     DocumentUpToDate(path: "AGENTS.md"),
///   ])
/// }
///
/// /// One line for each file of the standards: "STANDARDS.md was updated".
/// pub fn describe_documents(run: RunResult) -> List(String) {
///   map(get_document_states(run), describe_document)
/// }
///
/// fn describe_document(state: DocumentState) -> String {
///   case state {
///     DocumentWritten(path:) -> path <> " was updated"
///     DocumentCreated(path:) -> path <> " was written"
///     DocumentUpToDate(path:) -> path <> " is up to date"
///     DocumentKept(path:) -> path <> " was not written"
///     DocumentOutOfDate(path:) -> path <> " is out of date"
///     DocumentConflicted(path:, caused: _) -> path <> " has conflict signs"
///     DocumentNotCompared(path:, reason: _) -> path <> " was not compared"
///     DocumentTypesNotCompared(path:, reason: _) ->
///       path <> " was not compared for the rules that read types"
///     DocumentUnread(path:, problems: _) -> path <> " was not read"
///   }
/// }
/// ```
pub fn set_document_states(
  run: RunResult,
  states: List(DocumentState),
) -> RunResult {
  RunResult(..run, documents: states)
}

/// Gets the state of each file of the standards after the run.
///
/// Returns the states in the order of `set_document_states`, or `[]` for a
/// run that wrote and compared no file, such as a run with `--only`.
///
/// ### Say what a run wrote <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/document_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type DocumentState, type RunResult, DocumentConflicted, DocumentCreated,
///   DocumentKept, DocumentNotCompared, DocumentOutOfDate, DocumentTypesNotCompared,
///   DocumentUnread, DocumentUpToDate, DocumentWritten, create_run_result,
///   get_document_states, set_document_states,
/// }
/// import gleam/list.{map}
///
/// /// A run that wrote STANDARDS.md, and found AGENTS.md up to date.
/// pub fn create_written_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_document_states([
///     DocumentWritten(path: "STANDARDS.md"),
///     DocumentUpToDate(path: "AGENTS.md"),
///   ])
/// }
///
/// /// One line for each file of the standards: "STANDARDS.md was updated".
/// pub fn describe_documents(run: RunResult) -> List(String) {
///   map(get_document_states(run), describe_document)
/// }
///
/// fn describe_document(state: DocumentState) -> String {
///   case state {
///     DocumentWritten(path:) -> path <> " was updated"
///     DocumentCreated(path:) -> path <> " was written"
///     DocumentUpToDate(path:) -> path <> " is up to date"
///     DocumentKept(path:) -> path <> " was not written"
///     DocumentOutOfDate(path:) -> path <> " is out of date"
///     DocumentConflicted(path:, caused: _) -> path <> " has conflict signs"
///     DocumentNotCompared(path:, reason: _) -> path <> " was not compared"
///     DocumentTypesNotCompared(path:, reason: _) ->
///       path <> " was not compared for the rules that read types"
///     DocumentUnread(path:, problems: _) -> path <> " was not read"
///   }
/// }
/// ```
pub fn get_document_states(run: RunResult) -> List(DocumentState) {
  run.documents
}

/// Sets the problems that the baseline has. They do not fail the run, and
/// the reporters count them.
///
/// Returns the result with the problems in their order.
///
/// ### Describe the baseline of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/baseline_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type GonePlace, type RunResult, GoneFile, GoneItem, create_run_result,
///   get_gone_places, get_recorded_problems, set_gone_places, set_recorded_problems,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
///
/// /// A run with the problems that the baseline has, and two places of the
/// /// baseline that are gone.
/// pub fn create_recorded_run(recorded: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_recorded_problems(recorded)
///   |> set_gone_places([
///     GoneFile(path: "src/shop/old_cart.gleam", lines: 3),
///     GoneItem(path: "src/shop/cart.gleam", lines: 1, place: "fn load_cart"),
///   ])
/// }
///
/// /// "2 problems are in the baseline", for a team that shows the number.
/// pub fn describe_recorded(run: RunResult) -> String {
///   to_string(length(get_recorded_problems(run)))
///   <> " problems are in the baseline"
/// }
///
/// /// One line for each place that is gone, with the number of its lines.
/// pub fn describe_gone(run: RunResult) -> List(String) {
///   map(get_gone_places(run), describe_place)
/// }
///
/// fn describe_place(gone: GonePlace) -> String {
///   case gone {
///     GoneFile(path:, lines:) -> path <> ": " <> to_string(lines) <> " lines"
///     GoneItem(path:, lines:, place:) ->
///       path <> ":" <> place <> ": " <> to_string(lines) <> " lines"
///   }
/// }
/// ```
pub fn set_recorded_problems(
  run: RunResult,
  problems: List(Problem),
) -> RunResult {
  RunResult(..run, recorded: sort(problems, compare_problems))
}

/// Gets the problems that the baseline has.
///
/// Returns them by path, line and column, or `[]` for a run with no
/// baseline.
///
/// ### Describe the baseline of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/baseline_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type GonePlace, type RunResult, GoneFile, GoneItem, create_run_result,
///   get_gone_places, get_recorded_problems, set_gone_places, set_recorded_problems,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
///
/// /// A run with the problems that the baseline has, and two places of the
/// /// baseline that are gone.
/// pub fn create_recorded_run(recorded: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_recorded_problems(recorded)
///   |> set_gone_places([
///     GoneFile(path: "src/shop/old_cart.gleam", lines: 3),
///     GoneItem(path: "src/shop/cart.gleam", lines: 1, place: "fn load_cart"),
///   ])
/// }
///
/// /// "2 problems are in the baseline", for a team that shows the number.
/// pub fn describe_recorded(run: RunResult) -> String {
///   to_string(length(get_recorded_problems(run)))
///   <> " problems are in the baseline"
/// }
///
/// /// One line for each place that is gone, with the number of its lines.
/// pub fn describe_gone(run: RunResult) -> List(String) {
///   map(get_gone_places(run), describe_place)
/// }
///
/// fn describe_place(gone: GonePlace) -> String {
///   case gone {
///     GoneFile(path:, lines:) -> path <> ": " <> to_string(lines) <> " lines"
///     GoneItem(path:, lines:, place:) ->
///       path <> ":" <> place <> ": " <> to_string(lines) <> " lines"
///   }
/// }
/// ```
pub fn get_recorded_problems(run: RunResult) -> List(Problem) {
  run.recorded
}

/// Sets the places that the baseline has lines for, and that are gone.
///
/// Returns the result with the places in their order.
///
/// ### Describe the baseline of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/baseline_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type GonePlace, type RunResult, GoneFile, GoneItem, create_run_result,
///   get_gone_places, get_recorded_problems, set_gone_places, set_recorded_problems,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
///
/// /// A run with the problems that the baseline has, and two places of the
/// /// baseline that are gone.
/// pub fn create_recorded_run(recorded: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_recorded_problems(recorded)
///   |> set_gone_places([
///     GoneFile(path: "src/shop/old_cart.gleam", lines: 3),
///     GoneItem(path: "src/shop/cart.gleam", lines: 1, place: "fn load_cart"),
///   ])
/// }
///
/// /// "2 problems are in the baseline", for a team that shows the number.
/// pub fn describe_recorded(run: RunResult) -> String {
///   to_string(length(get_recorded_problems(run)))
///   <> " problems are in the baseline"
/// }
///
/// /// One line for each place that is gone, with the number of its lines.
/// pub fn describe_gone(run: RunResult) -> List(String) {
///   map(get_gone_places(run), describe_place)
/// }
///
/// fn describe_place(gone: GonePlace) -> String {
///   case gone {
///     GoneFile(path:, lines:) -> path <> ": " <> to_string(lines) <> " lines"
///     GoneItem(path:, lines:, place:) ->
///       path <> ":" <> place <> ": " <> to_string(lines) <> " lines"
///   }
/// }
/// ```
pub fn set_gone_places(run: RunResult, places: List(GonePlace)) -> RunResult {
  RunResult(..run, gone_places: places)
}

/// Gets the places that the baseline has lines for, and that are gone. A
/// run that left the baseline as it was gives them, so that a person can
/// carry the lines of a new name with `baseline rename`.
///
/// Returns the places in the order of `set_gone_places`, or `[]`.
///
/// ### Describe the baseline of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/baseline_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type GonePlace, type RunResult, GoneFile, GoneItem, create_run_result,
///   get_gone_places, get_recorded_problems, set_gone_places, set_recorded_problems,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length, map}
///
/// /// A run with the problems that the baseline has, and two places of the
/// /// baseline that are gone.
/// pub fn create_recorded_run(recorded: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_recorded_problems(recorded)
///   |> set_gone_places([
///     GoneFile(path: "src/shop/old_cart.gleam", lines: 3),
///     GoneItem(path: "src/shop/cart.gleam", lines: 1, place: "fn load_cart"),
///   ])
/// }
///
/// /// "2 problems are in the baseline", for a team that shows the number.
/// pub fn describe_recorded(run: RunResult) -> String {
///   to_string(length(get_recorded_problems(run)))
///   <> " problems are in the baseline"
/// }
///
/// /// One line for each place that is gone, with the number of its lines.
/// pub fn describe_gone(run: RunResult) -> List(String) {
///   map(get_gone_places(run), describe_place)
/// }
///
/// fn describe_place(gone: GonePlace) -> String {
///   case gone {
///     GoneFile(path:, lines:) -> path <> ": " <> to_string(lines) <> " lines"
///     GoneItem(path:, lines:, place:) ->
///       path <> ":" <> place <> ": " <> to_string(lines) <> " lines"
///   }
/// }
/// ```
pub fn get_gone_places(run: RunResult) -> List(GonePlace) {
  run.gone_places
}

/// Sets the problems that were there before the branch began, and that
/// the baseline has no line for. `check` shows them, and does not fail
/// for them.
///
/// ### Describe a check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type RunResult, type StaleLines, StaleLines, create_run_result,
///   get_old_problems, get_stale_lines, is_strict, set_old_problems,
///   set_stale_lines, set_strict,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{count, length}
///
/// /// A strict check with old problems, and lines that the branch made old.
/// pub fn create_checked_run(old: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_old_problems(old)
///   |> set_stale_lines([
///     StaleLines(
///       path: "src/shop/cart.gleam",
///       place: "fn load_cart",
///       rule: "Lint.NoNestedCase",
///       lines: 2,
///       caused: True,
///     ),
///   ])
///   |> set_strict(True)
/// }
///
/// /// "2 old problems, 1 place with old lines of this branch, strict"
/// pub fn describe_check(run: RunResult) -> String {
///   to_string(length(get_old_problems(run)))
///   <> " old problems, "
///   <> to_string(count(get_stale_lines(run), is_caused))
///   <> " place with old lines of this branch"
///   <> describe_strict(is_strict(run))
/// }
///
/// fn is_caused(stale: StaleLines) -> Bool {
///   stale.caused
/// }
///
/// fn describe_strict(strict: Bool) -> String {
///   case strict {
///     True -> ", strict"
///     False -> ""
///   }
/// }
/// ```
pub fn set_old_problems(run: RunResult, problems: List(Problem)) -> RunResult {
  RunResult(..run, old_problems: sort(problems, compare_problems))
}

/// Gets the problems that were there before the branch began, with no
/// line in the baseline.
///
/// Returns an empty list, unless `set_old_problems` changed it. Only
/// `check` in a branch finds them.
///
/// ### Describe a check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type RunResult, type StaleLines, StaleLines, create_run_result,
///   get_old_problems, get_stale_lines, is_strict, set_old_problems,
///   set_stale_lines, set_strict,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{count, length}
///
/// /// A strict check with old problems, and lines that the branch made old.
/// pub fn create_checked_run(old: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_old_problems(old)
///   |> set_stale_lines([
///     StaleLines(
///       path: "src/shop/cart.gleam",
///       place: "fn load_cart",
///       rule: "Lint.NoNestedCase",
///       lines: 2,
///       caused: True,
///     ),
///   ])
///   |> set_strict(True)
/// }
///
/// /// "2 old problems, 1 place with old lines of this branch, strict"
/// pub fn describe_check(run: RunResult) -> String {
///   to_string(length(get_old_problems(run)))
///   <> " old problems, "
///   <> to_string(count(get_stale_lines(run), is_caused))
///   <> " place with old lines of this branch"
///   <> describe_strict(is_strict(run))
/// }
///
/// fn is_caused(stale: StaleLines) -> Bool {
///   stale.caused
/// }
///
/// fn describe_strict(strict: Bool) -> String {
///   case strict {
///     True -> ", strict"
///     False -> ""
///   }
/// }
/// ```
pub fn get_old_problems(run: RunResult) -> List(Problem) {
  run.old_problems
}

/// Sets the places where the baseline has more lines than problems.
///
/// ### Describe a check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type RunResult, type StaleLines, StaleLines, create_run_result,
///   get_old_problems, get_stale_lines, is_strict, set_old_problems,
///   set_stale_lines, set_strict,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{count, length}
///
/// /// A strict check with old problems, and lines that the branch made old.
/// pub fn create_checked_run(old: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_old_problems(old)
///   |> set_stale_lines([
///     StaleLines(
///       path: "src/shop/cart.gleam",
///       place: "fn load_cart",
///       rule: "Lint.NoNestedCase",
///       lines: 2,
///       caused: True,
///     ),
///   ])
///   |> set_strict(True)
/// }
///
/// /// "2 old problems, 1 place with old lines of this branch, strict"
/// pub fn describe_check(run: RunResult) -> String {
///   to_string(length(get_old_problems(run)))
///   <> " old problems, "
///   <> to_string(count(get_stale_lines(run), is_caused))
///   <> " place with old lines of this branch"
///   <> describe_strict(is_strict(run))
/// }
///
/// fn is_caused(stale: StaleLines) -> Bool {
///   stale.caused
/// }
///
/// fn describe_strict(strict: Bool) -> String {
///   case strict {
///     True -> ", strict"
///     False -> ""
///   }
/// }
/// ```
pub fn set_stale_lines(run: RunResult, stale: List(StaleLines)) -> RunResult {
  RunResult(..run, stale_lines: stale)
}

/// Gets the places where the baseline has more lines than problems.
///
/// Returns an empty list, unless `set_stale_lines` changed it. Only `check`
/// finds them. Lines that the branch made old fail the check.
///
/// ### Describe a check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type RunResult, type StaleLines, StaleLines, create_run_result,
///   get_old_problems, get_stale_lines, is_strict, set_old_problems,
///   set_stale_lines, set_strict,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{count, length}
///
/// /// A strict check with old problems, and lines that the branch made old.
/// pub fn create_checked_run(old: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_old_problems(old)
///   |> set_stale_lines([
///     StaleLines(
///       path: "src/shop/cart.gleam",
///       place: "fn load_cart",
///       rule: "Lint.NoNestedCase",
///       lines: 2,
///       caused: True,
///     ),
///   ])
///   |> set_strict(True)
/// }
///
/// /// "2 old problems, 1 place with old lines of this branch, strict"
/// pub fn describe_check(run: RunResult) -> String {
///   to_string(length(get_old_problems(run)))
///   <> " old problems, "
///   <> to_string(count(get_stale_lines(run), is_caused))
///   <> " place with old lines of this branch"
///   <> describe_strict(is_strict(run))
/// }
///
/// fn is_caused(stale: StaleLines) -> Bool {
///   stale.caused
/// }
///
/// fn describe_strict(strict: Bool) -> String {
///   case strict {
///     True -> ", strict"
///     False -> ""
///   }
/// }
/// ```
pub fn get_stale_lines(run: RunResult) -> List(StaleLines) {
  run.stale_lines
}

/// Sets whether the check is strict, because the branch changes the rules.
///
/// ### Describe a check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type RunResult, type StaleLines, StaleLines, create_run_result,
///   get_old_problems, get_stale_lines, is_strict, set_old_problems,
///   set_stale_lines, set_strict,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{count, length}
///
/// /// A strict check with old problems, and lines that the branch made old.
/// pub fn create_checked_run(old: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_old_problems(old)
///   |> set_stale_lines([
///     StaleLines(
///       path: "src/shop/cart.gleam",
///       place: "fn load_cart",
///       rule: "Lint.NoNestedCase",
///       lines: 2,
///       caused: True,
///     ),
///   ])
///   |> set_strict(True)
/// }
///
/// /// "2 old problems, 1 place with old lines of this branch, strict"
/// pub fn describe_check(run: RunResult) -> String {
///   to_string(length(get_old_problems(run)))
///   <> " old problems, "
///   <> to_string(count(get_stale_lines(run), is_caused))
///   <> " place with old lines of this branch"
///   <> describe_strict(is_strict(run))
/// }
///
/// fn is_caused(stale: StaleLines) -> Bool {
///   stale.caused
/// }
///
/// fn describe_strict(strict: Bool) -> String {
///   case strict {
///     True -> ", strict"
///     False -> ""
///   }
/// }
/// ```
pub fn set_strict(run: RunResult, strict: Bool) -> RunResult {
  RunResult(..run, strict: strict)
}

/// Checks whether the check is strict, because the branch changes the
/// rules. Then each line of the baseline must have its problem, and the
/// files of the standards must be up to date.
///
/// Returns `False`, unless `set_strict` changed it.
///
/// ### Describe a check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_states.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/result.{
///   type RunResult, type StaleLines, StaleLines, create_run_result,
///   get_old_problems, get_stale_lines, is_strict, set_old_problems,
///   set_stale_lines, set_strict,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{count, length}
///
/// /// A strict check with old problems, and lines that the branch made old.
/// pub fn create_checked_run(old: List(Problem)) -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_old_problems(old)
///   |> set_stale_lines([
///     StaleLines(
///       path: "src/shop/cart.gleam",
///       place: "fn load_cart",
///       rule: "Lint.NoNestedCase",
///       lines: 2,
///       caused: True,
///     ),
///   ])
///   |> set_strict(True)
/// }
///
/// /// "2 old problems, 1 place with old lines of this branch, strict"
/// pub fn describe_check(run: RunResult) -> String {
///   to_string(length(get_old_problems(run)))
///   <> " old problems, "
///   <> to_string(count(get_stale_lines(run), is_caused))
///   <> " place with old lines of this branch"
///   <> describe_strict(is_strict(run))
/// }
///
/// fn is_caused(stale: StaleLines) -> Bool {
///   stale.caused
/// }
///
/// fn describe_strict(strict: Bool) -> String {
///   case strict {
///     True -> ", strict"
///     False -> ""
///   }
/// }
/// ```
pub fn is_strict(run: RunResult) -> Bool {
  run.strict
}

/// Gets the count and the percentage of each rule that ran, in the order
/// of the rules.
///
/// Returns one `RuleNumbers` for each rule of `get_rules`.
///
/// ### Describe the numbers <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_numbers.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type FileCount, type RuleNumbers, type RunResult, FileCount, UnknownFiles,
///   get_percent, get_rule_numbers,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// "Lint.NoNestedCase: 24 problems, 489 of 512 files have none, 95.5%"
/// pub fn describe_numbers(run: RunResult) -> String {
///   get_rule_numbers(run)
///   |> map(describe_rule_numbers)
///   |> join("\n")
/// }
///
/// fn describe_rule_numbers(numbers: RuleNumbers) -> String {
///   numbers.rule
///   <> ": "
///   <> to_string(numbers.problems)
///   <> " problems"
///   <> describe_files(numbers.files)
///   <> describe_percent(numbers)
/// }
///
/// fn describe_files(files: FileCount) -> String {
///   case files {
///     FileCount(clean:, whole:) ->
///       ", "
///       <> to_string(clean)
///       <> " of "
///       <> to_string(whole)
///       <> " files have none"
///     UnknownFiles -> ""
///   }
/// }
///
/// fn describe_percent(numbers: RuleNumbers) -> String {
///   case get_percent(numbers) {
///     Some(percent) -> ", " <> percent <> "%"
///     None -> ""
///   }
/// }
/// ```
pub fn get_rule_numbers(run: RunResult) -> List(RuleNumbers) {
  let problems = flatten([run.problems, run.recorded, run.old_problems])
  let exceptions = map(run.exceptions, get_exception_problem)
  map(run.rules, create_rule_numbers(_, problems:, exceptions:))
}

/// Sets whether the reporters show the numbers of each rule, as
/// `--numbers` asks.
///
/// ### Describe the numbers of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/start_numbers.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, FileCount, NoStartNumbers, NumbersAtStart, RuleNumbers,
///   create_run_result, get_start_numbers, is_numbered, set_numbered,
///   set_start_numbers,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length}
///
/// /// A run of `check --numbers` on a branch, with the numbers of one rule
/// /// where the branch began.
/// pub fn create_compared_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_numbered(True)
///   |> set_start_numbers(
///     NumbersAtStart([
///       RuleNumbers(
///         rule: "Lint.NoNestedCase",
///         problems: 27,
///         files: FileCount(clean: 486, whole: 512),
///       ),
///     ]),
///   )
/// }
///
/// /// "numbers shown, 1 rule compared"
/// pub fn describe_comparison(run: RunResult) -> String {
///   let shown = format_numbered(run)
///   case get_start_numbers(run) {
///     NumbersAtStart(numbers) ->
///       shown <> to_string(length(numbers)) <> " rule compared"
///     NoStartNumbers(reason) -> shown <> "no comparison: " <> reason
///   }
/// }
///
/// fn format_numbered(run: RunResult) -> String {
///   case is_numbered(run) {
///     True -> "numbers shown, "
///     False -> "numbers not shown, "
///   }
/// }
/// ```
pub fn set_numbered(run: RunResult, numbered: Bool) -> RunResult {
  RunResult(..run, numbered:)
}

/// Checks whether the reporters show the numbers of each rule.
///
/// Returns `True` for a run with `--numbers`.
///
/// ### Describe the numbers of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/start_numbers.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, FileCount, NoStartNumbers, NumbersAtStart, RuleNumbers,
///   create_run_result, get_start_numbers, is_numbered, set_numbered,
///   set_start_numbers,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length}
///
/// /// A run of `check --numbers` on a branch, with the numbers of one rule
/// /// where the branch began.
/// pub fn create_compared_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_numbered(True)
///   |> set_start_numbers(
///     NumbersAtStart([
///       RuleNumbers(
///         rule: "Lint.NoNestedCase",
///         problems: 27,
///         files: FileCount(clean: 486, whole: 512),
///       ),
///     ]),
///   )
/// }
///
/// /// "numbers shown, 1 rule compared"
/// pub fn describe_comparison(run: RunResult) -> String {
///   let shown = format_numbered(run)
///   case get_start_numbers(run) {
///     NumbersAtStart(numbers) ->
///       shown <> to_string(length(numbers)) <> " rule compared"
///     NoStartNumbers(reason) -> shown <> "no comparison: " <> reason
///   }
/// }
///
/// fn format_numbered(run: RunResult) -> String {
///   case is_numbered(run) {
///     True -> "numbers shown, "
///     False -> "numbers not shown, "
///   }
/// }
/// ```
pub fn is_numbered(run: RunResult) -> Bool {
  run.numbered
}

/// Sets the numbers of each rule where the branch began, or the reason
/// that the run has none.
///
/// ### Describe the numbers of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/start_numbers.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, FileCount, NoStartNumbers, NumbersAtStart, RuleNumbers,
///   create_run_result, get_start_numbers, is_numbered, set_numbered,
///   set_start_numbers,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length}
///
/// /// A run of `check --numbers` on a branch, with the numbers of one rule
/// /// where the branch began.
/// pub fn create_compared_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_numbered(True)
///   |> set_start_numbers(
///     NumbersAtStart([
///       RuleNumbers(
///         rule: "Lint.NoNestedCase",
///         problems: 27,
///         files: FileCount(clean: 486, whole: 512),
///       ),
///     ]),
///   )
/// }
///
/// /// "numbers shown, 1 rule compared"
/// pub fn describe_comparison(run: RunResult) -> String {
///   let shown = format_numbered(run)
///   case get_start_numbers(run) {
///     NumbersAtStart(numbers) ->
///       shown <> to_string(length(numbers)) <> " rule compared"
///     NoStartNumbers(reason) -> shown <> "no comparison: " <> reason
///   }
/// }
///
/// fn format_numbered(run: RunResult) -> String {
///   case is_numbered(run) {
///     True -> "numbers shown, "
///     False -> "numbers not shown, "
///   }
/// }
/// ```
pub fn set_start_numbers(run: RunResult, numbers: StartNumbers) -> RunResult {
  RunResult(..run, start_numbers: numbers)
}

/// Gets the numbers of each rule where the branch began.
///
/// Returns `NoStartNumbers` with the reason, unless `check` or a full run
/// in a branch computed them, or `set_start_numbers` set them.
///
/// ### Describe the numbers of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/start_numbers.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, FileCount, NoStartNumbers, NumbersAtStart, RuleNumbers,
///   create_run_result, get_start_numbers, is_numbered, set_numbered,
///   set_start_numbers,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{length}
///
/// /// A run of `check --numbers` on a branch, with the numbers of one rule
/// /// where the branch began.
/// pub fn create_compared_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_numbered(True)
///   |> set_start_numbers(
///     NumbersAtStart([
///       RuleNumbers(
///         rule: "Lint.NoNestedCase",
///         problems: 27,
///         files: FileCount(clean: 486, whole: 512),
///       ),
///     ]),
///   )
/// }
///
/// /// "numbers shown, 1 rule compared"
/// pub fn describe_comparison(run: RunResult) -> String {
///   let shown = format_numbered(run)
///   case get_start_numbers(run) {
///     NumbersAtStart(numbers) ->
///       shown <> to_string(length(numbers)) <> " rule compared"
///     NoStartNumbers(reason) -> shown <> "no comparison: " <> reason
///   }
/// }
///
/// fn format_numbered(run: RunResult) -> String {
///   case is_numbered(run) {
///     True -> "numbers shown, "
///     False -> "numbers not shown, "
///   }
/// }
/// ```
pub fn get_start_numbers(run: RunResult) -> StartNumbers {
  run.start_numbers
}

/// Sets the folder of the package in its Git repository, such as `shop/`,
/// or an empty text for a package at the root. The run sets it for the
/// `sarif` and `github` reporters and for `--save-result`, which give
/// paths from the root of the repository.
///
/// ### Give a path from the root of the repository <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/package_folder.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, create_run_result, get_package_folder, set_package_folder,
/// }
///
/// /// The run of a package in the folder `shop/` of its repository.
/// pub fn create_shop_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_package_folder("shop/")
/// }
///
/// /// The path of a file of the package from the root of the repository, as
/// /// GitHub needs it: "shop/src/cart.gleam"
/// pub fn get_repository_path(run: RunResult, path: String) -> String {
///   get_package_folder(run) <> path
/// }
/// ```
pub fn set_package_folder(run: RunResult, folder: String) -> RunResult {
  RunResult(..run, package_folder: folder)
}

/// Gets the folder of the package in its Git repository.
///
/// Returns a folder that ends with `/`, such as `shop/`, or an empty text
/// for a package at the root or out of a repository.
///
/// ### Give a path from the root of the repository <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/package_folder.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RunResult, create_run_result, get_package_folder, set_package_folder,
/// }
///
/// /// The run of a package in the folder `shop/` of its repository.
/// pub fn create_shop_run() -> RunResult {
///   create_run_result(rules: [], problems: [], diagnostics: [])
///   |> set_package_folder("shop/")
/// }
///
/// /// The path of a file of the package from the root of the repository, as
/// /// GitHub needs it: "shop/src/cart.gleam"
/// pub fn get_repository_path(run: RunResult, path: String) -> String {
///   get_package_folder(run) <> path
/// }
/// ```
pub fn get_package_folder(run: RunResult) -> String {
  run.package_folder
}

/// Gets the percentage of the files with no problem, rounded down to one
/// decimal, such as `95.5`, or `100` when no file has a problem. 661 of
/// 662 files is `99.8`, and never `100`.
///
/// Returns `None` when the rule looked at no file, or when the run does
/// not know the files of the rule.
///
/// ### Describe the numbers <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_numbers.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type FileCount, type RuleNumbers, type RunResult, FileCount, UnknownFiles,
///   get_percent, get_rule_numbers,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{map}
/// import gleam/option.{None, Some}
/// import gleam/string.{join}
///
/// /// "Lint.NoNestedCase: 24 problems, 489 of 512 files have none, 95.5%"
/// pub fn describe_numbers(run: RunResult) -> String {
///   get_rule_numbers(run)
///   |> map(describe_rule_numbers)
///   |> join("\n")
/// }
///
/// fn describe_rule_numbers(numbers: RuleNumbers) -> String {
///   numbers.rule
///   <> ": "
///   <> to_string(numbers.problems)
///   <> " problems"
///   <> describe_files(numbers.files)
///   <> describe_percent(numbers)
/// }
///
/// fn describe_files(files: FileCount) -> String {
///   case files {
///     FileCount(clean:, whole:) ->
///       ", "
///       <> to_string(clean)
///       <> " of "
///       <> to_string(whole)
///       <> " files have none"
///     UnknownFiles -> ""
///   }
/// }
///
/// fn describe_percent(numbers: RuleNumbers) -> String {
///   case get_percent(numbers) {
///     Some(percent) -> ", " <> percent <> "%"
///     None -> ""
///   }
/// }
/// ```
pub fn get_percent(numbers: RuleNumbers) -> Option(String) {
  case numbers.files {
    UnknownFiles | FileCount(whole: 0, ..) -> None
    FileCount(clean:, whole:) if clean == whole -> Some("100")
    FileCount(clean:, whole:) -> Some(format_tenths(clean * 1000 / whole))
  }
}

/// Creates the facts of a rule from its name, its short description and
/// what its check reads. The rule is an error, with no reason, no link, no
/// file patterns and no settings, until the pipe steps set them.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn create_rule_facts(
  name name: String,
  description description: String,
  input input: RuleInput,
) -> RuleFacts {
  RuleFacts(
    name:,
    description:,
    input:,
    severity: severity.Error,
    why: None,
    link: None,
    include: [],
    exclude: [],
    settings: [],
    guidance: None,
    part_guidances: [],
    package: None,
  )
}

/// Gets the facts of a rule: what a run keeps of it.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_rule_facts(rule: Rule) -> RuleFacts {
  RuleFacts(
    name: get_name(rule),
    description: get_description(rule),
    input: get_rule_input(rule),
    severity: get_severity(rule),
    why: get_why(rule),
    link: get_link(rule),
    include: get_include(rule),
    exclude: get_exclude(rule),
    settings: get_setting_values(rule),
    guidance: get_guidance(rule),
    part_guidances: get_part_guidances(rule),
    package: None,
  )
}

/// Sets the severity of the rule.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_severity(facts: RuleFacts, severity: Severity) -> RuleFacts {
  RuleFacts(..facts, severity:)
}

/// Sets the reason that the rule exists.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_why(facts: RuleFacts, why: String) -> RuleFacts {
  RuleFacts(..facts, why: Some(why))
}

/// Sets the address of the page that explains the rule.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_link(facts: RuleFacts, link: String) -> RuleFacts {
  RuleFacts(..facts, link: Some(link))
}

/// Sets the file patterns that the rule reads.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_include(facts: RuleFacts, include: List(String)) -> RuleFacts {
  RuleFacts(..facts, include:)
}

/// Sets the file patterns that the rule leaves out.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_exclude(facts: RuleFacts, exclude: List(String)) -> RuleFacts {
  RuleFacts(..facts, exclude:)
}

/// Sets the settings of the rule, with their values in the run.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_settings(
  facts: RuleFacts,
  settings: List(SettingValue),
) -> RuleFacts {
  RuleFacts(..facts, settings:)
}

/// Gets the name of the rule, such as `Lint.NoNestedCase`.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_name(facts: RuleFacts) -> String {
  facts.name
}

/// Gets the short description of the rule.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_description(facts: RuleFacts) -> String {
  facts.description
}

/// Gets what the check of the rule reads.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_input(facts: RuleFacts) -> RuleInput {
  facts.input
}

/// Gets the severity of the rule in the run.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_severity(facts: RuleFacts) -> Severity {
  facts.severity
}

/// Gets the reason that the rule exists, or `None` when it gives none.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_why(facts: RuleFacts) -> Option(String) {
  facts.why
}

/// Gets the address of the page that explains the rule, or `None`.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_link(facts: RuleFacts) -> Option(String) {
  facts.link
}

/// Gets the file patterns that the rule reads, or `[]` for each file.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_include(facts: RuleFacts) -> List(String) {
  facts.include
}

/// Gets the file patterns that the rule leaves out, or `[]`.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_exclude(facts: RuleFacts) -> List(String) {
  facts.exclude
}

/// Gets the settings of the rule, with their values in the run.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_settings(facts: RuleFacts) -> List(SettingValue) {
  facts.settings
}

/// Sets the guidance of the team for the rule: what the team does about
/// a problem of it, which the reporters print below the problems.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_guidance(facts: RuleFacts, guidance: String) -> RuleFacts {
  RuleFacts(..facts, guidance: Some(guidance))
}

/// Sets the guidance of the team for each part of the rule, such as a
/// heading of `Git.CommitSections`: the part, then its guidance.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn set_fact_part_guidances(
  facts: RuleFacts,
  guidances: List(#(String, String)),
) -> RuleFacts {
  RuleFacts(..facts, part_guidances: guidances)
}

/// Gets the guidance of the team for the rule, or `None`.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_guidance(facts: RuleFacts) -> Option(String) {
  facts.guidance
}

/// Gets the guidance of the team for each part of the rule: the part,
/// then its guidance.
///
/// ### Describe the facts of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_facts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
///   Repository, TextFiles, create_rule_facts, get_fact_description,
///   get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
///   get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
///   get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
///   set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
///   set_fact_settings, set_fact_severity, set_fact_why,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/severity.{type Severity, Error, Off, Warn}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
/// import gleam/option.{unwrap}
/// import gleam/string.{join}
///
/// /// Builds the facts of a rule that a saved run names, as `report` does,
/// /// with the settings of a real rule.
/// pub fn create_saved_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Team.ShortNames",
///     description: "Names have at most 20 letters.",
///     input: TextFiles(paths: ["README.md"]),
///   )
///   |> set_fact_severity(Warn)
///   |> set_fact_why("A short name fits on one line.")
///   |> set_fact_link("https://example.com/short-names")
///   |> set_fact_include(["src/**"])
///   |> set_fact_exclude(["src/generated/**"])
///   |> set_fact_guidance("Name the thing, not its type.")
///   |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
///   |> set_fact_settings(
///     get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
///   )
/// }
///
/// /// Describes the facts of a rule in one line, with every reader.
/// pub fn describe_facts(facts: RuleFacts) -> String {
///   join(
///     [
///       get_fact_name(facts),
///       get_fact_description(facts),
///       describe_input(get_fact_input(facts)),
///       describe_severity(get_fact_severity(facts)),
///       unwrap(get_fact_why(facts), "no reason"),
///       unwrap(get_fact_link(facts), "no link"),
///       "include " <> join(get_fact_include(facts), " "),
///       "exclude " <> join(get_fact_exclude(facts), " "),
///       unwrap(get_fact_guidance(facts), "no guidance"),
///       to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
///       to_string(length(get_fact_settings(facts))) <> " settings",
///     ],
///     "; ",
///   )
/// }
///
/// fn describe_input(input: RuleInput) -> String {
///   case input {
///     EachModule -> "each module"
///     AllModules -> "all modules"
///     TextFiles(paths:) -> "texts " <> join(paths, " ")
///     Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
///     Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
///     Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
///   }
/// }
///
/// fn describe_severity(severity: Severity) -> String {
///   case severity {
///     Error -> "error"
///     Warn -> "warn"
///     Off -> "off"
///   }
/// }
/// ```
pub fn get_fact_part_guidances(facts: RuleFacts) -> List(#(String, String)) {
  facts.part_guidances
}

/// Sets the name of the rule package that gave the rule. A run sets it for
/// each rule of a package, also one that the team changed.
///
/// Returns the facts with the package.
///
/// ### The package of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, EachModule, create_rule_facts, get_fact_package,
///   set_fact_package,
/// }
/// import gleam/option.{type Option}
///
/// /// The facts of a rule that the rule package shop_standards gave.
/// pub fn create_package_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Shop.NoFloatTotal",
///     description: "A total is never a Float.",
///     input: EachModule,
///   )
///   |> set_fact_package("shop_standards")
/// }
///
/// /// Some("shop_standards") for `create_package_facts()`, and None for the
/// /// facts of a rule that the team wrote.
/// pub fn get_package(facts: RuleFacts) -> Option(String) {
///   get_fact_package(facts)
/// }
/// ```
pub fn set_fact_package(facts: RuleFacts, package: String) -> RuleFacts {
  RuleFacts(..facts, package: Some(package))
}

/// Gets the name of the rule package that gave the rule.
///
/// Returns `None` for a rule that the team wrote, unless
/// `set_fact_package` changed it.
///
/// ### The package of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{
///   type RuleFacts, EachModule, create_rule_facts, get_fact_package,
///   set_fact_package,
/// }
/// import gleam/option.{type Option}
///
/// /// The facts of a rule that the rule package shop_standards gave.
/// pub fn create_package_facts() -> RuleFacts {
///   create_rule_facts(
///     name: "Shop.NoFloatTotal",
///     description: "A total is never a Float.",
///     input: EachModule,
///   )
///   |> set_fact_package("shop_standards")
/// }
///
/// /// Some("shop_standards") for `create_package_facts()`, and None for the
/// /// facts of a rule that the team wrote.
/// pub fn get_package(facts: RuleFacts) -> Option(String) {
///   get_fact_package(facts)
/// }
/// ```
pub fn get_fact_package(facts: RuleFacts) -> Option(String) {
  facts.package
}

fn get_rule_input(rule: Rule) -> RuleInput {
  case is_repository_check(rule) {
    True -> Repository(paths: get_ignore_paths(rule))
    False -> get_other_input(rule)
  }
}

fn get_other_input(rule: Rule) -> RuleInput {
  case is_reader_check(rule), is_text_check(rule), get_message_kinds(rule) {
    True, _, _ ->
      Reader(
        steps: get_reader_steps(rule),
        good: get_reader_good(rule),
        fix: get_reader_fix(rule),
      )
    False, True, _ -> TextFiles(paths: get_text_paths(rule))
    False, False, [] -> get_module_input(rule)
    False, False, kinds -> Messages(kinds:)
  }
}

fn get_module_input(rule: Rule) -> RuleInput {
  case get_input(rule) {
    EachFile -> EachModule
    AllFiles -> AllModules
  }
}

fn compare_exceptions(a: Exception, b: Exception) -> Order {
  compare_problems(a.problem, b.problem)
  |> break_tie(string.compare(a.reason, b.reason))
}

/// Problems sort by path, then line, then column, then message, then rule,
/// so each run gives the same order.
fn compare_problems(a: Problem, b: Problem) -> Order {
  string.compare(a.path, b.path)
  |> break_tie(int.compare(a.line, b.line))
  |> break_tie(int.compare(a.column, b.column))
  |> break_tie(string.compare(a.message, b.message))
  |> break_tie(string.compare(a.rule, b.rule))
}

/// Diagnostics sort by path, then by message.
fn compare_diagnostics(a: Diagnostic, b: Diagnostic) -> Order {
  string.compare(a.path, b.path)
  |> break_tie(string.compare(a.message, b.message))
}

/// A run fails for a problem, for lines of the baseline that the branch
/// made old, and in a strict check for a file of the standards that is out
/// of date.
fn is_failed_run(run: RunResult) -> Bool {
  any(run.problems, is_failing(_, run.warn_fails)) || is_failed_check(run)
}

/// `check` fails for lines that the branch made old, for a small file of
/// the baseline with conflict signs, and in a strict check for a file of
/// the standards that is out of date.
fn is_failed_check(run: RunResult) -> Bool {
  any(run.stale_lines, is_caused) || is_failed_document(run)
}

fn is_failed_document(run: RunResult) -> Bool {
  any(run.documents, is_conflicted) || is_failed_strict_check(run)
}

fn is_conflicted(state: DocumentState) -> Bool {
  case state {
    DocumentConflicted(path: _, caused:) -> caused
    _ -> False
  }
}

fn is_failed_strict_check(run: RunResult) -> Bool {
  run.strict && any(run.documents, is_out_of_date)
}

fn is_caused(stale: StaleLines) -> Bool {
  stale.caused
}

fn is_out_of_date(state: DocumentState) -> Bool {
  case state {
    DocumentOutOfDate(..) -> True
    _ -> False
  }
}

fn is_failing(problem: Problem, warn_fails: Bool) -> Bool {
  problem.severity == severity.Error || is_failing_warning(problem, warn_fails)
}

fn is_failing_warning(problem: Problem, warn_fails: Bool) -> Bool {
  warn_fails && problem.severity == Warn
}

fn has_files(ran: RuleResult) -> Bool {
  ran.files > 0
}

fn create_rule_numbers(
  ran: RuleResult,
  problems problems: List(Problem),
  exceptions exceptions: List(Problem),
) -> RuleNumbers {
  let name = ran.facts.name
  let own = filter(problems, is_of_rule(_, name))
  let paths =
    append(own, filter(exceptions, is_of_rule(_, name)))
    |> map(get_problem_path)
    |> unique
  RuleNumbers(
    rule: name,
    problems: length(own),
    files: count_files(ran, length(paths)),
  )
}

/// The files of a rule with this many files with a problem or an
/// exception.
fn count_files(ran: RuleResult, unclean: Int) -> FileCount {
  case ran.facts.input {
    TextFiles(paths: []) -> UnknownFiles
    _ -> FileCount(clean: ran.files - unclean, whole: ran.files)
  }
}

fn is_of_rule(problem: Problem, name: String) -> Bool {
  problem.rule == name
}

fn get_problem_path(problem: Problem) -> String {
  problem.path
}

fn get_exception_problem(exception: Exception) -> Problem {
  exception.problem
}

/// `955` as `95.5`.
fn format_tenths(tenths: Int) -> String {
  to_string(tenths / 10) <> "." <> to_string(tenths % 10)
}
