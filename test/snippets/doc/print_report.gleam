import dream_quality/command.{run_standards}
import dream_quality/reporter.{create_terminal_reporter, format_result}
import dream_quality/result.{get_exit_code}
import dream_quality/standards.{type Standards}
import gleam/io.{println}

/// Runs the standards, prints the report that the command prints, and gives
/// the exit code of the run, so that the program can go on with other work.
pub fn print_report(standards: Standards) -> Int {
  let run = run_standards(standards)
  println(format_result(create_terminal_reporter(), run))
  get_exit_code(run)
}
