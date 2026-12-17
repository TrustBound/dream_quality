//// This repo's own standards: the default rules and the parameter rule,
//// over `src` and `test`. Two places hold violations on purpose and step
//// out of the run: one fixture for the engine tests, and the rule examples
//// of the docs, which show code that each rule flags.
////
//// Run it with `gleam dev`. Command line paths replace the paths here, so
//// `gleam dev -- src` lints only `src`.

import dream_standards.{default_rules, few_parameters}
import dream_standards/cli
import dream_standards/standards.{type Standards}

/// Runs this repo's standards from the command line.
pub fn main() -> Nil {
  cli.run_command(get_standards())
}

/// This repo's standards.
pub fn get_standards() -> Standards {
  standards.create_standards(default_rules())
  |> standards.add_rule(few_parameters(max_unlabelled: 2))
  |> standards.set_paths(["src", "test"])
  |> standards.set_exclude([
    "test/fixtures/valid.gleam",
    "test/snippets/rules/**",
  ])
}
