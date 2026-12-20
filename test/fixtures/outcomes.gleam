//// Turns the outcomes of a package run into lines a test can compare.

import dream_errors.{get_message}
import dream_quality.{type FileOutcome, type Problem}
import dream_quality/severity.{type Severity, Off, Warn}
import gleam/list.{flat_map, map}

/// One line for each problem, `path rule severity: message`, and one line
/// for each file that could not be read or parsed, `read_path: message`, in
/// the order of the files.
pub fn format_outcomes(outcomes: List(FileOutcome)) -> List(String) {
  flat_map(outcomes, format_outcome)
}

fn format_outcome(outcome: FileOutcome) -> List(String) {
  case outcome.report {
    Ok(report) -> map(report.problems, format_problem)
    Error(error) -> [outcome.read_path <> ": " <> get_message(error)]
  }
}

fn format_problem(problem: Problem) -> String {
  problem.path
  <> " "
  <> problem.rule
  <> " "
  <> format_severity(problem.severity)
  <> ": "
  <> problem.message
}

fn format_severity(chosen: Severity) -> String {
  case chosen {
    severity.Error -> "error"
    Warn -> "warn"
    Off -> "off"
  }
}
