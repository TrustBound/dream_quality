//// The property bags of the SARIF log: what SARIF has no field for, so
//// that `report` can read the log again and show the same result.
////
//// - The bag of the run has the switches of the run, the notes, the
////   exceptions, the states of the files of the standards, and what the
////   baseline found: the problems that it recorded, the old problems, the
////   places that are gone and the lines that are old.
//// - The bag of a result has the column and the span of the problem as the
////   run counted them, because the SARIF column counts UTF-16 code units.
//// - The bag of a rule has the kinds of messages that it reads and the
////   steps of a reader.

import dream_quality.{
  type Exception, type MessageKind, type Problem, type SettingValue, BranchName,
  Commit, FixupCommit, IntValue, MergeCommit, PullRequest, TextsValue,
  get_setting_description, get_setting_name,
}

import dream_quality/result.{
  type DocumentState, type GonePlace, type RuleFacts, type RuleInput,
  type RuleNumbers, type RunResult, type ShownProblems, type StaleLines,
  type StartNumbers, AllModules, AllProblems, DocumentConflicted,
  DocumentCreated, DocumentKept, DocumentNotCompared, DocumentOutOfDate,
  DocumentTypesNotCompared, DocumentUnread, DocumentUpToDate, DocumentWritten,
  EachModule, FileCount, GoneFile, GoneItem, Messages, NewProblems,
  NoStartNumbers, NumbersAtStart, Reader, Repository, TextFiles, UnknownFiles,
  get_document_states, get_exceptions, get_fact_guidance, get_fact_input,
  get_fact_package, get_fact_part_guidances, get_fact_settings, get_gone_places,
  get_notes, get_off_rules, get_old_problems, get_package_folder, get_percent,
  get_recorded_problems, get_rule_numbers, get_rules_not_run, get_shown_problems,
  get_stale_lines, get_start_numbers, is_exceptions_listed, is_numbered,
  is_quiet, is_strict, is_timed, is_warn_failing,
}
import dream_quality/severity.{type Severity, Error, Off, Warn}
import gleam/json.{type Json, array, bool, int, object, string}
import gleam/list.{flatten}
import gleam/option.{type Option, None, Some}

/// The fields of the bag of the run, after its version.
pub fn create_run_fields(run: RunResult) -> List(#(String, Json)) {
  [
    #("warnFails", bool(is_warn_failing(run))),
    #("quiet", bool(is_quiet(run))),
    #("timed", bool(is_timed(run))),
    #("exceptionsListed", bool(is_exceptions_listed(run))),
    #("strict", bool(is_strict(run))),
    #("shownProblems", string(get_shown_word(get_shown_problems(run)))),
    #("packageFolder", string(get_package_folder(run))),
    #("numbers", array(get_rule_numbers(run), create_numbers_json)),
    #("numbered", bool(is_numbered(run))),
    #("start", create_start_json(get_start_numbers(run))),
    #("offRules", array(get_off_rules(run), string)),
    #("rulesNotRun", array(get_rules_not_run(run), string)),
    #("notes", array(get_notes(run), string)),
    #("exceptions", array(get_exceptions(run), create_exception_json)),
    #("documents", array(get_document_states(run), create_document_json)),
    #("recorded", array(get_recorded_problems(run), create_problem_json)),
    #("oldProblems", array(get_old_problems(run), create_problem_json)),
    #("gonePlaces", array(get_gone_places(run), create_gone_json)),
    #("staleLines", array(get_stale_lines(run), create_stale_json)),
  ]
}

/// The fields of the bag of a result: the line of code, and the column
/// and the span as the run counted them.
pub fn create_result_fields(problem: Problem) -> List(#(String, Json)) {
  [
    #("code", string(problem.code)),
    #("column", int(problem.column)),
    #("span", array([problem.span.start, problem.span.end], int)),
    ..create_problem_extras(problem)
  ]
}

/// The fields of the bag of a rule: its settings in their order, which a
/// JSON object does not keep, and the kinds of messages or the steps of a
/// reader.
pub fn create_rule_fields(facts: RuleFacts) -> List(#(String, Json)) {
  flatten([
    [#("settings", array(get_fact_settings(facts), create_setting_json))],
    create_check_fields(get_fact_input(facts)),
    get_optional_string("guidance", get_fact_guidance(facts)),
    create_part_guidance_fields(get_fact_part_guidances(facts)),
    get_optional_string("package", get_fact_package(facts)),
  ])
}

/// A problem with each of its fields, for the lists of the baseline and
/// the exceptions.
pub fn create_problem_json(problem: Problem) -> Json {
  object([
    #("path", string(problem.path)),
    #("rule", string(problem.rule)),
    #("severity", string(get_severity_name(problem.severity))),
    #("span", array([problem.span.start, problem.span.end], int)),
    #("line", int(problem.line)),
    #("column", int(problem.column)),
    #("message", string(problem.message)),
    #("code", string(problem.code)),
    ..create_problem_extras(problem)
  ])
}

/// The name of the severity of a problem in the bags. A rule that is off
/// finds no problem, so a problem is an error or a warning, as `level` of
/// SARIF also gives it.
pub fn get_severity_name(severity: Severity) -> String {
  case severity {
    Warn -> "warn"
    Error | Off -> "error"
  }
}

/// The name of a kind of message in the bags.
pub fn get_kind_name(kind: MessageKind) -> String {
  case kind {
    Commit -> "commit"
    MergeCommit -> "merge_commit"
    FixupCommit -> "fixup_commit"
    BranchName -> "branch_name"
    PullRequest -> "pull_request"
  }
}

/// The word of the choice of `set_shown_problems`: "new" or "all".
fn get_shown_word(shown: ShownProblems) -> String {
  case shown {
    NewProblems -> "new"
    AllProblems -> "all"
  }
}

/// The better text and the part of a problem, each only when it has one.
fn create_problem_extras(problem: Problem) -> List(#(String, Json)) {
  flatten([
    get_optional_string("suggestion", problem.suggestion),
    get_optional_string("part", problem.part),
  ])
}

fn get_optional_string(
  name: String,
  value: Option(String),
) -> List(#(String, Json)) {
  case value {
    Some(text) -> [#(name, string(text))]
    None -> []
  }
}

/// The guidance of each part of a rule, in its order, or no field when the
/// rule has none.
fn create_part_guidance_fields(
  guidances: List(#(String, String)),
) -> List(#(String, Json)) {
  case guidances {
    [] -> []
    _ -> [#("partGuidances", array(guidances, create_part_guidance_json))]
  }
}

fn create_part_guidance_json(guidance: #(String, String)) -> Json {
  object([#("part", string(guidance.0)), #("guidance", string(guidance.1))])
}

fn create_check_fields(input: RuleInput) -> List(#(String, Json)) {
  case input {
    Reader(steps:, good:, fix:) -> [
      #("reader", create_reader_json(steps, good:, fix:)),
    ]
    Messages(kinds:) -> [#("messageKinds", array(kinds, create_kind_json))]
    EachModule | AllModules | TextFiles(..) | Repository(..) -> []
  }
}

fn create_setting_json(value: SettingValue) -> Json {
  case value {
    IntValue(value: number, ..) ->
      object([
        #("name", string(get_setting_name(value))),
        #("description", string(get_setting_description(value))),
        #("int", int(number)),
      ])
    TextsValue(value: texts, ..) ->
      object([
        #("name", string(get_setting_name(value))),
        #("description", string(get_setting_description(value))),
        #("texts", array(texts, string)),
      ])
  }
}

fn create_kind_json(kind: MessageKind) -> Json {
  string(get_kind_name(kind))
}

fn create_reader_json(
  steps: List(String),
  good good: String,
  fix fix: String,
) -> Json {
  object([
    #("steps", array(steps, string)),
    #("good", string(good)),
    #("fix", string(fix)),
  ])
}

fn create_exception_json(exception: Exception) -> Json {
  object([
    #("problem", create_problem_json(exception.problem)),
    #("reason", string(exception.reason)),
  ])
}

fn create_document_json(state: DocumentState) -> Json {
  case state {
    DocumentWritten(path:) -> create_state_json("written", path:, more: [])
    DocumentCreated(path:) -> create_state_json("created", path:, more: [])
    DocumentUpToDate(path:) -> create_state_json("up_to_date", path:, more: [])
    DocumentKept(path:) -> create_state_json("kept", path:, more: [])
    DocumentOutOfDate(path:) ->
      create_state_json("out_of_date", path:, more: [])
    DocumentConflicted(path:, caused:) ->
      create_state_json("conflicted", path:, more: [#("caused", bool(caused))])
    DocumentNotCompared(path:, reason:) ->
      create_state_json("not_compared", path:, more: [
        #("reason", string(reason)),
      ])
    DocumentUnread(path:, problems:) ->
      create_state_json("unread", path:, more: [#("problems", int(problems))])
    DocumentTypesNotCompared(path:, reason:) ->
      create_state_json("types_not_compared", path:, more: [
        #("reason", string(reason)),
      ])
  }
}

fn create_state_json(
  state: String,
  path path: String,
  more more: List(#(String, Json)),
) -> Json {
  object([#("state", string(state)), #("path", string(path)), ..more])
}

fn create_gone_json(place: GonePlace) -> Json {
  case place {
    GoneFile(path:, lines:) ->
      object([#("path", string(path)), #("lines", int(lines))])
    GoneItem(path:, lines:, place:) ->
      object([
        #("path", string(path)),
        #("lines", int(lines)),
        #("place", string(place)),
      ])
  }
}

fn create_stale_json(stale: StaleLines) -> Json {
  object([
    #("path", string(stale.path)),
    #("place", string(stale.place)),
    #("rule", string(stale.rule)),
    #("lines", int(stale.lines)),
    #("caused", bool(stale.caused)),
  ])
}

/// The count and the percentage of one rule, as the history of the
/// numbers keeps them. A rule with no whole has no `clean`, `whole` or
/// `percent`.
fn create_numbers_json(numbers: RuleNumbers) -> Json {
  object([
    #("rule", string(numbers.rule)),
    #("problems", int(numbers.problems)),
    ..get_file_fields(numbers)
  ])
}

fn get_file_fields(numbers: RuleNumbers) -> List(#(String, Json)) {
  case numbers.files, get_percent(numbers) {
    FileCount(clean:, whole:), Some(percent) -> [
      #("clean", int(clean)),
      #("whole", int(whole)),
      #("percent", string(percent)),
    ]
    FileCount(clean:, whole:), None -> [
      #("clean", int(clean)),
      #("whole", int(whole)),
    ]
    UnknownFiles, _ -> []
  }
}

/// The numbers where the branch began, or the reason that the run has
/// none.
fn create_start_json(start: StartNumbers) -> Json {
  case start {
    NumbersAtStart(numbers) ->
      object([#("numbers", array(numbers, create_numbers_json))])
    NoStartNumbers(reason) -> object([#("reason", string(reason))])
  }
}
