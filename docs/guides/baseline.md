# The baseline

A team that turns on a rule in old code gets many problems at once. The baseline holds the problems that the team accepts, so that a run fails only for a new or worse problem. The team then repairs the old problems when it has time.

## Contents

- [Start a baseline](#start-a-baseline)
- [Accept the problems of a rule](#accept-the-problems-of-a-rule)
- [What the baseline holds](#what-the-baseline-holds)
- [What fails a run](#what-fails-a-run)
- [What a full run writes](#what-a-full-run-writes)
- [A new name](#a-new-name)
- [Common pitfalls](#common-pitfalls)

## Start a baseline

Add `set_baseline` with the folder of the baseline, from the root of the package.

### Standards with a baseline <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/baseline_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/rules/code.{few_parameters, no_nested_case, no_panic}
import dream_quality/rules/docs.{fence_language, link_text, module_doc}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_baseline, set_root,
}

/// The standards of a shop with a baseline: only a new or worse problem
/// fails a run.
pub fn get_baseline_standards(root: String) -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(module_doc())
  |> add_rule(fence_language())
  |> add_rule(link_text(["click here"]))
  |> add_rule(few_parameters(max_unlabelled: 2) |> set_severity(Warn))
  |> add_rule(no_panic() |> set_severity(Off))
  |> set_baseline("standards_baseline")
  |> set_root(root)
}
```

## Accept the problems of a rule

`baseline record` accepts the problems of one rule that the baseline does not have. It needs the name of the rule, so that each rule is a choice of the team.

### Record the problems of a rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/baseline_record.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- baseline record Lint.NoNestedCase
```

### The next run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/baseline_next_run.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Off: Lint.NoPanic
Baseline: 1 problem in 1 file
No problems. standards_baseline is up to date.
```

The run does not show the problems of the baseline. The line `Baseline:` counts them.

## What the baseline holds

The folder has `rules.jsonl`, with each rule that is on, and one small file for each source file with a problem or an exception. The small file of `src/shop.gleam` is `standards_baseline/src/shop.gleam.jsonl`.

### The small file of src/shop.gleam <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/baseline_line.jsonl"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```json
{"in":"fn get_price","rule":"Lint.NoNestedCase","code":"case member {"}
```

- **`in`** is the place of the problem: a definition such as `fn get_price`, `module` for a line outside each definition, or `file` for a file that is not a Gleam module.
- **`code`** is the text of the line of the problem. It helps a reviewer. The comparison does not use it.
- **An exception** gets a line with `exception` and its reason, in place of `code`. So a reviewer sees each new exception in the change.
- **A line does not name its source file.** The path of the small file does, so a file with a new path needs only a small file with a new path.

## What fails a run

The run counts the problems of each file, place and rule, and the lines of the baseline for them.

| The run finds | Result |
| --- | --- |
| As many problems as lines, or fewer | The problems are recorded. The run does not fail for them |
| More problems than lines | Each problem of that place fails. The message says how many problems the place has, and how many lines the baseline has |
| A problem in a place with no line | The problem fails |

Only the amounts are certain. When one problem goes away and another comes in the same function, the amount is the same, and the run does not fail.

## What a full run writes

A full run writes the baseline when each problem is recorded. It removes the line of a problem that is gone, and the small file of a source file with no problem. It writes the code of each line again, and `rules.jsonl`.

- **A problem that is not recorded stops the write.** The run says that the baseline was not changed. So the lines of a function with a new name stay until `baseline rename` carries them.
- **These runs write nothing:** a run with `--only`, a run with paths, `fix`, and a run that stopped with a diagnostic.
- **A small file with a conflict from Git** is read with the lines of both sides. The next full run writes the correct lines.

## A new name

When a function, a file or a rule has a new name, its problems are in a place with no line, so they fail. The run then names each place of the baseline that is gone, with the arguments of `baseline rename` that carry its lines.

### Carry the lines of a function <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/baseline_rename.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- baseline rename "src/shop.gleam:fn get_price" "src/shop.gleam:fn get_cost"
```

### What baseline rename says <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/baseline_rename.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Carried 1 line of the baseline from src/shop.gleam:fn get_price to src/shop.gleam:fn get_cost.
```

- **A definition** is its path and its place, with a colon: `src/shop.gleam:fn get_price`.
- **A file** is its path: `src/shop.gleam`.
- **A rule** is its name: `Lint.NoNestedCase`.
- **The old name must be gone, and the new name must be there.** Else the command changes nothing, and stops with exit code 2.

## Common pitfalls

- **`baseline record` for each rule at once.** Record one rule, and read its problems first. A problem that the team records stays until somebody repairs it.
- **A line that you write by hand.** The run trusts each line. Let `baseline record` and the full run write the lines.
- **A run with `--only` in CI.** It compares only one rule, and writes nothing.
