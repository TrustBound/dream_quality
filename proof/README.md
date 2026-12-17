# Proof runs

The tool was run on two codebases, and the output of each run was saved here.
A CLI test that checks for a clean run is not the same as a recorded run.
These files are the record. Paths in them are relative to the folder that was
checked.

## dream_standards on itself

```console
gleam dev -- .
```

`gleam dev` runs this repo's own standards, in `dev/dream_standards_dev.gleam`:
the default rules and `few_parameters(max_unlabelled: 2)`. Saved in
`dream_standards.txt`. Exit code 2: 34 offenses and 2 diagnostics.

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
gleam run -m dream_standards -- path/to/dream_postgres
```

Run on a dream_postgres checkout at commit `9a781e5`, saved in
`dream_postgres.txt`. Exit code 1: 49 offenses, no diagnostics. dream_postgres
was checked with the built-in command, so the run uses the default rules:
every rule at error severity.

The breakdown:

* 24 `Naming.NoModulePrefix`: public functions whose names start with the
  module's last segment, such as `codec_name` in module `codec`, `table_name`
  in module `table` and `pool_name_to_hidden` in module `pool`. The module is
  the namespace, so the prefix repeats what the import already says. Private
  functions are not checked, and a conversion named `{module}_to_{other}` whose
  first argument is the module's own type is allowed.
* 23 `Lint.NoErrorReasonDiscard`: clauses that recover and drop the reason,
  such as `Error(_error) -> replace(state, held)`, `Error(_) -> []` and
  `Error(_timeout) -> Error("no ... within 5 seconds")`. Each one has a
  concrete error type (`CancelFailure`, a transport error, a query error), so
  the reason could be bound.
* 1 `Lint.NoErrorDiscard`: `session.gleam:158`, `Error(_loss_or_refusal) ->
  Nil` with a concrete error type. The failure is dropped completely.
* 1 `Lint.NoNestedCase`: `run_in_rolled_back_transaction.gleam:48`, a case
  inside a clause body.

False positives: none. These cases were checked by name:

* A `Result(a, Nil)` has no reason to bind, and `Error(Nil)` is the way to
  match it. No offense is on such a result. Every flagged clause has a concrete
  error type, checked at `deadline_expiry.gleam:53`
  (`Result(Nil, CancelFailure)`), `message_loop.gleam:100`,
  `session.gleam:158`, and the others.
* Clause alternatives (`Ok(Nil) | Error(_broken) -> ...`) are flagged for each
  pattern, as the rule says: case-clause patterns at any depth.
* Clauses with more than one subject (`Error(_not_uuid), Ok(#(first, rest)) ->
  ...` in `normalize.gleam`) are flagged on the Error pattern, as the rule says.
* The offenses in the tests (`test/driver`, `test/matchers`, `test/snippets`,
  `test/fixtures`) have the same shapes as the ones in the source. The rules
  apply to tests, and dream_postgres sets no exclude.

## What the proofs found

The first runs found two bugs, both fixed:

* `normalize_path` dropped the leading slash of an absolute target, so an
  absolute path was checked as a relative one and missed. The canonical form
  now keeps the leading slash.
* The Erlang entry point sent its output through the default encoding of the
  user group, which encoded the tool's UTF-8 bytes a second time: `café.gleam`
  came out as `cafÃ©.gleam`. The group now uses latin1, and the bytes go out as
  the tool made them.
