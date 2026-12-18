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

## Add an optional rule

An optional rule checks something that many teams want, with no link and no why of its own. A team adds those with `set_link` and `set_why`.

1. Add a function to a module under `src/dream_quality/rules/`, such as `rules/code.gleam` or `rules/names.gleam`, that returns the `Rule` from `create_rule`: its name in the form `Department.Name`, a one-line description and its check. Each setting is a labelled argument of the function, stored with `set_int` and read in the check with `get_int`. A rule uses only the public API that a team's own rule can use. Put a long AST walk in a module under `src/dream_quality/internal/`.
2. Add a group for the rule to the test file of its module, such as `test/dream_quality/rules/code_test.gleam` for a rule in `rules/code.gleam`. Give the group code the rule reports, code it accepts, and the edges.
3. Add the rule to the list in `docs/rules.md`, in the table and with a section of its own. Say when a team wants the rule, and when a team does not. A test fails when the list misses a rule. Add an example file in `test/snippets/rules/` and a test for it in `test/dream_quality/snippets_test.gleam`.
4. Add the rule to `dev/our_standards.gleam`, and run the tool on its own code with `gleam run -m our_standards`. Fix what it finds; do not hide it with a `nolint` comment or an exclude.

## Write the code

Name a function by what it does, with a verb such as `get_`, `create_`, `set_` or `is_`, and do not repeat the module name in it. Import names unqualified, and qualify a name only when two names clash. Give each module and each function one job. Do not nest `case` expressions, and do not use `panic` or `let assert` in `src`. Keep errors typed: they become text only at the console.

## Write the docs

Every code block in the README, the guides, the doc comments and the release notes is a copy of a tested file. `gleam run -m dream_snippets` checks each block against its file.

1. Put the code in a file in `test/snippets`, and add a test for it to `test/dream_quality/snippets_test.gleam`. An example for a doc comment goes in `test/snippets/doc`, with its test in `test/dream_quality/doc_examples_test.gleam`. It is a whole file, so that it shows its imports.
2. Put a heading directly above the block. End the heading with the "Tested snippet" badge, which links to the file at the release tag, for example `https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam`. Add `#L4-L9` to the link for a part of a file.
3. In the README, add the guide badge after the tested snippet badge. It links to the section of the guide that shows the same code.
4. Give each fence a language.

## Before a commit

Run `make check`: the format check, the build with warnings as errors, the tests, the tool on its own code, the snippet check and the docs build.

A commit message has the form `feat: <name>`, `fix: <name>` or `docs: <name>`, a blank line, and then the sections `Why This Change Was Made`, `What Was Changed` and `Note to Future Engineer`.
