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
  few_parameters, few_paths, no_error_discard, no_nested_case,
}
import dream_quality/rules/git.{
  type Template, NeedsScope, blank_line_after_title, branch_prefix,
  commit_section_order, commit_sections, commit_title, create_template,
  create_title_form, empty_commit_section, text_before_sections,
}
import dream_quality/rules/modules.{
  Imports, PrivateFunctions, PublicFunctions, Types, no_needless_qualification,
  part_order,
}
import dream_quality/rules/names.{
  listed_verb, no_get_from_storage, no_module_prefix,
}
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
  |> add_rule(few_paths(max_paths: 2))
  |> add_rule(no_get_from_storage(storage: ["simplifile"]))
  |> add_rule(listed_verb(verbs: table_verbs, named_types: ["Rule"]))
  |> add_rule(no_needless_qualification())
  |> add_rule(
    part_order(order: [Imports, Types, PublicFunctions, PrivateFunctions]),
  )
  |> add_rule(
    commit_title(create_title_form(
      types: [
        "feat",
        "fix",
        "docs",
        "refactor",
        "test",
        "perf",
        "build",
        "ci",
        "chore",
      ],
      scope: NeedsScope,
    )),
  )
  |> add_rule(commit_sections(create_commit_template()))
  |> add_rule(commit_section_order(create_commit_template()))
  |> add_rule(empty_commit_section(create_commit_template()))
  |> add_rule(text_before_sections(create_commit_template()))
  |> add_rule(blank_line_after_title())
  |> add_rule(branch_prefix(["feature/", "fix/", "release/"], base: ["main"]))
  |> set_paths(["src", "test"])
  |> set_exclude([
    "fixtures/**", "test/fixtures/valid.gleam", "test/snippets/rules/**",
  ])
}

/// The rules of this repository that the Dream rule set does not have: at
/// most two parameters without a label, and the item of the checklist for
/// the scratch projects of the tests. The run of the Dream rule set adds
/// them too.
pub fn get_added_rules() -> List(Rule) {
  [create_parameters_rule(), fixture_projects()]
}

/// The verbs of the table of 4.1 of the Dream standards, as the Dream rule
/// set gives them to `Naming.ListedVerb`. The script that runs the Dream
/// rule set stops when they differ.
const table_verbs = [
  "create_*", "build_*", "get_*", "walk_*", "find_*", "count_*", "compare_*",
  "set_*", "add_*", "remove_*", "omit_*", "trim_*", "sort_*", "apply_*",
  "split_*", "join_*", "parse_*", "format_*", "serialize_*", "deserialize_*",
  "is_*", "has_*", "validate_*", "require_*", "match_*", "route_*", "handle_*",
  "recover_from_*", "authenticate_*", "authorize_*", "start_*", "run_*",
  "stop_*", "shutdown_*", "init_*", "load_*", "save_*", "print_*", "store_*",
  "restore_*", "delete_*", "copy_*", "*_to_*",
]

/// The headings of the text of a commit, from rule 12.1.
fn create_commit_template() -> Template {
  create_template(headings: [
    "## Why This Change Was Made", "## What Was Changed",
    "## Note to Future Engineer",
  ])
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
