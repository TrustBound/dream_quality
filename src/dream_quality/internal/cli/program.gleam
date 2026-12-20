//// The process of the command: it reads the plain arguments, runs the
//// command line, prints the output, and halts with the exit code of the
//// run. The halt is a direct call of `erlang:halt` in this Gleam module, so
//// a test that runs the command in a new BEAM counts its lines.

import dream_quality/internal/cli/command_line.{type CliOutcome, run_with}
import dream_quality/internal/cli/init.{run_init}
import dream_quality/standards.{type Standards, create_standards}

/// Runs the command line with `standards` over the plain arguments of the
/// program, prints the output, and halts with its exit code.
pub fn run_program(standards: Standards) -> Nil {
  finish(run_with(get_arguments(), standards))
}

/// `gleam run -m dream_quality`: the word `init` writes the first standards
/// of a package. Any other line runs the command with no rule that checks
/// the code, which says how to add one.
pub fn run_main() -> Nil {
  case get_arguments() {
    ["init", ..rest] -> finish(run_init(rest, "."))
    _ -> run_program(create_standards())
  }
}

fn finish(outcome: CliOutcome) -> Nil {
  print_output(outcome.output)
  halt(outcome.exit_code)
}

@external(erlang, "dream_quality_main", "get_arguments")
fn get_arguments() -> List(String)

@external(erlang, "dream_quality_main", "print_output")
fn print_output(output: String) -> Nil

@external(erlang, "erlang", "halt")
fn halt(exit_code: Int) -> Nil
