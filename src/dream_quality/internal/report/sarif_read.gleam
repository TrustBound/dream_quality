//// Reads a SARIF log that the `sarif` reporter wrote, for `report`. It
//// gives back the result of the run, so each reporter shows what it
//// showed in the run, and it runs no rule and reads no source file.
////
//// The log must be of this tool, with property bags of this version: the
//// reader does not guess the meaning of another shape.

import dream_quality.{
  type Check, type Edit, type Exception, type Fix, type MessageKind,
  type Problem, type ProblemFix, type Rule, type Safety, AllFiles, BranchName,
  ByReader, Commit, Edit, Exception, Fix, FixupCommit, MergeCommit, OnMessages,
  OnModules, OnTexts, OtherChange, Problem, ProblemFix, PullRequest, Safe,
  Suggestion, Unsafe, ValueChange, create_int_setting, create_rule,
  create_texts_setting, set_exclude, set_include, set_input, set_int, set_link,
  set_severity, set_texts, set_why,
}
import dream_quality/internal/report/sarif.{properties_version}
import dream_quality/result.{
  type Diagnostic, type DocumentState, type FileCount, type GonePlace,
  type Place, type RuleChange, type RuleNumbers, type RuleResult, type RunResult,
  type StaleLines, type StartNumbers, Diagnostic, DocumentConflicted,
  DocumentCreated, DocumentKept, DocumentNotCompared, DocumentOutOfDate,
  DocumentTypesNotCompared, DocumentUnread, DocumentUpToDate, DocumentWritten,
  FileCount, GoneFile, GoneItem, NoStartNumbers, NumbersAtStart, Place,
  RuleChange, RuleNumbers, RuleResult, StaleLines, UnknownFiles,
  create_run_result, set_document_states, set_exceptions, set_exceptions_listed,
  set_fixes, set_gone_places, set_notes, set_numbered, set_off_rules,
  set_old_problems, set_package_folder, set_quiet, set_recorded_problems,
  set_rule_changes, set_rules_not_run, set_stale_lines, set_start_numbers,
  set_strict, set_timed, set_warn_fails,
}
import dream_quality/severity.{type Severity, Off, Warn}
import glance.{type Span, Span}
import gleam/bit_array.{from_string, to_string as bits_to_string}
import gleam/dynamic/decode.{
  type Decoder, at, bool, field, int, list, optional_field, string, subfield,
  success,
}
import gleam/int.{base_parse}
import gleam/json.{type DecodeError, parse}
import gleam/list.{contains, filter_map, flat_map, fold, map}
import gleam/option.{type Option, None, Some, to_result}
import gleam/result.{map as map_ok, map_error, try} as _
import gleam/string.{drop_start, length, replace, split, starts_with}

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
    numbered: Bool,
    start: StartNumbers,
  )
}

/// Reads the result of a run from the text of a SARIF log.
///
/// Returns the reason when the text is not JSON, not a SARIF log of this
/// tool, or has bags of another version.
pub fn read_sarif(text: String) -> Result(RunResult, String) {
  use header <- try(decode_text(text, header_decoder()))
  use Nil <- try(check_header(header))
  decode_text(text, run_decoder())
}

fn decode_text(text: String, decoder: Decoder(a)) -> Result(a, String) {
  parse(text, decoder)
  |> map_error(describe_decode_error)
}

fn describe_decode_error(error: DecodeError) -> String {
  case error {
    json.UnableToDecode(_) ->
      "the file is not a SARIF log that dream_quality wrote: a part of it has another shape"
    _ -> "the file is not JSON"
  }
}

fn check_header(header: LogHeader) -> Result(Nil, String) {
  case header.tool == "dream_quality", header.version == properties_version {
    True, True -> Ok(Nil)
    False, _ ->
      Error(
        "the file is a SARIF log of " <> header.tool <> ", not of dream_quality",
      )
    True, False ->
      Error(
        "the file has the bags of version "
        <> int.to_string(header.version)
        <> ", and this dream_quality reads version "
        <> int.to_string(properties_version),
      )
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
  use items <- decode.then(list(item))
  case items {
    [one] -> success(one)
    _ -> decode.failure(zero, "exactly one")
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
  use folder <- decode.then(string)
  case is_inside(folder) {
    True -> success(folder)
    False -> decode.failure("", "a folder in the repository")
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
    rules: filter_map(rules, keep_ran),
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

fn keep_ran(descriptor: Option(RuleResult)) -> Result(RuleResult, Nil) {
  to_result(descriptor, Nil)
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
  use check <- field("properties", check_decoder(input))
  use include <- subfield(["properties", "include"], list(string))
  use exclude <- subfield(["properties", "exclude"], list(string))
  use settings <- subfield(["properties", "settings"], list(setting_decoder()))
  use files <- subfield(["properties", "files"], int)
  use microseconds <- subfield(["properties", "microseconds"], int)
  let rule =
    create_rule(name:, description:, check:)
    |> set_severity(get_level_severity(level))
    |> set_input(get_input(input))
    |> set_include(include)
    |> set_exclude(exclude)
    |> set_optional(value: why, set: set_why)
    |> set_optional(value: link, set: set_link)
  success(RuleResult(
    rule: fold(settings, rule, set_setting),
    files:,
    microseconds:,
  ))
}

fn text_decoder() -> Decoder(Option(String)) {
  decode.map(at(["text"], string), Some)
}

fn set_optional(
  rule: Rule,
  value value: Option(String),
  set set: fn(Rule, String) -> Rule,
) -> Rule {
  case value {
    Some(text) -> set(rule, text)
    None -> rule
  }
}

fn get_level_severity(level: String) -> Severity {
  case level {
    "warning" -> Warn
    _ -> severity.Error
  }
}

fn get_input(input: String) -> dream_quality.Input {
  case input {
    "all_files" -> AllFiles
    _ -> dream_quality.EachFile
  }
}

/// The check of a rule that `report` shows. It finds nothing: `report`
/// runs no rule.
fn check_decoder(input: String) -> Decoder(Check) {
  case input {
    "text_files" ->
      decode.map(at(["textPaths"], list(string)), create_text_check)
    "messages" ->
      decode.map(
        at(["messageKinds"], list(kind_decoder())),
        create_message_check,
      )
    "reader" -> reader_decoder()
    _ -> success(OnModules(find: find_no_modules))
  }
}

fn create_text_check(paths: List(String)) -> Check {
  OnTexts(paths:, find: find_no_texts)
}

fn create_message_check(kinds: List(MessageKind)) -> Check {
  OnMessages(kinds:, find: find_no_messages)
}

fn find_no_modules(
  _files: dream_quality.Files,
  _settings: dream_quality.Settings,
) -> List(dream_quality.Finding) {
  []
}

fn find_no_texts(
  _texts: dream_quality.Texts,
  _settings: dream_quality.Settings,
) -> List(dream_quality.Finding) {
  []
}

fn find_no_messages(
  _message: dream_quality.Message,
  _settings: dream_quality.Settings,
) -> List(dream_quality.MessageFinding) {
  []
}

fn reader_decoder() -> Decoder(Check) {
  use steps <- subfield(["reader", "steps"], list(string))
  use good <- subfield(["reader", "good"], string)
  use fix <- subfield(["reader", "fix"], string)
  success(ByReader(steps:, good:, fix:))
}

fn kind_decoder() -> Decoder(MessageKind) {
  use name <- decode.then(string)
  case name {
    "commit" -> success(Commit)
    "merge_commit" -> success(MergeCommit)
    "fixup_commit" -> success(FixupCommit)
    "branch_name" -> success(BranchName)
    "pull_request" -> success(PullRequest)
    _ -> decode.failure(Commit, "a kind of message")
  }
}

/// One setting of a rule, as a function that sets it.
type SavedSetting {
  IntSaved(name: String, description: String, value: Int)
  TextsSaved(name: String, description: String, value: List(String))
}

fn setting_decoder() -> Decoder(SavedSetting) {
  use name <- field("name", string)
  use description <- field("description", string)
  decode.one_of(
    decode.map(field("int", int, success), IntSaved(name, description, _)),
    [
      decode.map(field("texts", list(string), success), TextsSaved(
        name,
        description,
        _,
      )),
    ],
  )
}

/// The minimum of a saved number is the number itself: `report` checks
/// no setting.
fn set_setting(rule: Rule, saved: SavedSetting) -> Rule {
  case saved {
    IntSaved(name:, description:, value:) ->
      set_int(
        rule:,
        setting: create_int_setting(
          name:,
          description:,
          default: value,
          minimum: value,
        ),
        value:,
      )
    TextsSaved(name:, description:, value:) ->
      set_texts(
        rule:,
        setting: create_texts_setting(name:, description:, default: value),
        value:,
      )
  }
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
  use fixes <- optional_field("fixes", [], list(fix_decoder(folder)))
  let problem =
    Problem(
      path: location.0,
      rule:,
      severity: get_level_severity(level),
      span:,
      line: get_line(location.1),
      column:,
      message: unescape_braces(message),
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
    title: unescape_braces(title),
    safety:,
    edits: list.flatten(changes),
  ))
}

/// The edits of one file. A path outside the repository is refused, as
/// in a location.
fn file_change_decoder(folder: String) -> Decoder(List(Edit)) {
  use uri <- subfield(["artifactLocation", "uri"], string)
  use replacements <- field("replacements", list(replacement_decoder()))
  case uri_to_path(uri, folder:) {
    Ok(path) -> success(map(replacements, create_edit(path, _)))
    Error(Nil) -> decode.failure([], "a path")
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
  case offset >= 0 && length >= 0 {
    True -> success(#(Span(start: offset, end: offset + length), text))
    False -> decode.failure(#(Span(0, 0), ""), "a region")
  }
}

fn safety_decoder() -> Decoder(Safety) {
  use safety <- field("safety", string)
  case safety {
    "safe" -> success(Safe)
    "suggestion" -> success(Suggestion)
    "unsafe" -> {
      use because <- field("because", string)
      success(Unsafe(because:))
    }
    _ -> decode.failure(Safe, "a safety")
  }
}

fn get_line(place: Option(#(Int, Int))) -> Int {
  case place {
    Some(#(line, _)) -> line
    None -> 0
  }
}

fn span_decoder() -> Decoder(glance.Span) {
  use numbers <- decode.then(list(int))
  case numbers {
    [start, end] -> success(Span(start:, end:))
    _ -> decode.failure(Span(0, 0), "a span")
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
    Error(Nil) -> decode.failure(#("", None), "a path")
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
  success(create_diagnostic(unescape_braces(message), locations))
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
  use switches <- decode.then(switches_decoder())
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
    numbered:,
    start:,
  ))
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
  success(Problem(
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
  use name <- decode.then(string)
  case name {
    "error" -> success(severity.Error)
    "warn" -> success(Warn)
    "off" -> success(Off)
    _ -> decode.failure(severity.Error, "a severity")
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
    _ -> decode.failure(DocumentKept(path:), "a state of a file")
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

fn setting_change_decoder() -> Decoder(dream_quality.SettingChange) {
  use part <- field("part", string)
  use before <- optional_field("before", None, decode.map(string, Some))
  use after <- optional_field("after", None, decode.map(string, Some))
  case before, after {
    Some(before), Some(after) -> success(ValueChange(part:, before:, after:))
    _, _ -> success(OtherChange(part:))
  }
}

/// A message holds each `{` and `}` twice, as SARIF asks.
fn unescape_braces(text: String) -> String {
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
      decode_percent(from_string(uri), <<>>)
      |> try(keep_inside)
      |> map_ok(remove_prefix(_, folder))
  }
}

/// The path when it stays in the repository: it is not absolute, and no
/// part of it is `..`.
fn keep_inside(path: String) -> Result(String, Nil) {
  case is_inside(path) {
    True -> Ok(path)
    False -> Error(Nil)
  }
}

fn is_inside(path: String) -> Bool {
  let parts = split(replace(path, "\\", "/"), "/")
  !starts_with(path, "/") && !starts_with(path, "\\") && !contains(parts, "..")
}

fn remove_prefix(path: String, folder: String) -> String {
  case starts_with(path, folder) {
    True -> drop_start(path, length(folder))
    False -> path
  }
}

fn decode_percent(bytes: BitArray, decoded: BitArray) -> Result(String, Nil) {
  case bytes {
    <<>> -> bits_to_string(decoded)
    <<"%":utf8, high, low, rest:bytes>> ->
      decode_escaped(<<high, low>>, rest:, decoded:)
    <<byte, rest:bytes>> -> decode_percent(rest, <<decoded:bits, byte>>)
    _ -> Error(Nil)
  }
}

fn decode_escaped(
  digits: BitArray,
  rest rest: BitArray,
  decoded decoded: BitArray,
) -> Result(String, Nil) {
  use byte <- try(parse_hex(digits))
  decode_percent(rest, <<decoded:bits, byte>>)
}

fn parse_hex(digits: BitArray) -> Result(Int, Nil) {
  use text <- try(bits_to_string(digits))
  base_parse(text, 16)
}

fn start_decoder() -> Decoder(StartNumbers) {
  decode.one_of(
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
  success(RuleNumbers(rule:, problems:, files: create_file_count(clean, whole)))
}

fn create_file_count(clean: Option(Int), whole: Option(Int)) -> FileCount {
  case clean, whole {
    Some(clean), Some(whole) -> FileCount(clean:, whole:)
    _, _ -> UnknownFiles
  }
}
