//// The files of a package run, and what the run reports for them.

import dream_errors.{type Error as DreamError}
import dream_quality.{
  type FileOutcome, type LintReport, type PackageFile, type QualityError,
  CheckedFile, UncheckedFile,
}

import fixtures/snapshots.{problem_messages}
import gleam/list.{map}
import gleam/result

/// The files at these paths under `root`, each one checked.
pub fn create_checked_files(
  root: String,
  paths: List(String),
) -> List(PackageFile) {
  map(paths, create_checked_file(root, _))
}

/// The file at `path` under `root`, checked.
pub fn create_checked_file(root: String, path: String) -> PackageFile {
  CheckedFile(
    read_path: root <> "/" <> path,
    report_path: path,
    skipped_rules: [],
  )
}

/// The file at `path` under `root`, read but not checked.
pub fn create_unchecked_file(root: String, path: String) -> PackageFile {
  UncheckedFile(read_path: root <> "/" <> path, report_path: path)
}

/// The report of the outcome, or its error.
pub fn get_report(
  outcome: FileOutcome,
) -> Result(LintReport, DreamError(QualityError)) {
  outcome.report
}

/// The message of each problem of the report, or the error.
pub fn get_messages(
  result: Result(LintReport, DreamError(QualityError)),
) -> Result(List(String), DreamError(QualityError)) {
  result.map(result, get_problem_messages)
}

/// The message of each problem of the report.
pub fn get_problem_messages(report: LintReport) -> List(String) {
  problem_messages(report.problems)
}
