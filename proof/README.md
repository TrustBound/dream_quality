# Proof runs

These files record two real runs of Dream Quality, one on its own code and one on dream_postgres. A CLI test that checks for a clean run is not the same as a recorded run. Paths in the files are relative to the folder that the run checked. The two runs were made again on 2026-12-16 with the code of this branch, after the tool lost its default rules, and each output was the same as the file here.

## Dream Quality on itself

```console
gleam run -m our_standards -- .
```

`our_standards` runs the standards of this repository, in `dev/our_standards.gleam`: `no_nested_case(max_depth: 1)`, `no_error_discard()`, `no_module_prefix()` and `few_parameters(max_unlabelled: 2)`. The output is in `dream_quality.txt`. Exit code 2: 34 offenses and 2 diagnostics.

The 2 diagnostics come from the fixtures that must fail the parse: `fixtures/bad.gleam` and `fixtures/cli/broken.gleam`.

All 34 offenses are in the fixture and corpus trees:

* 11 in `fixtures/good.gleam` and `fixtures/cli`: café, pool, same_line, sub/a, sub/b, taste and twin.
* 23 in `corpus/snippets`.

20 of the corpus offenses are `Functions.FewParameters`. The corpus copies code examples of a web framework. A controller there takes `request`, `context` and `services` without labels: three parameters, one more than this repository allows. So the number 2 is the choice of this repository. Each team picks its own.

The other 3 corpus offenses are on purpose too. Two are the bad form and its fix, shown in one range in `contributing_testing_standards.gleam`. One is the permission check in `naming_auth.gleam`.

The check of the repository, `gleam run -m our_standards` with no arguments over the paths `src` and `test`, is clean: 0 offenses, exit code 0, with every rule on.

False positives: none. Every offense is in a file that breaks a rule on purpose.

## dream_postgres

```console
gleam run -m proof_core -- path/to/dream_postgres
```

The run checked dream_postgres at commit `9a781e5`, and the output is in `dream_postgres.txt`. Exit code 1: 38 offenses, no diagnostics. `proof_core` was a module in `dev/` for this run only. It ran `no_nested_case(max_depth: 1)`, `no_error_discard()` and `no_module_prefix()`, each at error severity.

The breakdown:

* 22 `Naming.NoModulePrefix`: public functions whose names start with the last part of the module name and have no `_to_`. Examples are `codec_name` in module `codec` and `table_name` in module `table`. The module is the namespace, so the prefix repeats what the import already says. The rule does not check private functions.
* 15 `Lint.NoErrorDiscard`: a pattern that drops the reason in a `case` directly on a call, such as `Error(_error) -> replace(state, held)` and `Error(_loss_or_refusal) -> Nil`. Three of them are a `_` next to `Ok(..)`. `pool_member.gleam:284` and `answer_user_seven.gleam:26` drop the reason of a failed call. `scram.gleam:403` drops the `Error(Nil)` of `int.parse`, which the rule asks to write out.
* 1 `Lint.NoNestedCase`: `run_in_rolled_back_transaction.gleam:48`, a case inside a clause body.

False positives: none. We checked each report against the description of its rule.

The rules claim only what is certain, so this run does not report two kinds of code:

* A dropped reason in a `case` on a name, such as `case found { Error(_) -> ... }`. A name can keep the reason, so the rule cannot be sure.
* A name with `_to_`, such as `pool_name_to_hidden` in module `pool` and `listener_name_to_hidden` in module `listener`. The rule cannot see whether the first argument has the type of the module.

## What the proofs found

The first runs found two bugs. Both are fixed:

* `normalize_path` dropped the leading slash of an absolute target, so the run checked an absolute path as a relative one and missed it. The canonical form now keeps the leading slash.
* The Erlang entry point sent its output through the default encoding of the user group. That encoded the UTF-8 bytes of the tool a second time, so `café.gleam` came out as `cafÃ©.gleam`. The group now uses latin1, and the bytes go out as the tool made them.
