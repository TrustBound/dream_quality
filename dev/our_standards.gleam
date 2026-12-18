//// The standards of this repository: four rules of the tool, over `src`
//// and `test`: no nested case, no discarded error, no module prefix, and
//// at most two parameters without a label. Two places break the rules on purpose and step out of
//// the run: one fixture for the engine tests, and the rule examples of the
//// docs, which show code that each rule reports.
////
//// This is the short list, for the runs that have no checkout of the rule
//// package dream_standards: `make check`, the tests, and the jobs of CI
//// that build and test. It writes no document. The full check is the
//// Dream rule set, with `sh scripts/check-dream-standards.sh`: that run
//// adds `get_added_rules` of this module, and writes the section of
//// `AGENTS.md` and the checklist of the template of a pull request. The
//// workflow Standards runs it on each pull request.
////
//// Run it with `gleam run -m our_standards`. Paths on the command line
//// replace the paths here, so `gleam run -m our_standards -- src` checks
//// only `src`.

import dream_quality.{type Rule, ByReader, create_rule, set_include}
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_exclude, set_paths,
}

pub fn main() -> Nil {
  run_command_line(create_dream_quality_standards())
}

/// The standards, for `main` and for the test that checks the repository.
pub fn create_dream_quality_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(no_error_discard())
  |> add_rule(no_module_prefix())
  |> add_rule(create_parameters_rule())
  |> set_paths(["src", "test"])
  |> set_exclude(["test/fixtures/valid.gleam", "test/snippets/rules/**"])
}

/// The rules of this repository that the Dream rule set does not have: at
/// most two parameters without a label, and the item of the checklist for
/// the scratch projects of the tests. The run of the Dream rule set adds
/// them too.
pub fn get_added_rules() -> List(Rule) {
  [create_parameters_rule(), fixture_projects()]
}

fn create_parameters_rule() -> Rule {
  few_parameters(max_unlabelled: 2)
}

/// An item of the checklist: each scratch package or repository of a test
/// comes from `test/fixtures/projects.gleam`. No check by a tool can prove
/// it, because a test can make a folder or start a shell in many ways.
fn fixture_projects() -> Rule {
  create_rule(
    name: "Tests.FixtureProjects",
    description: "A test gets each scratch project from test/fixtures/projects.gleam.",
    check: ByReader(
      steps: [
        "In each file under test/ that you changed, find each git init, each gleam.toml that a test writes, and each folder that a test makes for a package or a repository.",
        "For each one, find the helper of test/fixtures/projects.gleam that made the folder of the test.",
        "Find each commit hash that an assertion names as text.",
      ],
      good: "Each folder of a project comes from a helper of test/fixtures/projects.gleam. A test writes only the files that it checks in its own folder. No assertion names a commit hash.",
      fix: "Use a helper of test/fixtures/projects.gleam, or add one there with its state. Read a hash from the repository with read_commit.",
    ),
  )
  |> set_include(["test/**"])
}
