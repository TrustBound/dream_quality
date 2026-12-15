# Proof runs

The tool run standalone on two codebases, with the outputs saved as they
were produced. A CLI test asserting cleanliness is not the same as a
recorded run; these files are the record.

## dream_standards on itself

```console
gleam run -m dream_standards -- .
```

Saved in `dream_standards.txt`. Exit code 2: 10 offenses and 2 diagnostics.

The 2 diagnostics are the fixtures that exist to fail the parse:
`fixtures/bad.gleam` and `fixtures/cli/broken.gleam`. The 10 offenses are
all in the fixture and corpus trees that carry deliberate violations:
`fixtures/cli` (café, pool, same_line, sub/a, taste, twin) and
`corpus/snippets/contributing_testing_standards.gleam`. The repo's own
gate — the no-argument run over the configured paths `src` and `test` — is
clean: 0 offenses, exit 0.

False positives: none. Every offense sits in a file whose violations are
deliberate.

## dream_postgres

```console
gleam run -m dream_standards -- /path/to/dream_postgres
```

Run against `dream_postgres-drm-213` (the DRM-213 worktree), saved in
`dream_postgres.txt`. Exit code 1: 79 offenses, no diagnostics. dream_postgres
carries no `dream_standards.toml`, so the run uses the default config: every
rule at error severity.

The breakdown:

* 54 `Naming.NoModulePrefix`: functions whose names repeat the module's last
  segment — `codec_name` in module `codec`, `copy_from` in module `copy`,
  `call_failure` in module `call`, and the rest of the same shape. The codebase
  names its functions with the module prefix everywhere; the rule says the
  module is the namespace and the prefix says twice what the import says.
* 23 `Lint.NoErrorReasonDiscard`: clauses that recover while dropping the
  reason — `Error(_error) -> replace(state, held)`, `Error(_) -> []`,
  `Error(_timeout) -> Error("no ... within 5 seconds")`, and the like. Every
  one carries a concrete error type (`CancelFailure`, a transport error, a
  query error), so the reason was bindable.
* 1 `Lint.NoErrorDiscard`: `session.gleam:158`, `Error(_loss_or_refusal) ->
  Nil` with a concrete error type: the failure is swallowed whole.
* 1 `Lint.NoNestedCase`: `run_in_rolled_back_transaction.gleam:48`, a case
  nested in a clause body.

False positives: none. The candidates were checked by name:

* The Nil-payload edge — `Error(_)` on a `Result(a, Nil)`, where there is
  nothing to bind — appears in no offense. Every flagged clause carries a
  concrete error type, checked at `deadline_expiry.gleam:53`
  (`Result(Nil, CancelFailure)`), `message_loop.gleam:100`,
  `session.gleam:158`, and the rest.
* Clause alternatives (`Ok(Nil) | Error(_broken) -> ...`) are flagged per
  pattern, which is the rule's stated scope: case-clause patterns at any
  depth.
* The multiple-subject clauses (`Error(_not_uuid), Ok(#(first, rest)) -> ...`
  in `normalize.gleam`) are flagged on the Error pattern, as the rule says.
* The test-suite offenses (`test/driver`, `test/matchers`, `test/snippets`,
  `test/fixtures`) are offenses of the same shapes as the source ones; the
  rule does not exempt tests, and dream_postgres configures no exemption.

## What the proofs found

Two bugs, both fixed in the same change:

* `normalize_path` dropped the leading slash of an absolute target, so
  `/Users/...` linted as `Users/...` and missed. The canonical form now
  keeps the leading slash.
* The Erlang entrypoint's output went through the user group's default
  encoding, which re-encoded the tool's raw UTF-8 bytes: `café.gleam` came
  out as `cafÃ©.gleam`. The group now speaks latin1 and the bytes go out as
  the tool produced them.