//// Reads a SARIF log that the `sarif` reporter wrote, for `report`. It
//// gives back the result of the run, so each reporter shows what it
//// showed in the run, and it runs no rule and reads no source file.
////
//// The log must be of this tool, with property bags of this version: the
//// reader does not guess the meaning of another shape.

import dream_quality.{
  type Edit, type Exception, type Fix, type MessageKind, type Problem,
  type ProblemFix, type Safety, type SettingChange, type SettingValue,
  BranchName, Commit, Edit, Exception, Fix, FixupCommit, IntValue, MergeCommit,
  OtherChange, Problem, ProblemFix, PullRequest, Safe, Suggestion, TextsValue,
  Unsafe, ValueChange, create_int_setting, create_texts_setting,
}
import dream_quality/internal/report/history.{create_files}

import dream_quality/internal/report/sarif.{properties_version}
import dream_quality/result.{
  type Diagnostic, type DocumentState, type GonePlace, type Place,
  type RuleChange, type RuleFacts, type RuleInput, type RuleNumbers,
  type RuleResult, type RunResult, type ShownProblems, type StaleLines,
  type StartNumbers, AllModules, AllProblems, Diagnostic, DocumentConflicted,
  DocumentCreated, DocumentKept, DocumentNotCompared, DocumentOutOfDate,
  DocumentTypesNotCompared, DocumentUnread, DocumentUpToDate, DocumentWritten,
  EachModule, GoneFile, GoneItem, Messages, NewProblems, NoStartNumbers,
  NumbersAtStart, Place, Reader, Repository, RuleChange, RuleNumbers, RuleResult,
  StaleLines, TextFiles, create_rule_facts, create_run_result,
  set_document_states, set_exceptions, set_exceptions_listed, set_fact_exclude,
  set_fact_guidance, set_fact_include, set_fact_link, set_fact_package,
  set_fact_part_guidances, set_fact_settings, set_fact_severity, set_fact_why,
  set_fixes, set_gone_places, set_notes, set_numbered, set_off_rules,
  set_old_problems, set_package_folder, set_quiet, set_recorded_problems,
  set_rule_changes, set_rules_not_run, set_shown_problems, set_stale_lines,
  set_start_numbers, set_strict, set_timed, set_warn_fails,
}
import dream_quality/severity.{type Severity, Warn}
import glance.{type Span, Span}
import gleam/dynamic/decode.{
  type Decoder, at, bool, failure, field, int, list, one_of, optional_field,
  optionally_at, string, subfield, success, then,
}
import gleam/int.{to_string}
import gleam/json.{type DecodeError, UnableToDecode, parse}
import gleam/list.{contains, flat_map, flatten, map}
import gleam/option.{type Option, None, Some, values}
import gleam/result.{map_error, try} as _
import gleam/string.{drop_start, length, replace, split, starts_with}
import gleam/uri.{percent_decode}

/// A failure to read a saved report.
pub type SarifReadError {
  /// The log could not be decoded.
  LogDecodeFailed(cause: DecodeError)
  /// A different tool wrote the log.
  WrongLogTool(tool: String)
  /// The log uses a different version of the property bags.
  WrongLogVersion(version: Int)
}

/// The parts of the log that are not in the result of the run: the name
/// of the tool and the version of its bags, checked before the rest.
type LogHeader {
  LogHeader(tool: String, version: Int)
}

/// The switches of the run, from the bag of the run.
type Switches {
  Switches(
    warn_fails: Bool,
    quiet: Bool,
    timed: Bool,
    exceptions_listed: Bool,
    strict: Bool,
  )
}

/// What the bag of the run holds, after the switches.
type RunBag {
  RunBag(
    switches: Switches,
    off_rules: List(String),
    rules_not_run: List(String),
    notes: List(String),
    exceptions: List(Exception),
    documents: List(DocumentState),
    recorded: List(Problem),
    old_problems: List(Problem),
    gone_places: List(GonePlace),
    stale_lines: List(StaleLines),
    rule_changes: List(RuleChange),
    shown: ShownProblems,
    numbered: Bool,
    start: StartNumbers,
  )
}

/// Describe a log failure at the report command.
pub fn format_sarif_read_error(error: SarifReadError) -> String {
  case error {
    LogDecodeFailed(cause:) -> format_decode_error(cause)
    WrongLogTool(tool:) ->
      "the file is a SARIF log of " <> tool <> ", not of dream_quality"
    WrongLogVersion(version:) ->
      "the file has the bags of version "
      <> to_string(version)
      <> ", and this dream_quality reads version "
      <> to_string(properties_version)
  }
}

/// Reads the result of a run from the text of a SARIF log.
///
/// Returns the reason when the text is not JSON, not a SARIF log of this
/// tool, or has bags of another version.
pub fn parse_sarif(text: String) -> Result(RunResult, SarifReadError) {
  use header <- try(parse_json_text(text, header_decoder()))
  use Nil <- try(validate_header(header))
  parse_json_text(text, run_decoder())
}

fn parse_json_text(
  text: String,
  decoder: Decoder(a),
) -> Result(a, SarifReadError) {
  parse(text, decoder)
  |> map_error(LogDecodeFailed)
}

fn format_decode_error(error: DecodeError) -> String {
  case error {
    UnableToDecode(_) ->
      "the file is not a SARIF log that dream_quality wrote: a part of it has another shape"
    _ -> "the file is not JSON"
  }
}

fn validate_header(header: LogHeader) -> Result(Nil, SarifReadError) {
  case header.tool == "dream_quality", header.version == properties_version {
    True, True -> Ok(Nil)
    False, _ -> Error(WrongLogTool(header.tool))
    True, False -> Error(WrongLogVersion(header.version))
  }
}

fn header_decoder() -> Decoder(LogHeader) {
  use run <- field(
    "runs",
    single_decoder(raw_header_decoder(), zero: LogHeader(tool: "", version: 0)),
  )
  success(run)
}

fn raw_header_decoder() -> Decoder(LogHeader) {
  use tool <- subfield(["tool", "driver", "name"], string)
  use version <- optional_field("properties", 0, at(["schemaVersion"], int))
  success(LogHeader(tool:, version:))
}

/// A list with exactly one element, such as the one run of the log.
/// `zero` is the value of a failure, which is never used.
fn single_decoder(item: Decoder(a), zero zero: a) -> Decoder(a) {
  use items <- then(list(item))
  case items {
    [one] -> success(one)
    _ -> failure(zero, "exactly one")
  }
}

fn run_decoder() -> Decoder(RunResult) {
  use run <- field(
    "runs",
    single_decoder(
      raw_run_decoder(),
      zero: create_run_result(rules: [], problems: [], diagnostics: []),
    ),
  )
  success(run)
}

/// The folder of the package in its repository, which must stay in it.
fn folder_decoder() -> Decoder(String) {
  use folder <- then(string)
  case is_inside(folder) {
    True -> success(folder)
    False -> failure("", "a folder in the repository")
  }
}

fn raw_run_decoder() -> Decoder(RunResult) {
  use folder <- subfield(["properties", "packageFolder"], folder_decoder())
  use rules <- subfield(["tool", "driver", "rules"], list(descriptor_decoder()))
  use results <- optional_field("results", [], list(result_decoder(folder)))
  use diagnostics <- subfield(
    ["invocations"],
    single_decoder(notifications_decoder(folder), zero: []),
  )
  use bag <- field("properties", bag_decoder())
  success(create_result(
    rules: values(rules),
    problems: map(results, get_result_problem),
    fixes: flat_map(results, get_result_fixes),
    diagnostics:,
    bag:,
    folder:,
  ))
}

fn get_result_problem(result: #(Problem, List(ProblemFix))) -> Problem {
  result.0
}

fn get_result_fixes(result: #(Problem, List(ProblemFix))) -> List(ProblemFix) {
  result.1
}

fn create_result(
  rules rules: List(RuleResult),
  problems problems: List(Problem),
  fixes fixes: List(ProblemFix),
  diagnostics diagnostics: List(Diagnostic),
  bag bag: RunBag,
  folder folder: String,
) -> RunResult {
  create_run_result(rules:, problems:, diagnostics:)
  |> set_fixes(fixes)
  |> set_rule_changes(bag.rule_changes)
  |> set_off_rules(bag.off_rules)
  |> set_rules_not_run(bag.rules_not_run)
  |> set_notes(bag.notes)
  |> set_exceptions(bag.exceptions)
  |> set_exceptions_listed(bag.switches.exceptions_listed)
  |> set_warn_fails(bag.switches.warn_fails)
  |> set_quiet(bag.switches.quiet)
  |> set_timed(bag.switches.timed)
  |> set_document_states(bag.documents)
  |> set_recorded_problems(bag.recorded)
  |> set_gone_places(bag.gone_places)
  |> set_old_problems(bag.old_problems)
  |> set_stale_lines(bag.stale_lines)
  |> set_strict(bag.switches.strict)
  |> set_shown_problems(bag.shown)
  |> set_package_folder(folder)
  |> set_numbered(bag.numbered)
  |> set_start_numbers(bag.start)
}

/// A rule that ran has an input in its bag. A rule that is off, or that
/// did not run, is in the bag of the run, so it gives `None` here.
fn descriptor_decoder() -> Decoder(Option(RuleResult)) {
  use input <- optional_field(
    "properties",
    None,
    at(["input"], decode.map(string, Some)),
  )
  case input {
    Some(input) -> decode.map(ran_decoder(input), Some)
    None -> success(None)
  }
}

fn ran_decoder(input: String) -> Decoder(RuleResult) {
  use name <- field("id", string)
  use description <- subfield(["shortDescription", "text"], string)
  use why <- optional_field("fullDescription", None, text_decoder())
  use link <- optional_field("helpUri", None, decode.map(string, Some))
  use level <- subfield(["defaultConfiguration", "level"], string)
  use read <- field("properties", input_decoder(input))
  use include <- subfield(["properties", "include"], list(string))
  use exclude <- subfield(["properties", "exclude"], list(string))
  use settings <- subfield(["properties", "settings"], list(setting_decoder()))
  use files <- subfield(["properties", "files"], int)
  use microseconds <- subfield(["properties", "microseconds"], int)
  use guidance <- then(optionally_at(
    ["properties", "guidance"],
    None,
    decode.map(string, Some),
  ))
  use part_guidances <- then(optionally_at(
    ["properties", "partGuidances"],
    [],
    list(part_guidance_decoder()),
  ))
  use package <- then(optionally_at(
    ["properties", "package"],
    None,
    decode.map(string, Some),
  ))
  let facts =
    create_rule_facts(name:, description:, input: read)
    |> set_fact_part_guidances(part_guidances)
    |> set_optional(value: guidance, set: set_fact_guidance)
    |> set_optional(value: package, set: set_fact_package)
    |> set_fact_severity(get_level_severity(level))
    |> set_fact_include(include)
    |> set_fact_exclude(exclude)
    |> set_fact_settings(settings)
    |> set_optional(value: why, set: set_fact_why)
    |> set_optional(value: link, set: set_fact_link)
  success(RuleResult(facts:, files:, microseconds:))
}

/// The guidance of one part of a rule: the part, then its text.
fn part_guidance_decoder() -> Decoder(#(String, String)) {
  use part <- field("part", string)
  use guidance <- field("guidance", string)
  success(#(part, guidance))
}

fn text_decoder() -> Decoder(Option(String)) {
  decode.map(at(["text"], string), Some)
}

fn set_optional(
  facts: RuleFacts,
  value value: Option(String),
  set set: fn(RuleFacts, String) -> RuleFacts,
) -> RuleFacts {
  case value {
    Some(text) -> set(facts, text)
    None -> facts
  }
}

fn get_level_severity(level: String) -> Severity {
  case level {
    "warning" -> Warn
    _ -> severity.Error
  }
}

/// What the check of a rule read, by the input name of its descriptor.
fn input_decoder(input: String) -> Decoder(RuleInput) {
  case input {
    "each_file" -> success(EachModule)
    "all_files" -> success(AllModules)
    "text_files" -> text_input_decoder()
    "messages" ->
      decode.map(at(["messageKinds"], list(kind_decoder())), create_messages)
    "reader" -> reader_decoder()
    "repository" -> repository_input_decoder()
    _ -> failure(EachModule, "an input")
  }
}

/// The writer leaves out `textPaths` when the rule reads every text file,
/// so a missing list is the empty list.
fn text_input_decoder() -> Decoder(RuleInput) {
  use paths <- optional_field("textPaths", [], list(string))
  success(TextFiles(paths:))
}

/// The writer leaves out `repositoryPaths` when the rule asks Git about no
/// path, so a missing list is the empty list.
fn repository_input_decoder() -> Decoder(RuleInput) {
  use paths <- optional_field("repositoryPaths", [], list(string))
  success(Repository(paths:))
}

fn create_messages(kinds: List(MessageKind)) -> RuleInput {
  Messages(kinds:)
}

fn reader_decoder() -> Decoder(RuleInput) {
  use steps <- subfield(["reader", "steps"], list(string))
  use good <- subfield(["reader", "good"], string)
  use fix <- subfield(["reader", "fix"], string)
  success(Reader(steps:, good:, fix:))
}

fn kind_decoder() -> Decoder(MessageKind) {
  then(string, create_kind_decoder)
}

/// The kind of message of its name.
fn create_kind_decoder(name: String) -> Decoder(MessageKind) {
  case name {
    "commit" -> success(Commit)
    "merge_commit" -> success(MergeCommit)
    "fixup_commit" -> success(FixupCommit)
    "branch_name" -> success(BranchName)
    "pull_request" -> success(PullRequest)
    _ -> failure(Commit, "a kind of message")
  }
}

/// One setting of a rule, as a function that sets it.
/// A saved setting. The minimum of a saved number is the number itself:
/// `report` checks no setting.
fn setting_decoder() -> Decoder(SettingValue) {
  use name <- field("name", string)
  use description <- field("description", string)
  one_of(
    decode.map(field("int", int, success), create_int_value(
      _,
      name:,
      description:,
    )),
    [
      decode.map(field("texts", list(string), success), create_texts_value(
        _,
        name:,
        description:,
      )),
    ],
  )
}

fn create_int_value(
  value: Int,
  name name: String,
  description description: String,
) -> SettingValue {
  IntValue(
    setting: create_int_setting(
      name:,
      description:,
      default: value,
      minimum: value,
    ),
    value:,
  )
}

fn create_texts_value(
  value: List(String),
  name name: String,
  description description: String,
) -> SettingValue {
  TextsValue(
    setting: create_texts_setting(name:, description:, default: value),
    value:,
  )
}

fn result_decoder(folder: String) -> Decoder(#(Problem, List(ProblemFix))) {
  use rule <- field("ruleId", string)
  use level <- field("level", string)
  use message <- subfield(["message", "text"], string)
  use location <- field(
    "locations",
    single_decoder(location_decoder(folder), zero: #("", None)),
  )
  use code <- subfield(["properties", "code"], string)
  use column <- subfield(["properties", "column"], int)
  use span <- subfield(["properties", "span"], span_decoder())
  use suggestion <- then(optionally_at(
    ["properties", "suggestion"],
    None,
    decode.map(string, Some),
  ))
  use part <- then(optionally_at(
    ["properties", "part"],
    None,
    decode.map(string, Some),
  ))
  use fixes <- optional_field("fixes", [], list(fix_decoder(folder)))
  let problem =
    Problem(
      suggestion:,
      part:,
      path: location.0,
      rule:,
      severity: get_level_severity(level),
      span:,
      line: get_line(location.1),
      column:,
      message: deserialize_braces(message),
      code:,
    )
  success(#(problem, map(fixes, ProblemFix(problem:, fix: _))))
}

/// A fix that the `sarif` reporter wrote: its title, its edits in their
/// order, and its safety.
fn fix_decoder(folder: String) -> Decoder(Fix) {
  use title <- subfield(["description", "text"], string)
  use changes <- field("artifactChanges", list(file_change_decoder(folder)))
  use safety <- field("properties", safety_decoder())
  success(Fix(
    title: deserialize_braces(title),
    safety:,
    edits: flatten(changes),
  ))
}

/// The edits of one file. A path outside the repository is refused, as
/// in a location.
fn file_change_decoder(folder: String) -> Decoder(List(Edit)) {
  use uri <- subfield(["artifactLocation", "uri"], string)
  use replacements <- field("replacements", list(replacement_decoder()))
  case uri_to_path(uri, folder:) {
    Ok(path) -> success(map(replacements, create_edit(path, _)))
    Error(Nil) -> failure([], "a path")
  }
}

fn create_edit(path: String, replacement: #(Span, String)) -> Edit {
  Edit(path:, span: replacement.0, text: replacement.1)
}

/// The bytes that an edit replaces and its new text. Both numbers must be
/// there, and neither can be below 0.
fn replacement_decoder() -> Decoder(#(Span, String)) {
  use offset <- subfield(["deletedRegion", "byteOffset"], int)
  use length <- subfield(["deletedRegion", "byteLength"], int)
  use text <- subfield(["insertedContent", "text"], string)
  case is_region(offset, length) {
    True -> success(#(Span(start: offset, end: offset + length), text))
    False -> failure(#(Span(0, 0), ""), "a region")
  }
}

/// Whether the offset and the length of a region are not negative.
fn is_region(offset: Int, length: Int) -> Bool {
  offset >= 0 && length >= 0
}

fn safety_decoder() -> Decoder(Safety) {
  field("safety", string, create_safety_decoder)
}

/// The safety of its name. An unsafe fix has the reason in `because`.
fn create_safety_decoder(safety: String) -> Decoder(Safety) {
  case safety {
    "safe" -> success(Safe)
    "suggestion" -> success(Suggestion)
    "unsafe" -> create_unsafe_decoder()
    _ -> failure(Safe, "a safety")
  }
}

fn create_unsafe_decoder() -> Decoder(Safety) {
  use because <- field("because", string)
  success(Unsafe(because:))
}

fn get_line(place: Option(#(Int, Int))) -> Int {
  case place {
    Some(#(line, _)) -> line
    None -> 0
  }
}

fn span_decoder() -> Decoder(glance.Span) {
  use numbers <- then(list(int))
  case numbers {
    [start, end] -> success(Span(start:, end:))
    _ -> failure(Span(0, 0), "a span")
  }
}

/// The path and the line and column of a location.
fn location_decoder(folder: String) -> Decoder(#(String, Option(#(Int, Int)))) {
  use uri <- subfield(["physicalLocation", "artifactLocation", "uri"], string)
  use region <- optional_field(
    "physicalLocation",
    None,
    optional_field("region", None, decode.map(region_decoder(), Some), success),
  )
  case uri_to_path(uri, folder:) {
    Ok(path) -> success(#(path, region))
    Error(Nil) -> failure(#("", None), "a path")
  }
}

fn region_decoder() -> Decoder(#(Int, Int)) {
  use line <- field("startLine", int)
  use column <- optional_field("startColumn", 0, int)
  success(#(line, column))
}

fn notifications_decoder(folder: String) -> Decoder(List(Diagnostic)) {
  use diagnostics <- field(
    "toolExecutionNotifications",
    list(notification_decoder(folder)),
  )
  success(diagnostics)
}

fn notification_decoder(folder: String) -> Decoder(Diagnostic) {
  use message <- subfield(["message", "text"], string)
  use locations <- field("locations", list(location_decoder(folder)))
  success(create_diagnostic(deserialize_braces(message), locations))
}

fn create_diagnostic(
  message: String,
  locations: List(#(String, Option(#(Int, Int)))),
) -> Diagnostic {
  case locations {
    [#(path, region), ..] ->
      Diagnostic(path:, place: option.map(region, create_place), message:)
    [] -> Diagnostic(path: "", place: None, message:)
  }
}

fn create_place(region: #(Int, Int)) -> Place {
  Place(line: region.0, column: region.1)
}

fn bag_decoder() -> Decoder(RunBag) {
  use switches <- then(switches_decoder())
  use off_rules <- field("offRules", list(string))
  use rules_not_run <- field("rulesNotRun", list(string))
  use notes <- field("notes", list(string))
  use exceptions <- field("exceptions", list(exception_decoder()))
  use documents <- field("documents", list(document_decoder()))
  use recorded <- field("recorded", list(problem_decoder()))
  use old_problems <- field("oldProblems", list(problem_decoder()))
  use gone_places <- field("gonePlaces", list(gone_decoder()))
  use stale_lines <- field("staleLines", list(stale_decoder()))
  use rule_changes <- optional_field("ruleChanges", [], list(change_decoder()))
  use shown <- optional_field(
    "shownProblems",
    NewProblems,
    then(string, decode_shown),
  )
  use numbered <- field("numbered", bool)
  use start <- field("start", start_decoder())
  success(RunBag(
    switches:,
    off_rules:,
    rules_not_run:,
    notes:,
    exceptions:,
    documents:,
    recorded:,
    old_problems:,
    gone_places:,
    stale_lines:,
    rule_changes:,
    shown:,
    numbered:,
    start:,
  ))
}

/// The choice of `set_shown_problems` from its word. A log with another
/// word is not one that this version writes.
fn decode_shown(word: String) -> Decoder(ShownProblems) {
  case word {
    "new" -> success(NewProblems)
    "all" -> success(AllProblems)
    _ -> failure(NewProblems, "the word new or all")
  }
}

fn switches_decoder() -> Decoder(Switches) {
  use warn_fails <- field("warnFails", bool)
  use quiet <- field("quiet", bool)
  use timed <- field("timed", bool)
  use exceptions_listed <- field("exceptionsListed", bool)
  use strict <- field("strict", bool)
  success(Switches(warn_fails:, quiet:, timed:, exceptions_listed:, strict:))
}

fn problem_decoder() -> Decoder(Problem) {
  use path <- field("path", string)
  use rule <- field("rule", string)
  use severity <- field("severity", severity_decoder())
  use span <- field("span", span_decoder())
  use line <- field("line", int)
  use column <- field("column", int)
  use message <- field("message", string)
  use code <- field("code", string)
  use suggestion <- optional_field("suggestion", None, decode.map(string, Some))
  use part <- optional_field("part", None, decode.map(string, Some))
  success(Problem(
    suggestion:,
    part:,
    path:,
    rule:,
    severity:,
    span:,
    line:,
    column:,
    message:,
    code:,
  ))
}

fn severity_decoder() -> Decoder(Severity) {
  then(string, create_severity_decoder)
}

/// The severity of its name.
fn create_severity_decoder(name: String) -> Decoder(Severity) {
  case name {
    "error" -> success(severity.Error)
    "warn" -> success(Warn)
    _ -> failure(severity.Error, "a severity")
  }
}

fn exception_decoder() -> Decoder(Exception) {
  use problem <- field("problem", problem_decoder())
  use reason <- field("reason", string)
  success(Exception(problem:, reason:))
}

fn document_decoder() -> Decoder(DocumentState) {
  use state <- field("state", string)
  use path <- field("path", string)
  create_document_decoder(state, path:)
}

/// The state of the file of its name, with the field that the state has.
fn create_document_decoder(
  state: String,
  path path: String,
) -> Decoder(DocumentState) {
  case state {
    "written" -> success(DocumentWritten(path:))
    "created" -> success(DocumentCreated(path:))
    "up_to_date" -> success(DocumentUpToDate(path:))
    "kept" -> success(DocumentKept(path:))
    "out_of_date" -> success(DocumentOutOfDate(path:))
    "conflicted" ->
      decode.map(field("caused", bool, success), DocumentConflicted(path, _))
    "not_compared" ->
      decode.map(field("reason", string, success), DocumentNotCompared(path, _))
    "unread" ->
      decode.map(field("problems", int, success), DocumentUnread(path, _))
    "types_not_compared" ->
      decode.map(field("reason", string, success), DocumentTypesNotCompared(
        path,
        _,
      ))
    _ -> failure(DocumentKept(path:), "a state of a file")
  }
}

fn gone_decoder() -> Decoder(GonePlace) {
  use path <- field("path", string)
  use lines <- field("lines", int)
  use place <- optional_field("place", None, decode.map(string, Some))
  case place {
    Some(place) -> success(GoneItem(path:, lines:, place:))
    None -> success(GoneFile(path:, lines:))
  }
}

fn stale_decoder() -> Decoder(StaleLines) {
  use path <- field("path", string)
  use place <- field("place", string)
  use rule <- field("rule", string)
  use lines <- field("lines", int)
  use caused <- field("caused", bool)
  success(StaleLines(path:, place:, rule:, lines:, caused:))
}

fn change_decoder() -> Decoder(RuleChange) {
  use rule <- field("rule", string)
  use package <- field("package", string)
  use changes <- field("changes", list(setting_change_decoder()))
  success(RuleChange(rule:, package:, changes:))
}

fn setting_change_decoder() -> Decoder(SettingChange) {
  use part <- field("part", string)
  use before <- optional_field("before", None, decode.map(string, Some))
  use after <- optional_field("after", None, decode.map(string, Some))
  case before, after {
    Some(before), Some(after) -> success(ValueChange(part:, before:, after:))
    _, _ -> success(OtherChange(part:))
  }
}

/// A message holds each `{` and `}` twice, as SARIF asks.
fn deserialize_braces(text: String) -> String {
  text
  |> replace("{{", "{")
  |> replace("}}", "}")
}

/// The path of a URI that the `sarif` reporter wrote: a `file://` URI is
/// an absolute path, and each `%` and two hex digits is one byte. A
/// relative path starts with the folder of the package, which the run
/// does not have in its paths.
/// A path from the root of the repository. An absolute path, and a path
/// that leaves the repository, such as `../../etc/passwd`, are refused: a
/// log from another machine must not name a file outside the code.
fn uri_to_path(uri: String, folder folder: String) -> Result(String, Nil) {
  case uri {
    "file:" <> _ -> Error(Nil)
    _ ->
      percent_decode(uri)
      |> try(validate_inside_path)
      |> try(remove_prefix(_, folder))
  }
}

/// The path when it stays in the repository: it is not absolute, and no
/// part of it is `..`.
fn validate_inside_path(path: String) -> Result(String, Nil) {
  case is_inside(path) {
    True -> Ok(path)
    False -> Error(Nil)
  }
}

fn is_inside(path: String) -> Bool {
  !starts_with(path, "/") && is_inside_relative(path)
}

/// Whether the path does not start with a backslash, and has no part `..`.
fn is_inside_relative(path: String) -> Bool {
  !starts_with(path, "\\")
  && !contains(split(replace(path, "\\", "/"), "/"), "..")
}

/// The writer puts the package folder before each relative path, so a
/// path outside it is not a path that dream_quality wrote.
fn remove_prefix(path: String, folder: String) -> Result(String, Nil) {
  case starts_with(path, folder) {
    True -> Ok(drop_start(path, length(folder)))
    False -> Error(Nil)
  }
}

fn start_decoder() -> Decoder(StartNumbers) {
  one_of(
    decode.map(
      field("numbers", list(numbers_decoder()), success),
      NumbersAtStart,
    ),
    [decode.map(field("reason", string, success), NoStartNumbers)],
  )
}

/// The numbers of one rule. `percent` is not read: the run computes it
/// from the files again.
fn numbers_decoder() -> Decoder(RuleNumbers) {
  use rule <- field("rule", string)
  use problems <- field("problems", int)
  use clean <- optional_field("clean", None, decode.map(int, Some))
  use whole <- optional_field("whole", None, decode.map(int, Some))
  success(RuleNumbers(rule:, problems:, files: create_files(clean, whole)))
}
