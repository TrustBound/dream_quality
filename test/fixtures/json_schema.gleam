//// A JSON Schema draft-04 validator for the tests: it checks a SARIF log
//// against the schema file of OASIS in `test/fixtures/sarif/`. It knows
//// the keywords that file uses: `$ref` to a definition, `type`, `enum`,
//// `required`, `properties`, `additionalProperties`, `items`, `minItems`,
//// `uniqueItems`, `minimum`, `maximum`, `pattern`, `format`, `anyOf` and
//// `oneOf`. Any other keyword, such as `default` or `description`, does not
//// constrain a value. A keyword it does not know and that would constrain a
//// value is a problem, so the validator never passes a log in silence.

import gleam/dict.{type Dict}
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/regexp
import gleam/result
import gleam/string
import simplifile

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
/// get_sarif_problems("{\"version\":\"2.1.0\",\"runs\":[]}")
/// // -> []
/// ```
pub fn get_sarif_problems(text: String) -> List(String) {
  case simplifile.read(sarif_schema_path), json.parse(text, decode.dynamic) {
    Ok(schema_text), Ok(value) -> check_against(value, schema_text)
    Error(error), _ -> [
      "could not read the schema: " <> simplifile.describe_error(error),
    ]
    _, Error(error) -> ["the log is not JSON: " <> string.inspect(error)]
  }
}

fn check_against(value: Dynamic, schema_text: String) -> List(String) {
  case json.parse(schema_text, decode.dynamic) {
    Ok(schema) -> validate(value, schema: schema, root: schema, at: "")
    Error(error) -> ["the schema is not JSON: " <> string.inspect(error)]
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
  case decode.run(schema, decode.dict(decode.string, decode.dynamic)) {
    Ok(keywords) -> validate_keywords(value, keywords:, root:, at: path)
    Error(errors) -> [
      path <> ": the schema is not an object: " <> string.inspect(errors),
    ]
  }
}

fn validate_keywords(
  value: Dynamic,
  keywords keywords: Dict(String, Dynamic),
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case dict.get(keywords, "$ref") {
    Ok(reference) -> validate_reference(value, reference:, root:, at: path)
    Error(Nil) ->
      keywords
      |> dict.to_list
      |> list.flat_map(check_keyword(_, value:, keywords:, root:, at: path))
  }
}

fn validate_reference(
  value: Dynamic,
  reference reference: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  case decode.run(reference, decode.string) {
    Ok(text) -> validate_reference_text(value, text:, root:, at: path)
    Error(errors) -> [
      path <> ": a $ref that is not text: " <> string.inspect(errors),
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
  let found = decode.run(root, decode.at(["definitions", name], decode.dynamic))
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
  let #(keyword, argument) = entry
  case keyword {
    "type" -> check_type(value, argument:, at: path)
    "enum" -> check_enum(value, argument:, at: path)
    "required" -> check_required(value, argument:, at: path)
    "properties" -> check_properties(value, argument:, root:, at: path)
    "additionalProperties" ->
      check_additional(value, argument:, keywords:, root:, at: path)
    "items" -> check_items(value, argument:, root:, at: path)
    "minItems" -> check_min_items(value, argument:, at: path)
    "uniqueItems" -> check_unique(value, argument:, at: path)
    "minimum" -> check_bound(value, argument:, is_lower: True, at: path)
    "maximum" -> check_bound(value, argument:, is_lower: False, at: path)
    "pattern" -> check_pattern(value, argument:, at: path)
    "format" -> check_format(value, argument:, at: path)
    "anyOf" -> check_any_of(value, argument:, root:, at: path)
    "oneOf" -> check_one_of(value, argument:, root:, at: path)
    _ -> check_unknown(keyword, path)
  }
}

fn check_unknown(keyword: String, path: String) -> List(String) {
  case list.contains(notes, keyword) || list.contains(checked, keyword) {
    True -> []
    False -> [path <> ": the validator does not know " <> keyword]
  }
}

// --- types -----------------------------------------------------------------

/// The JSON type of a value. A whole number is an "integer".
pub fn get_json_type(value: Dynamic) -> String {
  case dynamic.classify(value) {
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

fn check_type(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let names = get_type_names(argument)
  let found = get_json_type(value)
  case list.any(names, is_type_match(found, _)) {
    True -> []
    False -> [path <> ": " <> found <> " is not " <> string.join(names, " or ")]
  }
}

fn get_type_names(argument: Dynamic) -> List(String) {
  argument
  |> decode.run(decode.string)
  |> result.map(list.wrap)
  |> result.or(decode.run(argument, decode.list(decode.string)))
  |> result.unwrap([])
}

fn is_type_match(found: String, wanted: String) -> Bool {
  found == wanted || { wanted == "number" && found == "integer" }
}

fn check_enum(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let allowed = get_list(argument)
  case list.contains(allowed, value) {
    True -> []
    False -> [path <> ": " <> string.inspect(value) <> " is not in the enum"]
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
  |> decode.run(decode.list(decode.string))
  |> result.unwrap([])
  |> list.filter(is_missing(_, fields))
  |> list.map(describe_missing(_, path))
}

fn is_missing(name: String, fields: Dict(String, Dynamic)) -> Bool {
  !dict.has_key(fields, name)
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
  |> dict.to_list
  |> list.flat_map(check_property(_, schemas:, root:, at: path))
}

fn check_property(
  field: #(String, Dynamic),
  schemas schemas: Dict(String, Dynamic),
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let #(name, value) = field
  case dict.get(schemas, name) {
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
    |> dict.get("properties")
    |> result.map(get_object)
    |> result.unwrap(dict.new())
  value
  |> get_object
  |> dict.to_list
  |> list.filter(is_additional(_, known))
  |> list.flat_map(check_extra(_, argument:, root:, at: path))
}

fn is_additional(
  field: #(String, Dynamic),
  known: Dict(String, Dynamic),
) -> Bool {
  !dict.has_key(known, field.0)
}

fn check_extra(
  field: #(String, Dynamic),
  argument argument: Dynamic,
  root root: Dynamic,
  at path: String,
) -> List(String) {
  let #(name, value) = field
  case get_json_type(argument), argument == dynamic.bool(True) {
    "boolean", True -> []
    "boolean", False -> [path <> ": " <> name <> " is not allowed"]
    _, _ -> validate(value, schema: argument, root:, at: path <> "/" <> name)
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
  |> list.index_map(pair_with_index)
  |> list.flat_map(check_item(_, schema: argument, root:, at: path))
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
  validate(value, schema:, root:, at: path <> "/" <> int.to_string(index))
}

fn check_min_items(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let least = decode.run(argument, decode.int) |> result.unwrap(0)
  case get_json_type(value) == "array" && list.length(get_list(value)) < least {
    True -> [path <> ": fewer than " <> int.to_string(least) <> " items"]
    False -> []
  }
}

fn check_unique(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let items = get_list(value)
  let wanted = decode.run(argument, decode.bool) |> result.unwrap(False)
  case wanted && list.length(list.unique(items)) != list.length(items) {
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
  let bound = decode.run(argument, decode.int) |> result.unwrap(0)
  let number = decode.run(value, decode.int) |> result.unwrap(bound)
  case is_lower {
    True if number < bound -> [
      path <> ": " <> int.to_string(number) <> " is below the minimum",
    ]
    False if number > bound -> [
      path <> ": " <> int.to_string(number) <> " is above the maximum",
    ]
    _ -> []
  }
}

fn check_pattern(
  value: Dynamic,
  argument argument: Dynamic,
  at path: String,
) -> List(String) {
  let pattern = decode.run(argument, decode.string) |> result.unwrap("")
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
  let text = decode.run(value, decode.string) |> result.unwrap("")
  case regexp.from_string(pattern) {
    Ok(compiled) -> check_match(text, compiled:, named: pattern, at: path)
    Error(error) -> [path <> ": a bad pattern: " <> error.error]
  }
}

fn check_match(
  text: String,
  compiled compiled: regexp.Regexp,
  named pattern: String,
  at path: String,
) -> List(String) {
  case regexp.check(compiled, text) {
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
  let format = decode.run(argument, decode.string) |> result.unwrap("")
  let pattern = case format {
    "uri" -> "^[A-Za-z][A-Za-z0-9+.\\-]*:" <> uri_characters <> "$"
    "uri-reference" -> "^" <> uri_characters <> "$"
    "date-time" ->
      "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}(\\.\\d+)?(Z|[+\\-]\\d{2}:\\d{2})$"
    _ -> ""
  }
  check_pattern(value, argument: dynamic.string(pattern), at: path)
}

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
    count -> [path <> ": " <> int.to_string(count) <> " schemas of oneOf match"]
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
  |> decode.run(decode.dict(decode.string, decode.dynamic))
  |> result.unwrap(dict.new())
}

fn get_list(value: Dynamic) -> List(Dynamic) {
  value
  |> decode.run(decode.list(decode.dynamic))
  |> result.unwrap([])
}
