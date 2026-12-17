//// Builds samples from inline Gleam source for the tests.
////
//// The source lives in the test file. A matcher saves it under
//// `build/test-snapshots` and runs the rules on it through the public
//// API, with the sample's path as the path of the module.

import dream_quality.{type ModuleKind, type Problem, Dev, Source, Test}
import gleam/list
import gleam/string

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
  let folder = case kind {
    Source -> ""
    Test -> "test/"
    Dev -> "dev/"
  }
  Sample(path: folder <> name <> ".gleam", source: string.join(lines, "\n"))
}

/// The messages of the problems, in order.
pub fn problem_messages(problems: List(Problem)) -> List(String) {
  list.map(problems, get_message)
}

fn get_message(problem: Problem) -> String {
  problem.message
}
