//// Builds samples from inline Gleam source for the tests.
////
//// The source lives in the test file. A matcher runs the rules on it in
//// memory through the public API, with the sample's path as the path of
//// the module.

import dream_quality.{type ModuleKind, type Problem, Dev, Source, Test}
import dream_quality/sample.{type Sample as KitSample, create_sample}
import gleam/list.{map}
import gleam/string.{join}

/// Gleam source with the path that the run gives it.
pub type Sample {
  Sample(path: String, source: String)
}

/// The lines as one Gleam module named `test`, under no `src`, `test` or
/// `dev` folder, so its kind is source.
pub fn create_snapshot(lines: List(String)) -> Sample {
  create_snapshot_with("test", Source, lines)
}

/// The lines as one Gleam module with the given module name and kind.
pub fn create_snapshot_with(
  name name: String,
  kind kind: ModuleKind,
  lines lines: List(String),
) -> Sample {
  Sample(path: get_folder(kind) <> name <> ".gleam", source: join(lines, "\n"))
}

/// The messages of the problems, in order.
pub fn problem_messages(problems: List(Problem)) -> List(String) {
  map(problems, get_message)
}

/// The lines as a sample of the test kit: one module named `test`, under
/// no `src`, `test` or `dev` folder, so its kind is source.
pub fn create_kit_sample(lines: List(String)) -> KitSample {
  create_kit_sample_with(name: "test", kind: Source, lines:)
}

/// The lines as a sample of the test kit, with the given module name and
/// kind.
pub fn create_kit_sample_with(
  name name: String,
  kind kind: ModuleKind,
  lines lines: List(String),
) -> KitSample {
  let snapshot = create_snapshot_with(name:, kind:, lines:)
  create_sample(path: snapshot.path, source: snapshot.source)
}

fn get_folder(kind: ModuleKind) -> String {
  case kind {
    Source -> ""
    Test -> "test/"
    Dev -> "dev/"
  }
}

fn get_message(problem: Problem) -> String {
  problem.message
}
