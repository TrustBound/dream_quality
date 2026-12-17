import dream_quality.{type LintReport, type Problem, byte_to_position}
import gleam/list.{map}

/// Gives the line and the column of each problem in a report.
pub fn get_positions(report: LintReport) -> List(#(Int, Int)) {
  map(report.problems, get_position(_, report.source))
}

fn get_position(problem: Problem, source: String) -> #(Int, Int) {
  byte_to_position(source, problem.span.start)
}
