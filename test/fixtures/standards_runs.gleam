//// Runs of `run_standards`, with the text of a reporter and the exit code,
//// in the form of what the command prints.

import dream_quality/command.{run_standards}
import dream_quality/reporter.{
  type Reporter, create_terminal_reporter, format_result,
}
import dream_quality/result.{get_exit_code}
import dream_quality/standards.{type Standards}
import fixtures/commands.{type Printed, Printed}

/// Runs the standards, and gives the text of the terminal reporter and the
/// exit code.
pub fn run_with_terminal(standards: Standards) -> Printed {
  run_with_reporter(standards, create_terminal_reporter())
}

/// Runs the standards, and gives the text of `reporter` and the exit code.
pub fn run_with_reporter(standards: Standards, reporter: Reporter) -> Printed {
  let run = run_standards(standards)
  Printed(
    exit_code: get_exit_code(run),
    output: format_result(reporter, run),
    errors: "",
  )
}
