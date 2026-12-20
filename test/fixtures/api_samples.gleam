//// Files and spans of the tests of the rule API.

import dream_quality.{type LintReport, type Problem}

import fixtures/packages.{create_directory_if_missing, save_file}
import glance.{type Span}
import gleam/int.{to_string}
import gleam/list.{map}

/// Saves the source to a new file under build/test-api, and gives its
/// path.
pub fn save_sample(source: String) -> String {
  create_directory_if_missing("build/test-api")
  let path = "build/test-api/" <> to_string(get_unique_integer()) <> ".gleam"
  save_file(path, source)
  path
}

/// The span of each problem of the report.
pub fn get_spans(report: LintReport) -> List(Span) {
  map(report.problems, get_span)
}

/// The span of the problem.
pub fn get_span(problem: Problem) -> Span {
  problem.span
}

@external(erlang, "erlang", "unique_integer")
fn get_unique_integer() -> Int
