import dream_quality.{default_rules, few_parameters}
import dream_quality/cli.{type CliOutcome}
import dream_quality/standards.{add_rule, create_standards}

/// Runs the default rules and the parameter rule over `src`, as a test of
/// a package's own command can.
pub fn run_src() -> CliOutcome {
  let standards =
    create_standards(default_rules())
    |> add_rule(few_parameters(max_unlabelled: 2))
  cli.run_with(["src"], standards)
}
