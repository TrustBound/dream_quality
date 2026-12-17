import dream_quality.{type LintReport, type Offense, byte_to_position}
import gleam/list

/// Gives the line and the column of each offense in a report.
pub fn get_positions(report: LintReport) -> List(#(Int, Int)) {
  list.map(report.offenses, get_position(_, report.source))
}

fn get_position(offense: Offense, source: String) -> #(Int, Int) {
  byte_to_position(source, offense.span.start)
}
