//// A JSON Schema draft-04 validator for the tests: it checks a SARIF log
//// against the schema file of OASIS in `test/fixtures/sarif/`. It knows
//// the keywords that file uses: `$ref` to a definition, `type`, `enum`,
//// `required`, `properties`, `additionalProperties`, `items`, `minItems`,
//// `uniqueItems`, `minimum`, `maximum`, `pattern`, `format`, `anyOf` and
//// `oneOf`. Any other keyword, such as `default` or `description`, does not
//// constrain a value. A keyword it does not know and that would constrain a
//// value is a problem, so the validator never passes a log in silence.

import gleam/dict.{type Dict, get, has_key, new, to_list}
import gleam/dynamic.{type Dynamic, classify}
import gleam/dynamic/decode.{run}
import gleam/int.{to_string}
import gleam/json.{parse}
import gleam/list.{
  any, append, contains, filter, flat_map, index_map, length, unique, wrap,
}
import gleam/regexp.{type Regexp, check, from_string}
import gleam/result.{or, unwrap}
import gleam/string.{inspect, join}
import simplifile.{describe_error, read}

/// Where the schema file of SARIF 2.1.0 is kept.
pub const sarif_schema_path = "test/fixtures/sarif/sarif-schema-2.1.0.json"

/// The keywords that constrain no value.
const notes = ["$schema", "id", "title", "description", "default", "definitions"]

/// The keywords that the validator checks.
const checked = [
  "$ref", "type", "enum", "required", "properties", "additionalProperties",
  "items", "minItems", "uniqueItems", "minimum", "maximum", "pattern", "format",
  "anyOf", "oneOf",
]

/// The problems of a SARIF log against the schema file of OASIS. A log that
/// conforms gives the empty list.
///
/// ## Example
///
/// ```gleam
/// load_sarif_problems("{\"version\":\"2.1.0\",\"runs\":[]}")
/// // -> []
/// ```
pub fn load_sarif_problems(text: String) -> List(String) {
  case read(sarif_schema_path), parse(text, decode.dynamic) {
    Ok(schema_text), Ok(value) -> check_against(value, schema_text)
    Error(error), _ -> [
      "could not read the schema: " <> describe_error(error),
    ]
    _, Error(error) -> ["the log is not JSON: " <> inspect(error)]
  }
}

/// The problems of a value against a schema, each with the JSON pointer of
/// the value.
pub fn validate(
  value: Dynamic,
  schema schema: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case run(schema, decode.dict(decode.string, decode.dynamic)) {
    Ok(keywords) -> validate_keywords(value, keywords:, root:, at: path)
    Error(errors) -> [
      path <> ": the schema is not an object: " <> inspect(errors),
    ]
  }
}

/// The JSON type of a value. A whole number is an "integer".
pub fn get_json_type(value: Dynamic) -> String {
  case classify(value) {
    "Int" -> "integer"
    "Float" -> "number"
    "String" -> "string"
    "Bool" -> "boolean"
    "List" -> "array"
    "Array" -> "array"
    "Dict" -> "object"
    "Nil" -> "null"
    other -> other
  }
}

fn check_against(value: Dynamic, schema_text: String) -> List(String) {
  case parse(schema_text, decode.dynamic) {
    Ok(schema) -> validate(value, schema: schema, root: schema, at: "")
    Error(error) -> ["the schema is not JSON: " <> inspect(error)]
  }
}

fn validate_keywords(
  value: Dynamic,
  keywords keywords: Dict(String, Dynamic),
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case get(keywords, "$ref") {
    Ok(reference) -> validate_reference(value, reference:, root:, at: path)
    Error(Nil) ->
      keywords
      |> to_list
      |> flat_map(check_keyword(_, value:, keywords:, root:, at: path))
  }
}

fn validate_reference(
  value: Dynamic,
  reference reference: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case run(reference, decode.string) {
    Ok(text) -> validate_reference_text(value, text:, root:, at: path)
    Error(errors) -> [
      path <> ": a $ref that is not text: " <> inspect(errors),
    ]
  }
}

fn validate_reference_text(
  value: Dynamic,
  text text: String,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case text {
    "#/definitions/" <> name ->
      validate_definition(value, name:, root:, at: path)
    other -> [path <> ": a $ref outside the definitions: " <> other]
  }
}

fn validate_definition(
  value: Dynamic,
  name name: String,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let found = run(root, decode.at(["definitions", name], decode.dynamic))
  case found {
    Ok(schema) -> validate(value, schema:, root:, at: path)
    Error(_) -> [path <> ": no definition " <> name]
  }
}

fn check_keyword(
  entry: #(String, Dynamic),
  value value: Dynamic,
  keywords keywords: Dict(String, Dynamic),
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case entry {
    #("type", argument) -> check_type(value, argument:, at: path)
    #("enum", argument) -> check_enum(value, argument:, at: path)
    #("required", argument) -> check_required(value, argument:, at: path)
    #("properties", argument) ->
      check_properties(value, argument:, root:, at: path)
    #("additionalProperties", argument) ->
      check_additional(value, argument:, keywords:, root:, at: path)
    #("items", argument) -> check_items(value, argument:, root:, at: path)
    #("minItems", argument) -> check_min_items(value, argument:, at: path)
    #("uniqueItems", argument) -> check_unique(value, argument:, at: path)
    #("minimum", argument) ->
      check_bound(value, argument:, is_lower: True, at: path)
    #("maximum", argument) ->
      check_bound(value, argument:, is_lower: False, at: path)
    #("pattern", argument) -> check_pattern(value, argument:, at: path)
    #("format", argument) -> check_format(value, argument:, at: path)
    #("anyOf", argument) -> check_any_of(value, argument:, root:, at: path)
    #("oneOf", argument) -> check_one_of(value, argument:, root:, at: path)
    #(keyword, _argument) -> check_unknown(keyword, path)
  }
}

fn check_unknown(keyword: String, path: String) -> List(String) {
  case contains(append(notes, checked), keyword) {
    True -> []
    False -> [path <> ": the validator does not know " <> keyword]
  }
}

// --- types -----------------------------------------------------------------

fn check_type(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let names = get_type_names(argument)
  let found = get_json_type(value)
  case any(names, is_type_match(found, _)) {
    True -> []
    False -> [path <> ": " <> found <> " is not " <> join(names, " or ")]
  }
}

fn get_type_names(argument: Dynamic) -> List(String) {
  argument
  |> run(decode.string)
  |> result.map(wrap)
  |> or(run(argument, decode.list(decode.string)))
  |> unwrap([])
}

fn is_type_match(found: String, wanted: String) -> Bool {
  case found, wanted {
    "integer", "number" -> True
    _, _ -> found == wanted
  }
}

fn check_enum(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let allowed = get_list(argument)
  case contains(allowed, value) {
    True -> []
    False -> [path <> ": " <> inspect(value) <> " is not in the enum"]
  }
}

// --- objects ---------------------------------------------------------------

fn check_required(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let fields = get_object(value)
  argument
  |> run(decode.list(decode.string))
  |> unwrap([])
  |> filter(is_missing(_, fields))
  |> list.map(describe_missing(_, path))
}

fn is_missing(name: String, fields: Dict(String, Dynamic)) -> Bool {
  !has_key(fields, name)
}

fn describe_missing(name: String, path: String) -> String {
  path <> ": " <> name <> " is required"
}

fn check_properties(
  value: Dynamic,
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let schemas = get_object(argument)
  value
  |> get_object
  |> to_list
  |> flat_map(check_property(_, schemas:, root:, at: path))
}

fn check_property(
  field: #(String, Dynamic),
  schemas schemas: Dict(String, Dynamic),
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let #(name, value) = field
  case get(schemas, name) {
    Ok(schema) -> validate(value, schema:, root:, at: path <> "/" <> name)
    Error(Nil) -> []
  }
}

fn check_additional(
  value: Dynamic,
  argument argument: Dynamic,
  keywords keywords: Dict(String, Dynamic),
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let known =
    keywords
    |> get("properties")
    |> result.map(get_object)
    |> unwrap(new())
  value
  |> get_object
  |> to_list
  |> filter(is_additional(_, known))
  |> flat_map(check_extra(_, argument:, root:, at: path))
}

fn is_additional(
  field: #(String, Dynamic),
  known: Dict(String, Dynamic),
) -> Bool {
  !has_key(known, field.0)
}

fn check_extra(
  field: #(String, Dynamic),
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let #(name, value) = field
  case get_json_type(argument) {
    "boolean" -> check_allowed(name, argument:, at: path)
    _ -> validate(value, schema: argument, root:, at: path <> "/" <> name)
  }
}

fn check_allowed(
  name: String,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  case argument == dynamic.bool(True) {
    True -> []
    False -> [path <> ": " <> name <> " is not allowed"]
  }
}

// --- arrays ----------------------------------------------------------------

fn check_items(
  value: Dynamic,
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  value
  |> get_list
  |> index_map(pair_with_index)
  |> flat_map(check_item(_, schema: argument, root:, at: path))
}

fn pair_with_index(item: Dynamic, index: Int) -> #(Int, Dynamic) {
  #(index, item)
}

fn check_item(
  item: #(Int, Dynamic),
  schema schema: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let #(index, value) = item
  validate(value, schema:, root:, at: path <> "/" <> to_string(index))
}

fn check_min_items(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let least = run(argument, decode.int) |> unwrap(0)
  case get_json_type(value) {
    "array" -> check_least_items(get_list(value), least:, at: path)
    _ -> []
  }
}

fn check_least_items(
  items: List(Dynamic),
  least least: Int,
  at path: String,
) -> List(String) {
  case length(items) < least {
    True -> [path <> ": fewer than " <> to_string(least) <> " items"]
    False -> []
  }
}

fn check_unique(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  case run(argument, decode.bool) |> unwrap(False) {
    True -> check_repeated(get_list(value), path)
    False -> []
  }
}

fn check_repeated(items: List(Dynamic), path: String) -> List(String) {
  case length(unique(items)) != length(items) {
    True -> [path <> ": the items are not unique"]
    False -> []
  }
}

// --- numbers and strings ---------------------------------------------------

fn check_bound(
  value: Dynamic,
  argument argument: Dynamic,
  is_lower is_lower: Bool,
  at path: String,
) -> List(String) {
  let bound = run(argument, decode.int) |> unwrap(0)
  let number = run(value, decode.int) |> unwrap(bound)
  case is_lower {
    True -> check_minimum(number, bound:, at: path)
    False -> check_maximum(number, bound:, at: path)
  }
}

fn check_minimum(
  number: Int,
  bound bound: Int,
  at path: String,
) -> List(String) {
  case number < bound {
    True -> [path <> ": " <> to_string(number) <> " is below the minimum"]
    False -> []
  }
}

fn check_maximum(
  number: Int,
  bound bound: Int,
  at path: String,
) -> List(String) {
  case number > bound {
    True -> [path <> ": " <> to_string(number) <> " is above the maximum"]
    False -> []
  }
}

fn check_pattern(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let pattern = run(argument, decode.string) |> unwrap("")
  case get_json_type(value) {
    "string" -> check_text(value, pattern:, at: path)
    _ -> []
  }
}

fn check_text(
  value: Dynamic,
  pattern pattern: String,
  at path: String,
) -> List(String) {
  let text = run(value, decode.string) |> unwrap("")
  case from_string(pattern) {
    Ok(compiled) -> check_match(text, compiled:, named: pattern, at: path)
    Error(error) -> [path <> ": a bad pattern: " <> error.error]
  }
}

fn check_match(
  text: String,
  compiled compiled: Regexp,
  named pattern: String,
  at path: String,
) -> List(String) {
  case check(compiled, text) {
    True -> []
    False -> [path <> ": " <> text <> " does not match " <> pattern]
  }
}

/// The URI characters of RFC 3986: the unreserved and the reserved
/// characters, and `%` with two hex digits.
const uri_characters =
  "([A-Za-z0-9\\-._~:/?#\\[\\]@!$&'()*+,;=]|%[0-9A-Fa-f]{2})*"

fn check_format(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let format = run(argument, decode.string) |> unwrap("")
  let pattern = get_format_pattern(format)
  check_pattern(value, argument: dynamic.string(pattern), at: path)
}

fn get_format_pattern(format: String) -> String {
  case format {
    "uri" -> uri_pattern
    "uri-reference" -> uri_reference_pattern
    "date-time" -> date_time_pattern
    _ -> ""
  }
}

const uri_pattern = "^[A-Za-z][A-Za-z0-9+.\\-]*:" <> uri_characters <> "$"

const uri_reference_pattern = "^" <> uri_characters <> "$"

const date_time_pattern =
  "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}(\\.\\d+)?(Z|[+\\-]\\d{2}:\\d{2})$"

// --- combinations ----------------------------------------------------------

fn check_any_of(
  value: Dynamic,
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case count_passing(value, argument:, root:, at: path) {
    0 -> [path <> ": no schema of anyOf matches"]
    _ -> []
  }
}

fn check_one_of(
  value: Dynamic,
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case count_passing(value, argument:, root:, at: path) {
    1 -> []
    count -> [path <> ": " <> to_string(count) <> " schemas of oneOf match"]
  }
}

fn count_passing(
  value: Dynamic,
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> Int {
  argument
  |> get_list
  |> list.count(is_passing(_, value:, root:, at: path))
}

fn is_passing(
  schema: Dynamic,
  value value: Dynamic,
  root root: Dynamic,
  at path: String,
) -> Bool {
  validate(value, schema:, root:, at: path) == []
}

// --- reading ---------------------------------------------------------------

fn get_object(value: Dynamic) -> Dict(String, Dynamic) {
  value
  |> run(decode.dict(decode.string, decode.dynamic))
  |> unwrap(new())
}

fn get_list(value: Dynamic) -> List(Dynamic) {
  value
  |> run(decode.list(decode.dynamic))
  |> unwrap([])
}
