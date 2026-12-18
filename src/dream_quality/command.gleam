//// The command of a package. A module in `dev/` builds the standards of the
//// team and gives them to `run_command_line`, and the team runs it with
//// `gleam run -m <module>`. `run_standards` runs the same check in a
//// program, and gives the result in place of the report.

import dream_quality/internal/cli/command_line
import dream_quality/internal/cli/program.{run_program}
import dream_quality/result.{type RunResult}
import dream_quality/standards.{type Standards}

/// Runs the command line with the rules and the settings of `standards`, over
/// the plain arguments of the program.
///
/// Returns nothing. It prints the report and halts with the exit code of the
/// run: 0 when the run is clean, or has only warnings with `warn_fails` off; 1
/// for a problem that fails the run; 2 when no rule that checks the code is on, for a rule or
/// path problem, and for a file that cannot be read or parsed. The tests
/// run it in a new BEAM, because it ends the program.
///
/// ### Run the standards of your team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/team_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{set_severity}
/// import dream_quality/command.{run_command_line}
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/rules/names.{no_module_prefix}
/// import dream_quality/severity.{Warn}
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude,
/// }
/// import snippets/no_float_total.{no_float_total}
///
/// /// The command of the package: `gleam run -m our_standards`. It runs the
/// /// standards of the team, prints the report, and exits with the code of
/// /// the run.
/// pub fn main() -> Nil {
///   run_command_line(get_team_standards())
/// }
///
/// /// What this team picked: a rule of its own, and two optional rules, one
/// /// of them as a warning. The fixtures are left out of the package.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_float_total())
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> add_rule(no_module_prefix() |> set_severity(Warn))
///   |> set_exclude(["test/fixtures/**"])
/// }
/// ```
pub fn run_command_line(standards: Standards) -> Nil {
  run_program(standards)
}

/// Runs the rules with the settings of `standards`, as the command does
/// with no argument, and returns the result. Use it to work with the result
/// in a program: send the problems to another system, or check which files
/// the `set_paths` and `set_exclude` of the standards, and the `set_include`
/// and `set_exclude` of a rule, cover.
///
/// Returns the result of the run. It prints nothing, writes no file and
/// does not end the program. A wrong rule, a wrong pattern, or no rule that
/// checks the code is a diagnostic in the result, and `get_exit_code` then
/// gives 2, as the command does.
///
/// ### Find the files with problems <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/problem_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Problem}
/// import dream_quality/command.{run_standards}
/// import dream_quality/result.{get_problems}
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{add_rule, create_standards, set_root}
/// import gleam/list.{map, unique}
///
/// /// The files where the standards of the team find a problem in the package
/// /// at `root`, for a dashboard of the team. It runs the same check as the
/// /// command, prints nothing and does not end the program.
/// pub fn run_problem_files(root root: String) -> List(String) {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> set_root(root)
///   |> run_standards
///   |> get_problems
///   |> map(get_problem_path)
///   |> unique
/// }
///
/// fn get_problem_path(problem: Problem) -> String {
///   problem.path
/// }
/// ```
pub fn run_standards(standards: Standards) -> RunResult {
  command_line.run_standards(standards)
}
