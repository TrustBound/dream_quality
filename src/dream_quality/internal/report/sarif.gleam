//// The `sarif` reporter: the result of a run as one SARIF 2.1.0 log, the
//// OASIS standard for the output of static analysis tools.
////
//// - Each rule that ran is a `reportingDescriptor` with its description,
////   why, link, level and settings. A rule that is off has
////   `enabled: false`.
//// - Each problem is a `result` with its rule, level, message and place.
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
////   code of a problem, and the version of these bags.
////
//// A message holds no placeholder, so each `{` and `}` is doubled, as
//// section 3.11.5 asks. Exceptions are left out: an editor would mark the
//// lines that a team already allowed.

import dream_quality.{type Problem, type SettingValue, IntValue, TextsValue}
import dream_quality/internal/report/lines
import dream_quality/result.{
  type Diagnostic, type Place, type RuleResult, type RunResult,
}
import dream_quality/severity.{type Severity}
import gleam/bit_array
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result as gleam_result
import gleam/string

/// The address of the schema of SARIF 2.1.0, errata 01.
pub const schema_uri =
  "https://docs.oasis-open.org/sarif/sarif/v2.1.0/errata01/os/schemas/sarif-schema-2.1.0.json"

/// The version of the tool. A test checks it against `gleam.toml`.
pub const tool_version = "0.1.0"

/// The version of the property bags of this tool. It changes when their
/// shape changes.
pub const properties_version = 1

const information_uri = "https://github.com/TrustBound/dream_quality"

/// One descriptor of the log: the name of the rule and its JSON.
type Descriptor {
  Descriptor(id: String, json: Json)
}

/// Formats the result of a run as a SARIF 2.1.0 log.
pub fn format_sarif(run: RunResult) -> String {
  let descriptors = get_descriptors(run)
  let ids = list.map(descriptors, get_descriptor_id)
  json.object([
    #("$schema", json.string(schema_uri)),
    #("version", json.string("2.1.0")),
    #("runs", json.preprocessed_array([create_run(run, descriptors, ids)])),
  ])
  |> json.to_string
}

fn create_run(
  run run: RunResult,
  descriptors descriptors: List(Descriptor),
  ids ids: List(String),
) -> Json {
  let results = case lines.is_stopped_unchecked(run) {
    True -> []
    False -> [
      #("results", json.array(result.get_problems(run), create_result(_, ids))),
    ]
  }
  json.object(
    list.flatten([
      [
        #(
          "tool",
          json.object([
            #(
              "driver",
              json.object([
                #("name", json.string("dream_quality")),
                #("version", json.string(tool_version)),
                #("informationUri", json.string(information_uri)),
                #("rules", json.array(descriptors, get_descriptor_json)),
              ]),
            ),
          ]),
        ),
        #("invocations", json.preprocessed_array([create_invocation(run, ids)])),
        #("columnKind", json.string("utf16CodeUnits")),
      ],
      results,
      [
        #(
          "properties",
          json.object([
            #("schemaVersion", json.int(properties_version)),
            ..get_rule_change_properties(run)
          ]),
        ),
      ],
    ]),
  )
}

/// The rules of rule packages that the standards changed, when there is
/// one: for each, its name, its package and what changed.
fn get_rule_change_properties(run: RunResult) -> List(#(String, Json)) {
  case result.get_rule_changes(run) {
    [] -> []
    changes -> [
      #("ruleChanges", json.array(changes, create_rule_change_json)),
    ]
  }
}

fn create_rule_change_json(change: result.RuleChange) -> Json {
  json.object([
    #("rule", json.string(change.rule)),
    #("package", json.string(change.package)),
    #("changes", json.array(change.changes, create_setting_change_json)),
  ])
}

fn create_setting_change_json(change: dream_quality.SettingChange) -> Json {
  case change {
    dream_quality.ValueChange(part:, before:, after:) ->
      json.object([
        #("part", json.string(part)),
        #("before", json.string(before)),
        #("after", json.string(after)),
      ])
    dream_quality.OtherChange(part:) ->
      json.object([#("part", json.string(part))])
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
  case lines.is_stopped_unchecked(run) {
    True -> []
    False ->
      list.flatten([
        list.map(result.get_rules(run), create_ran_descriptor),
        list.map(result.get_off_rules(run), create_off_descriptor),
        list.map(result.get_rules_not_run(run), create_named_descriptor),
      ])
  }
}

fn create_ran_descriptor(ran: RuleResult) -> Descriptor {
  let rule = ran.rule
  let name = dream_quality.get_name(rule)
  Descriptor(
    id: name,
    json: json.object(
      list.flatten([
        [
          #("id", json.string(name)),
          #(
            "shortDescription",
            create_text(dream_quality.get_description(rule)),
          ),
        ],
        get_optional_text("fullDescription", dream_quality.get_why(rule)),
        get_optional_uri(dream_quality.get_link(rule)),
        [
          #(
            "defaultConfiguration",
            json.object([
              #("enabled", json.bool(True)),
              #(
                "level",
                json.string(get_level(dream_quality.get_severity(rule))),
              ),
              #(
                "parameters",
                json.object(list.map(
                  dream_quality.get_setting_values(rule),
                  create_parameter,
                )),
              ),
            ]),
          ),
          #(
            "properties",
            json.object(
              list.flatten([
                [#("input", json.string(get_input_name(rule)))],
                get_text_path_properties(rule),
                [
                  #(
                    "include",
                    json.array(dream_quality.get_include(rule), json.string),
                  ),
                  #(
                    "exclude",
                    json.array(dream_quality.get_exclude(rule), json.string),
                  ),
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

/// The files that a rule of texts reads. A rule of modules has none.
fn get_text_path_properties(rule: dream_quality.Rule) -> List(#(String, Json)) {
  case dream_quality.get_text_paths(rule) {
    [] -> []
    paths -> [#("textPaths", json.array(paths, json.string))]
  }
}

/// The input of the rule: "each_file", "all_files", or "text_files" for a
/// rule of texts, whose files are in "textPaths".
fn get_input_name(rule: dream_quality.Rule) -> String {
  case dream_quality.get_text_paths(rule), dream_quality.get_input(rule) {
    [_, ..], _ -> "text_files"
    [], dream_quality.EachFile -> "each_file"
    [], dream_quality.AllFiles -> "all_files"
  }
}

fn create_parameter(value: SettingValue) -> #(String, Json) {
  case value {
    IntValue(value: number, ..) -> #(
      dream_quality.get_setting_name(value),
      json.int(number),
    )
    TextsValue(value: texts, ..) -> #(
      dream_quality.get_setting_name(value),
      json.array(texts, json.string),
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
    json: json.object([
      #("id", json.string(name)),
      #("defaultConfiguration", json.object([#("enabled", json.bool(False))])),
    ]),
  )
}

fn create_named_descriptor(name: String) -> Descriptor {
  Descriptor(id: name, json: json.object([#("id", json.string(name))]))
}

fn create_text(text: String) -> Json {
  json.object([#("text", json.string(text))])
}

fn get_level(chosen: Severity) -> String {
  case chosen {
    severity.Warn -> "warning"
    severity.Error | severity.Off -> "error"
  }
}

/// The invocation says whether the whole run happened: a diagnostic makes
/// it unsuccessful, and each rule that `--only` left out is turned off for
/// it.
fn create_invocation(run: RunResult, ids: List(String)) -> Json {
  let diagnostics = result.get_diagnostics(run)
  json.object([
    #("executionSuccessful", json.bool(diagnostics == [])),
    #(
      "ruleConfigurationOverrides",
      json.array(get_overridden_rules(run), create_override(_, ids)),
    ),
    #(
      "toolExecutionNotifications",
      json.array(diagnostics, create_notification),
    ),
  ])
}

fn get_overridden_rules(run: RunResult) -> List(String) {
  case lines.is_stopped_unchecked(run) {
    True -> []
    False -> result.get_rules_not_run(run)
  }
}

fn create_override(name: String, ids: List(String)) -> Json {
  json.object([
    #("descriptor", create_reference(name, ids)),
    #("configuration", json.object([#("enabled", json.bool(False))])),
  ])
}

fn create_reference(name: String, ids: List(String)) -> Json {
  json.object([
    #("id", json.string(name)),
    #("index", json.int(get_index(ids, name))),
  ])
}

fn create_notification(diagnostic: Diagnostic) -> Json {
  json.object([
    #("level", json.string("error")),
    #("message", create_text(escape_braces(diagnostic.message))),
    #(
      "locations",
      json.preprocessed_array(get_diagnostic_locations(diagnostic)),
    ),
  ])
}

fn get_diagnostic_locations(diagnostic: Diagnostic) -> List(Json) {
  case diagnostic.path {
    "" -> []
    path -> [create_location(path, get_place_region(diagnostic.place))]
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

fn create_result(problem: Problem, ids: List(String)) -> Json {
  json.object([
    #("ruleId", json.string(problem.rule)),
    #("ruleIndex", json.int(get_index(ids, problem.rule))),
    #("level", json.string(get_level(problem.severity))),
    #("message", create_text(escape_braces(problem.message))),
    #(
      "locations",
      json.preprocessed_array([
        create_location(problem.path, [
          #("startLine", json.int(problem.line)),
          #(
            "startColumn",
            json.int(get_utf16_column(problem.code, problem.column)),
          ),
        ]),
      ]),
    ),
    #("properties", json.object([#("code", json.string(problem.code))])),
  ])
}

fn create_location(path: String, region: List(#(String, Json))) -> Json {
  let artifact = #(
    "artifactLocation",
    json.object([#("uri", json.string(path_to_uri(path)))]),
  )
  let fields = case region {
    [] -> [artifact]
    _ -> [artifact, #("region", json.object(region))]
  }
  json.object([#("physicalLocation", json.object(fields))])
}

/// The place of a name among the descriptors. Every problem and every
/// override has a descriptor, so -1, which the schema allows for "no
/// index", never shows.
fn get_index(ids: List(String), name: String) -> Int {
  ids
  |> list.index_map(pair_with_index)
  |> list.key_find(name)
  |> gleam_result.unwrap(-1)
}

fn pair_with_index(id: String, index: Int) -> #(String, Int) {
  #(id, index)
}

/// The column in UTF-16 code units of a grapheme column on its line. A
/// column past the end of the line counts one unit for each grapheme that
/// is not there.
fn get_utf16_column(line: String, column: Int) -> Int {
  let graphemes = string.to_graphemes(line)
  let before = list.take(graphemes, column - 1)
  let missing = column - 1 - list.length(before)
  1 + missing + list.fold(before, 0, add_utf16_units)
}

fn add_utf16_units(total: Int, grapheme: String) -> Int {
  total + list.fold(string.to_utf_codepoints(grapheme), 0, add_codepoint_units)
}

fn add_codepoint_units(total: Int, codepoint: UtfCodepoint) -> Int {
  case string.utf_codepoint_to_int(codepoint) >= 0x10000 {
    True -> total + 2
    False -> total + 1
  }
}

/// A path as a URI reference. An absolute path becomes a `file://` URI.
fn path_to_uri(path: String) -> String {
  case path {
    "/" <> _ -> "file://" <> encode_path(path)
    _ -> encode_path(path)
  }
}

fn encode_path(path: String) -> String {
  path
  |> bit_array.from_string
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
    False -> "%" <> string.pad_start(int.to_base16(byte), to: 2, with: "0")
  }
}

/// Letters, digits, `-`, `.`, `_`, `~` and `/` stay as they are.
fn is_kept_byte(byte: Int) -> Bool {
  { byte >= 0x41 && byte <= 0x5A }
  || { byte >= 0x61 && byte <= 0x7A }
  || { byte >= 0x30 && byte <= 0x39 }
  || list.contains([0x2D, 0x2E, 0x5F, 0x7E, 0x2F], byte)
}

fn get_ascii(byte: Int) -> String {
  <<byte>>
  |> bit_array.to_string
  |> gleam_result.unwrap("")
}

fn escape_braces(text: String) -> String {
  text
  |> string.replace("{", "{{")
  |> string.replace("}", "}}")
}
