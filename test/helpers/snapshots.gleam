//// Builds module snapshots from inline Gleam source for the tests.
////
//// Unit tests have no external dependencies: the source lives in the test
//// file, is parsed with glance, and is wrapped in a ModuleSnapshot. Rules
//// see exactly that.

import dream_standards.{type ModuleSnapshot, ModuleSnapshot}
import glance
import gleam/list
import gleam/string

/// Parses the lines as one Gleam module and wraps it in a snapshot named
/// `test`, kind Source, path `test.gleam`.
pub fn snapshot_from_lines(lines: List(String)) -> ModuleSnapshot {
  let source = string.join(lines, "\n")
  let assert Ok(ast) = glance.module(source)
  ModuleSnapshot(
    path: "test.gleam",
    name: "test",
    kind: dream_standards.Source,
    source: source,
    ast: ast,
  )
}

/// The messages of the offenses, in order.
pub fn offense_messages(
  offenses: List(dream_standards.Offense),
) -> List(String) {
  list.map(offenses, fn(offense) { offense.message })
}
