# Contributing to Dream Quality

Teams use Dream Quality to check their code against their standards. A wrong problem makes people stop trusting it, and a missed one lets a problem through, so every change comes with tests that show what it does. Open an issue before you add a rule, a setting or a flag, and say what it is for.

## Run the tests

1. Run `gleam test`.
2. Make sure that the line coverage is 100%. The test main fails the run below 100%.

The tests use [dream_test](https://github.com/TrustBound/dream_test). Until Dream Test 3.1.0 is on Hex, `gleam.toml` names one commit of its `main` branch as a Git development dependency, because the tests need `dream_test/vm` from 3.1.0. At the release of Dream Quality, this becomes the Hex version `>= 3.1.0`. Each test has the parts Arrange, Act and Assert, makes one assertion, and compares exact values.

- Each test is its own `it`, written out. Do not make tests from a list of cases.
- A test name says what a user of the package gets, not which function runs.
- Test through the public API, as a user does. Nothing is public only for a test.
  - What a rule reports: the test kit, `sample.run_rule`.
  - Settings, paths, patterns, inputs, text rules, the root and the search for the package: `command.run_standards`.
  - The text of a reporter, when no flag changes it: `run_standards`, then `reporter.format_result`.
  - Arguments, flags, `explain`, `init`, `fix`, the printed output and the exit code: the command itself in a new BEAM, through `dream_test/vm`. The command ends the program, so it cannot run in the BEAM of the tests. `test/fixtures/commands.gleam` has the functions that start it.
- Each public module has one test file, `test/dream_quality/<module>_test.gleam`. Helper functions go in `test/fixtures`, not in a test file.
- Try to make the code fail. For a rule, test the code it must flag, the code it must accept, and the edges between them.
- Every assertion is a matcher. A custom matcher goes in its own file in `test/matchers`, and is written so that other tests can use it.
- Test data goes in `test/fixtures`.

## Fixture projects

Many tests need a package or a Git repository on disk. Each one comes from a helper of `test/fixtures/projects.gleam`. That module is the only place in `test/` that runs `git init` or writes a `gleam.toml` for a new project.

### The helpers

Each helper makes a new folder under `build/` with the name that the test gives, and returns its path. The name must be one that no other test uses.

| Helper | What the test gets |
| --- | --- |
| `create_package_with(name, files)` | the package `<name>` in `build/test-cli-<name>`, with these files |
| `create_package(name)` | the package `<name>` in `build/test-config/<name>`, with an empty `src` |
| `create_config_package(name)`, `create_warn_package(name)` | the packages of the tests of the settings and of `warn_fails` |
| `create_init_folder(name)` and the other `create_*_folder` and `create_*_project` helpers | the packages of the tests of `init` |
| `create_fix_package`, `create_outside_package`, `create_linked_package`, `create_named_link_package`, `create_git_linked_package` | the packages of the tests of `fix`, with path or Git dependencies when the test needs them |
| `start_repository(root)` | the package becomes a Git repository on `main`, with one commit of its files |
| `start_empty_repository(root, branch:)` | the package becomes a Git repository on `branch`, with no commit |
| `commit_package(root)` | the package becomes a Git repository on `main`, with one commit `Start` |
| `create_comment_repository(name, hook:, message:)` | a repository whose commit-msg hook runs the command `message` |
| `create_hooked_repository(name)` | a copy of the hook template, with the hooks and a built private folder |
| `create_project_folder(path)` | an empty folder, for a test that writes a whole repository with packages in folders |
| `create_package_toml(root, name:)` | a `gleam.toml` in `root` with only `name = "<name>"`, for a package in a folder of a repository |
| `create_locked_tree()`, `create_pkgmix()` | the packages with folders that cannot be read, of the tests of the walk |
| the shell functions `create_remote <path>` and `start_empty_repository <branch>` in `run_steps` of the hook tests | a bare repository as a remote, and a repository with no commit |

Inside its own folder, a test may write the files that it checks, and make the commits and branches that it checks. A `gleam.toml` whose content is the thing under test stays in its test.

### The states

`create_project_states` runs one time, in the test main, before the first test. It deletes the folders of an earlier run, then makes the states that the helpers copy. A helper never deletes a folder: when its folder is there, two tests use the same name, and the helper fails the test.

| State | Folder | What it holds | Copied by |
| --- | --- | --- | --- |
| `empty-repository` | `build/projects.noindex/empty-repository` | the `.git` folder that `git init --initial-branch=main` makes, with no settings of this computer and no commit | `start_repository`, `start_empty_repository`, `commit_package` |
| the hook template | `build/hooks.noindex/test-hook-template` | a package with the source of the tool in `dev/`, its dependencies from Hex at the versions of the root `manifest.toml`, the hooks, one commit, and a private folder that the hooks built | `create_hooked_repository` |

The other helpers write their few files directly, because a copy takes as long as the write.

Add a state only when a group of tests needs the same project, the project costs more to make than to copy, and a test cannot make it in its own folder. Make it in `create_project_states` or in the `before_all` of its suite, one time for each run, with no settings of this computer and the fixed author of the tests. Add it to the table above.

### What the tests never do

- **Fetch anything.** The hook template takes each package from Hex at the exact version of the root `manifest.toml`, from the cache of Gleam that the download of the root package filled. A dependency of the root from Git or a path goes into `dev/` of the template. So a new version of a dependency changes only the root `gleam.toml` and `manifest.toml`, and nothing in `test/`.
- **Name a commit hash.** The same steps give another hash with another version of Git. An assertion that needs a hash reads it from the repository, with `read_commit`.
- **Make a scratch project another way.** No `git init`, no new `gleam.toml`, no folder for a project made by hand, outside `test/fixtures/projects.gleam`. Add a helper there instead.

## Add an optional rule

An optional rule checks something that many teams want, with no link and no why of its own. A team adds those with `set_link` and `set_why`.

1. Add a function to a module under `src/dream_quality/rules/`, such as `rules/code.gleam` or `rules/names.gleam`, that returns the `Rule` from `create_rule`: its name in the form `Department.Name`, a one-line description and its check. Each setting is a labelled argument of the function, stored with `set_int` and read in the check with `get_int`. A rule uses only the public API that a team's own rule can use. Put a long AST walk in a module under `src/dream_quality/internal/`.
2. Add a group for the rule to the test file of its module, such as `test/dream_quality/rules/code_test.gleam` for a rule in `rules/code.gleam`. Give the group code the rule reports, code it accepts, and the edges.
3. Add the rule to the list in `docs/rules.md`, in the table and with a section of its own. Say when a team wants the rule, and when a team does not. A test fails when the list misses a rule. Add an example file in `test/snippets/rules/` and a test for it in `test/dream_quality/snippets_test.gleam`.
4. Add the rule to `dev/our_standards.gleam`, and run the tool on its own code with `make lint`. Fix what it finds; do not hide it with a `nolint` comment or an exclude.

## Write the code

Name a function by what it does, with a verb such as `get_`, `create_`, `set_` or `is_`, and do not repeat the module name in it. Import names unqualified, and qualify a name only when two names clash. Give each module and each function one job. Do not nest `case` expressions, and do not use `panic` or `let assert` in `src`. Keep errors typed: they become text only at the console.

## Write the docs

Every code block in the README, the guides, the doc comments and the release notes is a copy of a tested file. `gleam run -m dream_snippets` checks each block against its file.

1. Put the code in a file in `test/snippets`, and add a test for it to `test/dream_quality/snippets_test.gleam`. An example for a doc comment goes in `test/snippets/doc`, with its test in `test/dream_quality/doc_examples_test.gleam`. It is a whole file, so that it shows its imports.
2. Put a heading directly above the block. End the heading with the "Tested snippet" badge, which links to the file at the release tag, for example `https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam`. Add `#L4-L9` to the link for a part of a file.
3. In the README, add the guide badge after the tested snippet badge. It links to the section of the guide that shows the same code.
4. Give each fence a language.

## Check the standards

This repository follows the Dream rule set: the rules of the package `dream_standards`, and the two rules that this repository adds, `Functions.FewParameters` and the item of the checklist `Tests.FixtureProjects`, from `get_added_rules` of `dev/our_standards.gleam`. Two runs check it.

- `sh scripts/check-standards.sh` runs the whole rule set on this checkout, as the workflow Standards does. It gets `dream_standards` into `build/dream_standards` at the ref that `scripts/dream-standards-ref` names, and runs `scripts/check-dream-standards.sh` with `check`. This run alone writes the section of `AGENTS.md` and the checklist of `.github/pull_request_template.md`, so both hold every rule and every item. To repair the problems that have a safe fix, run `sh scripts/check-dream-standards.sh build/dream_standards fix`.
- `make lint` runs only the short list of `dev/our_standards.gleam`. Each rule of the short list is set as in the Dream rule set: the script stops when one differs. It writes no document. It is for the runs that have no checkout of `dream_standards`: the pre-commit hook, the tests, and the build and test jobs of CI.

Two files name what the checks use, one value each:

- `scripts/dream-standards-ref`: the ref of the rule package `dream_standards`, a branch now and a released version later.
- `scripts/base-branch`: the branch of this repository that a check starts from, `release/0.1.0` now and `main` after the release.

Both runs use `check` with the base `origin/<branch>`, where `<branch>` is the line of `scripts/base-branch`. So they count the commits of the branch from that base, and not the older commits of the repository. On each pull request, the workflow Standards checks out `dream_standards` at the same ref, and runs the script with `check`: every rule of the Dream rule set, the boxes of the checklist, and whether `AGENTS.md` and the template are up to date. Commit the documents that the script writes.

Run `make hooks` one time in your checkout. The pre-commit hook runs the short list, and the pre-push hook runs `sh scripts/check-standards.sh` too, and stops the push when it finds a problem.

## Before a commit

Run `make check`: the format check, the build with warnings as errors, the tests, the short list of the standards, the snippet check, the docs build, and the whole Dream rule set. It must report no problem.

A commit message has the form `feat: <name>`, `fix: <name>` or `docs: <name>`, a blank line, and then the sections `Why This Change Was Made`, `What Was Changed` and `Note to Future Engineer`.
