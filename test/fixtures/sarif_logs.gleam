//// SARIF logs of the tests: a run with the reporter `sarif`, and the
//// parts of a log that the tests read.

import dream_quality/reporter.{create_sarif_reporter}
import dream_quality/standards.{type Standards, add_rule, create_standards}
import fixtures/json_schema.{load_sarif_problems}
import fixtures/rules.{span_rule}
import fixtures/standards_runs.{run_with_reporter}
import gleam/dynamic.{type Dynamic, nil}
import gleam/dynamic/decode.{at, int, run}
import gleam/json.{parse}
import gleam/list.{filter, find, first, sort}
import gleam/result.{unwrap}
import gleam/string.{compare, ends_with, replace, split, split_once, starts_with}
import simplifile.{describe_error, read, read_directory}

pub const unicode_start = 48

pub const unicode_end = 53

/// The smallest log that conforms, with one result at the given URI.
pub fn create_log_at(uri: String) -> String {
  "{\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{\"name\":\"t\"}},"
  <> "\"results\":[{\"message\":{\"text\":\"m\"},\"locations\":[{\"physicalLocation\":"
  <> "{\"artifactLocation\":{\"uri\":\""
  <> uri
  <> "\"},\"region\":{\"startLine\":1}}}]}]}]}"
}

/// Standards with one rule that reports the span of the unicode text.
pub fn unicode_standards() -> Standards {
  create_standards()
  |> add_rule(span_rule(start: unicode_start, end: unicode_end))
}

/// Runs the standards and gives the SARIF log as a value, or the text when
/// it is not JSON.
pub fn run_sarif_log(standards: Standards) -> Dynamic {
  let outcome = run_with_reporter(standards, create_sarif_reporter())
  outcome.output
  |> parse(decode.dynamic)
  |> unwrap(dynamic.string(outcome.output))
}

/// The first item of the list at a field.
pub fn get_first(value: Dynamic, field: String) -> Dynamic {
  value
  |> run(at([field], decode.list(decode.dynamic)))
  |> unwrap([])
  |> first
  |> unwrap(nil())
}

/// The first result of the first run of the log.
pub fn get_first_result(log: Dynamic) -> Dynamic {
  log |> get_first("runs") |> get_first("results")
}

/// The first location of the first result.
pub fn get_first_location(log: Dynamic) -> Dynamic {
  log |> get_first_result |> get_first("locations")
}

/// The URI of the first location.
pub fn get_uri(log: Dynamic) -> String {
  log
  |> get_first_location
  |> run(at(["physicalLocation", "artifactLocation", "uri"], decode.string))
  |> unwrap("")
}

/// The start column of the first location.
pub fn get_start_column(log: Dynamic) -> Int {
  log
  |> get_first_location
  |> run(at(["physicalLocation", "region", "startColumn"], int))
  |> unwrap(0)
}

/// The JSON pointer of each problem.
pub fn get_pointers(problems: List(String)) -> List(String) {
  list.map(problems, get_pointer)
}

/// The JSON pointer of a problem, before its first `: `.
pub fn get_pointer(problem: String) -> String {
  problem
  |> split_once(": ")
  |> result.map(get_head)
  |> unwrap(problem)
}

/// The first part of a pair.
pub fn get_head(parts: #(String, String)) -> String {
  parts.0
}

/// Each golden SARIF log of test/golden that does not conform, with its
/// problems.
pub fn load_golden_problems() -> List(#(String, List(String))) {
  "test/golden"
  |> read_directory
  |> unwrap([])
  |> filter(ends_with(_, ".sarif"))
  |> sort(compare)
  |> list.map(check_golden)
  |> filter(has_problems)
}

/// The problems of the golden log, or the error when it cannot be read.
pub fn check_golden(name: String) -> #(String, List(String)) {
  case read("test/golden/" <> name) {
    Ok(text) -> #(name, load_sarif_problems(text))
    Error(error) -> #(name, [describe_error(error)])
  }
}

/// An entry with a problem.
pub fn has_problems(entry: #(String, List(String))) -> Bool {
  entry.1 != []
}

/// The version of gleam.toml.
pub fn load_package_version() -> String {
  let text = read("gleam.toml") |> unwrap("")
  text
  |> split("\n")
  |> find(starts_with(_, "version = \""))
  |> unwrap("")
  |> replace("version = ", "")
  |> replace("\"", "")
}
