import dream_standards.{
  default_rules, few_parameters, no_module_prefix, set_severity,
}
import dream_standards/cli.{type CliOutcome}
import dream_standards/severity.{Warn}
import dream_standards/standards.{
  type Standards, add_rule, create_standards, set_exclude, set_rule,
}
import snippets/all_files_rule.{tested_module}

/// The package's own command: `gleam run -m team_standards`. It runs the
/// team's standards, prints the report, and exits with the code of the run.
pub fn main() -> Nil {
  cli.run_command(get_team_standards())
}

/// The same run as a function, for a test: the outcome holds the exit code
/// and the output.
pub fn run_team_rules(arguments: List(String)) -> CliOutcome {
  cli.run_with(arguments, get_team_standards())
}

/// The default rules with one of them made a warning, the parameter rule
/// and the team's own rule added, and the fixtures left out of the package.
/// `set_rule` changes a rule that is there; `add_rule` adds a new one.
fn get_team_standards() -> Standards {
  create_standards(default_rules())
  |> set_rule(no_module_prefix() |> set_severity(Warn))
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> add_rule(tested_module())
  |> set_exclude(["test/fixtures/**"])
}
