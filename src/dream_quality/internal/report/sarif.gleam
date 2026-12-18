//// The `sarif` reporter: the result of a run as one SARIF 2.1.0 log, the
//// OASIS standard for the output of static analysis tools.
////
//// - Each rule that ran is a `reportingDescriptor` with its description,
////   why, link, level and settings. A rule that is off has
////   `enabled: false`.
//// - Each problem is a `result` with its rule, level, message and place,
////   and its fixes: each fix has its title, its safety in its property bag,
////   and its edits as byte regions of each file, in their order.
//// - Each diagnostic is a `toolExecutionNotification`, and a run with one
////   has `executionSuccessful: false`, because a part of it did not happen.
////   A run that stopped before it checked a file has no `results` and no
////   rules, as the schema allows for a log that is not of a scan.
//// - A rule that `--only` left out is a `ruleConfigurationOverride` of the
////   invocation with `enabled: false`, so the log never looks like a run of
////   every rule.
//// - Columns count UTF-16 code units (`columnKind`), as editors do. The
////   result counts graphemes, so each column is converted on its line.
//// - A path is a URI reference: each byte that is not a letter, a digit,
////   `-`, `.`, `_`, `~` or `/` is percent-encoded, and an absolute path is
////   a `file://` URI.
//// - What SARIF has no field for is in property bags: the input, the file
////   patterns, the number of files and the time of a rule, the line of
////   code of a problem, and the version of these bags. `sarif_bag` writes
////   the rest that `report` needs to show the run again.
////
//// A message holds no placeholder, so each `{` and `}` is doubled, as
//// section 3.11.5 asks. Exceptions are left out: an editor would mark the
//// lines that a team already allowed.

import dream_quality.{
  type Edit, type Problem, type ProblemFix, type Safety, type SettingChange,
  type SettingValue, IntValue, OtherChange, Safe, Suggestion, TextsValue, Unsafe,
  ValueChange, get_setting_name,
}

import dream_quality/internal/report/lines.{is_stopped_unchecked}
import dream_quality/internal/report/sarif_bag.{
  create_result_fields, create_rule_fields, create_run_fields,
}
import dream_quality/result.{
  type Diagnostic, type Place, type RuleChange, type RuleInput, type RuleResult,
  type RunResult, AllModules, EachModule, Messages, Reader, Repository,
  TextFiles, get_diagnostics, get_fact_description, get_fact_exclude,
  get_fact_include, get_fact_input, get_fact_link, get_fact_name,
  get_fact_settings, get_fact_severity, get_fact_why, get_fixes, get_off_rules,
  get_package_folder, get_problems, get_rule_changes, get_rules,
  get_rules_not_run,
}
import dream_quality/severity.{type Severity, Off, Warn}
import gleam/bit_array.{from_string}
import gleam/int.{to_base16}
import gleam/json.{type Json, array, bool, object, preprocessed_array}
import gleam/list.{
  append, contains, filter, flatten, fold, index_map, key_find, length, map,
  reverse, take,
}
import gleam/option.{type Option, None, Some}
import gleam/result.{unwrap} as _
import gleam/string.{
  pad_start, replace, to_graphemes, to_utf_codepoints, utf_codepoint_to_int,
}

/// The address of the schema of SARIF 2.1.0, errata 01.
pub const schema_uri =
  "https://docs.oasis-open.org/sarif/sarif/v2.1.0/errata01/os/schemas/sarif-schema-2.1.0.json"

/// The version of the tool. A test checks it against `gleam.toml`.
pub const tool_version = "0.1.0"

/// The version of the property bags of this tool. It changes when their
/// shape changes.
pub const properties_version = 3

const information_uri = "https://github.com/TrustBound/dream_quality"

/// One descriptor of the log: the name of the rule and its JSON.
type Descriptor {
  Descriptor(id: String, json: Json)
}

/// Formats the result of a run as a SARIF 2.1.0 log.
pub fn format_sarif(run: RunResult) -> String {
  let descriptors = get_descriptors(run)
  let ids = map(descriptors, get_descriptor_id)
  object([
    #("$schema", json.string(schema_uri)),
    #("version", json.string("2.1.0")),
    #("runs", preprocessed_array([create_run(run, descriptors, ids)])),
  ])
  |> json.to_string
}

fn create_run(
  run run: RunResult,
  descriptors descriptors: List(Descriptor),
  ids ids: List(String),
) -> Json {
  let results = case is_stopped_unchecked(run) {
    True -> []
    False -> [
      #(
        "results",
        array(get_problems(run), create_result(
          _,
          ids,
          fixes: get_fixes(run),
          folder: get_package_folder(run),
        )),
      ),
    ]
  }
  object(
    flatten([
      [
        #(
          "tool",
          object([
            #(
              "driver",
              object([
                #("name", json.string("dream_quality")),
                #("version", json.string(tool_version)),
                #("informationUri", json.string(information_uri)),
                #("rules", array(descriptors, get_descriptor_json)),
              ]),
            ),
          ]),
        ),
        #("invocations", preprocessed_array([create_invocation(run, ids)])),
        #("columnKind", json.string("utf16CodeUnits")),
      ],
      results,
      [
        #(
          "properties",
          object([
            #("schemaVersion", json.int(properties_version)),
            ..append(get_rule_change_properties(run), create_run_fields(run))
          ]),
        ),
      ],
    ]),
  )
}

/// The rules of rule packages that the standards changed, when there is
/// one: for each, its name, its package and what changed.
fn get_rule_change_properties(run: RunResult) -> List(#(String, Json)) {
  case get_rule_changes(run) {
    [] -> []
    changes -> [
      #("ruleChanges", array(changes, create_rule_change_json)),
    ]
  }
}

fn create_rule_change_json(change: RuleChange) -> Json {
  object([
    #("rule", json.string(change.rule)),
    #("package", json.string(change.package)),
    #("changes", array(change.changes, create_setting_change_json)),
  ])
}

fn create_setting_change_json(change: SettingChange) -> Json {
  case change {
    ValueChange(part:, before:, after:) ->
      object([
        #("part", json.string(part)),
        #("before", json.string(before)),
        #("after", json.string(after)),
      ])
    OtherChange(part:) -> object([#("part", json.string(part))])
  }
}

fn get_descriptor_id(descriptor: Descriptor) -> String {
  descriptor.id
}

fn get_descriptor_json(descriptor: Descriptor) -> Json {
  descriptor.json
}

/// The rules that ran, then the rules that are off, then the rules that
/// did not run.
fn get_descriptors(run: RunResult) -> List(Descriptor) {
  case is_stopped_unchecked(run) {
    True -> []
    False ->
      flatten([
        map(get_rules(run), create_ran_descriptor),
        map(get_off_rules(run), create_off_descriptor),
        map(get_rules_not_run(run), create_named_descriptor),
      ])
  }
}

fn create_ran_descriptor(ran: RuleResult) -> Descriptor {
  let facts = ran.facts
  let name = get_fact_name(facts)
  Descriptor(
    id: name,
    json: object(
      flatten([
        [
          #("id", json.string(name)),
          #("shortDescription", create_text(get_fact_description(facts))),
        ],
        get_optional_text("fullDescription", get_fact_why(facts)),
        get_optional_uri(get_fact_link(facts)),
        [
          #(
            "defaultConfiguration",
            object([
              #("enabled", bool(True)),
              #("level", json.string(get_level(get_fact_severity(facts)))),
              #(
                "parameters",
                object(map(get_fact_settings(facts), create_parameter)),
              ),
            ]),
          ),
          #(
            "properties",
            object(
              flatten([
                [#("input", json.string(get_input_name(get_fact_input(facts))))],
                get_text_path_properties(get_fact_input(facts)),
                get_repository_path_properties(get_fact_input(facts)),
                create_rule_fields(facts),
                [
                  #("include", array(get_fact_include(facts), json.string)),
                  #("exclude", array(get_fact_exclude(facts), json.string)),
                  #("files", json.int(ran.files)),
                  #("microseconds", json.int(ran.microseconds)),
                ],
              ]),
            ),
          ),
        ],
      ]),
    ),
  )
}

/// The files that a rule of texts reads. A rule of modules has none, and
/// a rule of each text file writes none.
fn get_text_path_properties(input: RuleInput) -> List(#(String, Json)) {
  case input {
    TextFiles(paths: [_, ..] as paths) -> [
      #("textPaths", array(paths, json.string)),
    ]
    _ -> []
  }
}

/// The paths that a rule of the repository asks Git about. A rule that
/// asks about none writes none.
fn get_repository_path_properties(input: RuleInput) -> List(#(String, Json)) {
  case input {
    Repository(paths: [_, ..] as paths) -> [
      #("repositoryPaths", array(paths, json.string)),
    ]
    _ -> []
  }
}

/// The input of the rule: "each_file", "all_files", "text_files" for a
/// rule of texts, whose files are in "textPaths", or "messages" for a rule
/// of messages, "reader" for a rule that a reader checks, or "repository"
/// for a rule that reads the files of Git, whose paths are in
/// "repositoryPaths".
fn get_input_name(input: RuleInput) -> String {
  case input {
    EachModule -> "each_file"
    AllModules -> "all_files"
    TextFiles(..) -> "text_files"
    Messages(..) -> "messages"
    Reader(..) -> "reader"
    Repository(..) -> "repository"
  }
}

fn create_parameter(value: SettingValue) -> #(String, Json) {
  case value {
    IntValue(value: number, ..) -> #(get_setting_name(value), json.int(number))
    TextsValue(value: texts, ..) -> #(
      get_setting_name(value),
      array(texts, json.string),
    )
  }
}

fn get_optional_text(
  key: String,
  text: Option(String),
) -> List(#(String, Json)) {
  case text {
    Some(value) -> [#(key, create_text(value))]
    None -> []
  }
}

fn get_optional_uri(link: Option(String)) -> List(#(String, Json)) {
  case link {
    Some(value) -> [#("helpUri", json.string(value))]
    None -> []
  }
}

fn create_off_descriptor(name: String) -> Descriptor {
  Descriptor(
    id: name,
    json: object([
      #("id", json.string(name)),
      #("defaultConfiguration", object([#("enabled", bool(False))])),
    ]),
  )
}

fn create_named_descriptor(name: String) -> Descriptor {
  Descriptor(id: name, json: object([#("id", json.string(name))]))
}

fn create_text(text: String) -> Json {
  object([#("text", json.string(text))])
}

fn get_level(chosen: Severity) -> String {
  case chosen {
    Warn -> "warning"
    severity.Error | Off -> "error"
  }
}

/// The invocation says whether the whole run happened: a diagnostic makes
/// it unsuccessful, and each rule that `--only` left out is turned off for
/// it.
fn create_invocation(run: RunResult, ids: List(String)) -> Json {
  let diagnostics = get_diagnostics(run)
  object([
    #("executionSuccessful", bool(diagnostics == [])),
    #(
      "ruleConfigurationOverrides",
      array(get_overridden_rules(run), create_override(_, ids)),
    ),
    #(
      "toolExecutionNotifications",
      array(diagnostics, create_notification(_, folder: get_package_folder(run))),
    ),
  ])
}

fn get_overridden_rules(run: RunResult) -> List(String) {
  case is_stopped_unchecked(run) {
    True -> []
    False -> get_rules_not_run(run)
  }
}

fn create_override(name: String, ids: List(String)) -> Json {
  object([
    #("descriptor", create_reference(name, ids)),
    #("configuration", object([#("enabled", bool(False))])),
  ])
}

fn create_reference(name: String, ids: List(String)) -> Json {
  object([
    #("id", json.string(name)),
    #("index", json.int(get_index(ids, name))),
  ])
}

fn create_notification(diagnostic: Diagnostic, folder folder: String) -> Json {
  object([
    #("level", json.string("error")),
    #("message", create_text(escape_braces(diagnostic.message))),
    #(
      "locations",
      preprocessed_array(get_diagnostic_locations(diagnostic, folder:)),
    ),
  ])
}

fn get_diagnostic_locations(
  diagnostic: Diagnostic,
  folder folder: String,
) -> List(Json) {
  case diagnostic.path {
    "" -> []
    path -> [
      create_location(path, get_place_region(diagnostic.place), folder:),
    ]
  }
}

/// A diagnostic has no line of code, so its column stays as the run
/// counted it.
fn get_place_region(place: Option(Place)) -> List(#(String, Json)) {
  case place {
    Some(found) -> [
      #("startLine", json.int(found.line)),
      #("startColumn", json.int(found.column)),
    ]
    None -> []
  }
}

fn create_result(
  problem: Problem,
  ids: List(String),
  fixes fixes: List(ProblemFix),
  folder folder: String,
) -> Json {
  object(
    flatten([
      [
        #("ruleId", json.string(problem.rule)),
        #("ruleIndex", json.int(get_index(ids, problem.rule))),
        #("level", json.string(get_level(problem.severity))),
        #("message", create_text(escape_braces(problem.message))),
        #(
          "locations",
          preprocessed_array([
            create_location(problem.path, get_problem_region(problem), folder:),
          ]),
        ),
      ],
      get_fixes_field(filter(fixes, has_problem(_, problem)), folder:),
      [#("properties", object(create_result_fields(problem)))],
    ]),
  )
}

fn has_problem(fixed: ProblemFix, problem: Problem) -> Bool {
  fixed.problem == problem
}

/// The fixes of a result, when it has one.
fn get_fixes_field(
  fixes: List(ProblemFix),
  folder folder: String,
) -> List(#(String, Json)) {
  case fixes {
    [] -> []
    _ -> [#("fixes", array(fixes, create_fix(_, folder:)))]
  }
}

/// A fix: its title, its edits and its safety. Each run of edits in one
/// file is one change of that file, so the edits keep their order.
fn create_fix(fixed: ProblemFix, folder folder: String) -> Json {
  object([
    #("description", create_text(escape_braces(fixed.fix.title))),
    #(
      "artifactChanges",
      array(group_edits(fixed.fix.edits), create_change(_, folder:)),
    ),
    #("properties", object(get_safety_fields(fixed.fix.safety))),
  ])
}

/// The edits in runs of the same file, in their order, each run with
/// its path.
fn group_edits(edits: List(Edit)) -> List(#(String, List(Edit))) {
  edits
  |> fold([], add_edit)
  |> map(reverse_run)
  |> reverse
}

/// Adds the edit to the last run when it has the same path, and starts a
/// new run otherwise. The runs, and the edits of each, are in reverse.
fn add_edit(
  runs: List(#(String, List(Edit))),
  edit: Edit,
) -> List(#(String, List(Edit))) {
  case runs {
    [#(path, run), ..rest] if path == edit.path -> [
      #(path, [edit, ..run]),
      ..rest
    ]
    _ -> [#(edit.path, [edit]), ..runs]
  }
}

fn reverse_run(run: #(String, List(Edit))) -> #(String, List(Edit)) {
  #(run.0, reverse(run.1))
}

fn create_change(run: #(String, List(Edit)), folder folder: String) -> Json {
  let #(path, edits) = run
  object([
    #(
      "artifactLocation",
      object([#("uri", json.string(path_to_uri(path, folder:)))]),
    ),
    #("replacements", array(edits, create_replacement)),
  ])
}

/// The bytes that an edit replaces, as a binary region, which SARIF
/// allows in a text file: an edit holds bytes, and the reporter has no
/// text of the file to count lines and columns in.
fn create_replacement(edit: Edit) -> Json {
  object([
    #(
      "deletedRegion",
      object([
        #("byteOffset", json.int(edit.span.start)),
        #("byteLength", json.int(edit.span.end - edit.span.start)),
      ]),
    ),
    #("insertedContent", object([#("text", json.string(edit.text))])),
  ])
}

fn get_safety_fields(safety: Safety) -> List(#(String, Json)) {
  case safety {
    Safe -> [#("safety", json.string("safe"))]
    Unsafe(because:) -> [
      #("safety", json.string("unsafe")),
      #("because", json.string(because)),
    ]
    Suggestion -> [#("safety", json.string("suggestion"))]
  }
}

/// The line and the column of a problem. A problem about a whole file has
/// no region.
fn get_problem_region(problem: Problem) -> List(#(String, Json)) {
  case problem.line {
    0 -> []
    line -> [
      #("startLine", json.int(line)),
      #("startColumn", json.int(get_utf16_column(problem.code, problem.column))),
    ]
  }
}

fn create_location(
  path: String,
  region: List(#(String, Json)),
  folder folder: String,
) -> Json {
  let artifact = #(
    "artifactLocation",
    object([#("uri", json.string(path_to_uri(path, folder:)))]),
  )
  let fields = case region {
    [] -> [artifact]
    _ -> [artifact, #("region", object(region))]
  }
  object([#("physicalLocation", object(fields))])
}

/// The place of a name among the descriptors. Every problem and every
/// override has a descriptor, so -1, which the schema allows for "no
/// index", never shows.
fn get_index(ids: List(String), name: String) -> Int {
  ids
  |> index_map(pair_with_index)
  |> key_find(name)
  |> unwrap(-1)
}

fn pair_with_index(id: String, index: Int) -> #(String, Int) {
  #(id, index)
}

/// The column in UTF-16 code units of a grapheme column on its line. A
/// column past the end of the line counts one unit for each grapheme that
/// is not there.
fn get_utf16_column(line: String, column: Int) -> Int {
  let graphemes = to_graphemes(line)
  let before = take(graphemes, column - 1)
  let missing = column - 1 - length(before)
  1 + missing + fold(before, 0, add_utf16_units)
}

fn add_utf16_units(total: Int, grapheme: String) -> Int {
  total + fold(to_utf_codepoints(grapheme), 0, add_codepoint_units)
}

fn add_codepoint_units(total: Int, codepoint: UtfCodepoint) -> Int {
  case utf_codepoint_to_int(codepoint) >= 0x10000 {
    True -> total + 2
    False -> total + 1
  }
}

/// A path as a URI reference. An absolute path becomes a `file://` URI.
/// A relative path starts at the root of the repository: the folder of
/// the package comes first.
fn path_to_uri(path: String, folder folder: String) -> String {
  case path {
    "/" <> _ -> "file://" <> encode_path(path)
    _ -> encode_path(folder <> path)
  }
}

fn encode_path(path: String) -> String {
  path
  |> from_string
  |> encode_bytes("")
}

fn encode_bytes(bytes: BitArray, encoded: String) -> String {
  case bytes {
    <<byte, rest:bytes>> -> encode_bytes(rest, encoded <> encode_byte(byte))
    _ -> encoded
  }
}

fn encode_byte(byte: Int) -> String {
  case is_kept_byte(byte) {
    True -> get_ascii(byte)
    False -> "%" <> pad_start(to_base16(byte), to: 2, with: "0")
  }
}

/// Letters, digits, `-`, `.`, `_`, `~` and `/` stay as they are.
fn is_kept_byte(byte: Int) -> Bool {
  is_ascii_letter(byte) || is_digit_or_mark(byte)
}

/// A-Z or a-z.
fn is_ascii_letter(byte: Int) -> Bool {
  is_in_range(byte, low: 0x41, high: 0x5A)
  || is_in_range(byte, low: 0x61, high: 0x7A)
}

/// 0-9, or one of - . _ ~ /.
fn is_digit_or_mark(byte: Int) -> Bool {
  is_in_range(byte, low: 0x30, high: 0x39)
  || contains([0x2D, 0x2E, 0x5F, 0x7E, 0x2F], byte)
}

fn is_in_range(byte: Int, low low: Int, high high: Int) -> Bool {
  byte >= low && byte <= high
}

fn get_ascii(byte: Int) -> String {
  <<byte>>
  |> bit_array.to_string
  |> unwrap("")
}

fn escape_braces(text: String) -> String {
  text
  |> replace("{", "{{")
  |> replace("}", "}}")
}
