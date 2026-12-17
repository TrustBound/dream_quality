//// The standards of this repository: each optional rule of the tool, over
//// `src` and `test`. Two places break the rules on purpose and step out of
//// the run: one fixture for the engine tests, and the rule examples of the
//// docs, which show code that each rule reports.
////
//// Run it with `gleam run -m our_standards`. Paths on the command line
//// replace the paths here, so `gleam run -m our_standards -- src` checks
//// only `src`.

import dream_quality/command.{run_command}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_exclude, set_paths,
}

pub fn main() -> Nil {
  run_command(get_standards())
}

/// The standards, for `main` and for the test that checks the repository.
pub fn get_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(no_error_discard())
  |> add_rule(no_module_prefix())
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> set_paths(["src", "test"])
  |> set_exclude(["test/fixtures/valid.gleam", "test/snippets/rules/**"])
}
