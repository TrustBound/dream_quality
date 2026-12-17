# Contributing to Dream Quality

Dream Quality checks the code of every Dream package. A wrong offense makes people stop trusting it, and a missed one lets a violation through, so every change comes with tests that show what it does. Open an issue before you add a rule, a setting or a flag, and say what it is for.

## Run the tests

1. Run `gleam test`.
2. Make sure that the line coverage is 100%. The test main fails the run below 100%.

The tests use [dream_test](https://github.com/TrustBound/dream_test). Each test has the parts Arrange, Act and Assert, makes one assertion, and compares exact values.

- Each test is its own `it`, written out. Do not make tests from a list of cases.
- A test name says what a user of the package gets, not which function runs.
- Test through the public API: `run_rules_on_file`, `run_rules_on_file_at`, `run_rules_on_package`, `run_rules` and the command line in `dream_quality/cli`. Nothing is public only for a test.
- Try to make the code fail. For a rule, test the code it must flag, the code it must accept, and the edges between them.
- Every assertion is a matcher. A custom matcher goes in its own file in `test/matchers`, and is written so that other tests can use it.
- Test data goes in `test/fixtures`.

## Add a rule

1. Find the part of the [Dream standards](https://github.com/TrustBound/dream/tree/main/docs) that the rule checks, and the heading that the rule links to.
2. Add a function in `src/dream_quality.gleam` that returns the `Rule` from `create_rule`: its name in the form `Department.Name`, a one-line description, the link and its check. Each setting is a labelled argument of the function, stored with `set_int` and read in the check with `get_int`. A rule uses only the public API that a team's own rule can use. Put the AST walk in a module under `src/dream_quality/internal/`.
3. Add the rule to `default_rules()` when every package should run it with its default settings. A rule whose number each team picks stays out, as `few_parameters` does. `nolint` comments learn the names of the default rules from there.
4. Add a test file in `test/dream_quality/` with code the rule flags, code it accepts, and the edges. Add a case for the rule's examples in the standards to the corpus in `corpus/`.
5. Add the rule to `docs/guides/rules.md`, with an example file in `test/snippets/rules/` and a test for it in `test/dream_quality/snippets_test.gleam`.
6. Run the tool on its own code with `gleam dev`, which runs this repo's standards in `dev/dream_quality_dev.gleam`. Fix what it finds; do not hide it with a `nolint` comment or an exclude.

## Write the code

Follow the [Dream naming conventions](https://github.com/TrustBound/dream/blob/main/docs/reference/naming-conventions.md). Import names unqualified, and qualify a name only when two names clash. Give each module and each function one job. Do not nest `case` expressions, and do not use `panic` or `let assert` in `src`. Keep errors typed: they become text only at the console.

## Write the docs

Every code block in the README, the guides, the doc comments and the release notes is a copy of a tested file. `gleam run -m dream_snippets` checks each block against its file.

1. Put the code in a file in `test/snippets`, and add a test for it to `test/dream_quality/snippets_test.gleam`. An example for a doc comment goes in `test/snippets/doc`, with its test in `test/dream_quality/doc_examples_test.gleam`. It is a whole file, so that it shows its imports.
2. Put a heading directly above the block. End the heading with the "Tested snippet" badge, which links to the file at the release tag, for example `https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam`. Add `#L4-L9` to the link for a part of a file.
3. In the README, add the guide badge after the tested snippet badge. It links to the section of the guide that shows the same code.
4. Give each fence a language.

## Before a commit

Run `make check`: the format check, the build with warnings as errors, the tests, the tool on its own code, the snippet check and the docs build.

A commit message has the form `feat: <name>`, `fix: <name>` or `docs: <name>`, a blank line, and then the sections `Why This Change Was Made`, `What Was Changed` and `Note to Future Engineer`.
