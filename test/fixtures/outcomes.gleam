//// Turns the outcomes of a package run into lines a test can compare.

import dream_errors
import dream_standards.{type FileOutcome, type Offense}
import dream_standards/severity
import gleam/list

/// One line for each offense, `path rule severity: message`, and one line
/// for each file that could not be read or parsed, `read_path: message`, in
/// the order of the files.
pub fn format_outcomes(outcomes: List(FileOutcome)) -> List(String) {
  list.flat_map(outcomes, format_outcome)
}

fn format_outcome(outcome: FileOutcome) -> List(String) {
  case outcome.report {
    Ok(report) -> list.map(report.offenses, format_offense)
    Error(error) -> [outcome.read_path <> ": " <> dream_errors.message(error)]
  }
}

fn format_offense(offense: Offense) -> String {
  offense.path
  <> " "
  <> offense.rule
  <> " "
  <> format_severity(offense.severity)
  <> ": "
  <> offense.message
}

fn format_severity(chosen: severity.Severity) -> String {
  case chosen {
    severity.Error -> "error"
    severity.Warn -> "warn"
    severity.Off -> "off"
  }
}
