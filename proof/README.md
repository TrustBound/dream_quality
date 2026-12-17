# Proof runs

The tool was run on two codebases, and the output of each run was saved here.
A CLI test that checks for a clean run is not the same as a recorded run.
These files are the record. Paths in them are relative to the folder that was
checked.

## dream_quality on itself

```console
gleam dev -- .
```

`gleam dev` runs this repo's own standards, in `dev/dream_quality_dev.gleam`:
the default rules and `few_parameters(max_unlabelled: 2)`. Saved in
`dream_quality.txt`. Exit code 2: 34 offenses and 2 diagnostics.

The 2 diagnostics come from the fixtures that are there to fail the parse:
`fixtures/bad.gleam` and `fixtures/cli/broken.gleam`. The 34 offenses are all
in the fixture and corpus trees: `fixtures/good.gleam`, `fixtures/cli` (café,
pool, same_line, sub/a, sub/b, taste, twin), and 23 in `corpus/snippets`.

20 of the corpus offenses are `Functions.FewParameters`. The corpus copies the
examples of the Dream docs, and a Dream controller takes `request`, `context`
and `services` without labels: three parameters, one more than this repo
allows. The Dream API design guide asks to look again only above three
arguments after the subject, so the number 2 is this repo's choice, not the
default of the rule. The other three corpus offenses are the bad form and its fix shown in one
range in `contributing_testing_standards.gleam`, and the permission check in
`naming_auth.gleam`.

The repository's own check, `gleam dev` with no arguments over the paths
`src` and `test`, is clean: 0 offenses, exit 0, with every rule on. The
parameter rule found 78 functions in `src` and `test` with three or more
parameters without a label when it was turned on. Each one now has labels.

False positives: none. Every offense is in a file whose violations are there
on purpose.

## dream_postgres

```console
gleam run -m dream_quality -- path/to/dream_postgres
```

Run on a dream_postgres checkout at commit `9a781e5`, saved in
`dream_postgres.txt`. Exit code 1: 38 offenses, no diagnostics. dream_postgres
was checked with the built-in command, so the run uses the default rules:
every rule at error severity.

The breakdown:

* 22 `Naming.NoModulePrefix`: public functions whose names start with the
  module's last segment and have no `_to_`, such as `codec_name` in module
  `codec` and `table_name` in module `table`. The module is the namespace, so
  the prefix repeats what the import already says. Private functions are not
  checked.
* 15 `Lint.NoErrorDiscard`: a pattern that drops the reason in a `case`
  directly on a call, such as `Error(_error) -> replace(state, held)` and
  `Error(_loss_or_refusal) -> Nil`. Three of them are a `_` next to `Ok(..)`,
  which the earlier rules did not find: `pool_member.gleam:284` and
  `answer_user_seven.gleam:26` drop the reason of a failed call, and
  `scram.gleam:403` drops the `Error(Nil)` of `int.parse`, which 6.1 asks to
  write out.
* 1 `Lint.NoNestedCase`: `run_in_rolled_back_transaction.gleam:48`, a case
  inside a clause body.

False positives: none. Each report was checked against the Dream Ecosystem
Standards. An earlier run had 49 offenses. The rules now claim less, so these
are gone:

* 12 dropped reasons in a `case` on a name, such as `case found { Error(_)
  -> ... }`. A name can keep the reason, so the rule cannot be sure.
* 2 names with `_to_`: `pool_name_to_hidden` in module `pool` and
  `listener_name_to_hidden` in module `listener`. The
  rule cannot see if the first argument has the type of the module.

## What the proofs found

The first runs found two bugs, both fixed:

* `normalize_path` dropped the leading slash of an absolute target, so an
  absolute path was checked as a relative one and missed. The canonical form
  now keeps the leading slash.
* The Erlang entry point sent its output through the default encoding of the
  user group, which encoded the tool's UTF-8 bytes a second time: `café.gleam`
  came out as `cafÃ©.gleam`. The group now uses latin1, and the bytes go out as
  the tool made them.
