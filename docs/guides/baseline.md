# The baseline

A team that turns on a rule in old code gets many problems at once. The baseline holds the problems that the team accepts, so that a run fails only for a new or worse problem. The team then repairs the old problems when it has time.

## Contents

- [Start a baseline](#start-a-baseline)
- [Accept the problems of a rule](#accept-the-problems-of-a-rule)
- [What the baseline holds](#what-the-baseline-holds)
- [What fails a run](#what-fails-a-run)
- [What a full run writes](#what-a-full-run-writes)
- [A new name](#a-new-name)
- [Check a branch in CI](#check-a-branch-in-ci)
- [Flags for Git hooks](#flags-for-git-hooks)
- [Common pitfalls](#common-pitfalls)

## Start a baseline

The baseline is on from the start: the file that `init` writes has `set_baseline("standards_baseline")`, the folder of the baseline from the root of the package. The run then fails only for a problem that the baseline does not have.

- **The folder comes with the first [full run](getting-started.md#a-full-run) that finds no new problem.** Until then the run says that `standards_baseline` was not written. Commit the folder with your code.
- **A warning is a new problem for the baseline.** The baseline records warnings too, so a warning that it does not have keeps the folder from being written, though the run passes. The last line of the run names `baseline record` with the rule of each warning.
- **The baseline accepts no problem by itself.** It starts empty, so each problem fails the run until you repair it or record its rule with `baseline record`.
- **A team that wants no baseline removes the line `set_baseline`.** Then each problem fails each run.

### Standards with a baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/baseline_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### Record the problems of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/commands/baseline_record.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- baseline record Lint.NoNestedCase
```

### The next run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/baseline_next_run.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Off: Lint.NoPanic
Baseline: 1 problem in 1 file
No problems. standards_baseline is up to date.
```

The run does not show the problems of the baseline. The line `Baseline:` counts them.

### List the problems of the baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/commands/all.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- --all
```

### What --all shows <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/all_recorded.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Off: Lint.NoPanic
Baseline: 1 problem in 1 file
  src/shop.gleam:6:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper
No problems. standards_baseline is up to date.
```

- **`--all` lists each problem of the baseline** below the line `Baseline:`, one line each. It goes with a full run, `check` and `changed`. A problem of the baseline still does not fail the run, so the exit code stays the same, and `--all` writes nothing.
- **To show them in each run,** add `set_shown_problems(AllProblems)` to the standards. The report of a pull request then shows them too. `--all` never hides them when the standards show them.
- **`fix`, `explain`, `baseline` and `message` refuse `--all`,** because they list no problems of a run.

## What the baseline holds

The folder has `rules.jsonl`, with each rule that is on, and one small file for each source file with a problem or an exception. The small file of `src/shop.gleam` is `standards_baseline/src/shop.gleam.jsonl`.

The run writes these files with `\n` at the end of each line. A file that Git on Windows wrote with `\r\n` is up to date when its lines are the same, so a full run does not write it, and `check` does not fail for it.

### The small file of src/shop.gleam <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/baseline_line.jsonl"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

- **A problem that is not recorded stops the write.** The run says that the baseline was not written. So the lines of a function with a new name stay until `baseline rename` carries them.
- **These runs write nothing:** a run with `--only`, a run with paths, `fix`, and a run that stopped with a [diagnostic](configuration.md#a-wrong-argument-).
- **A small file with a conflict from Git** is read with the lines of both sides. The next full run writes the correct lines. `check` fails for a small file that still has the conflict signs, and says that a full run writes it. In a branch, signs that the file had where the branch began are told, and do not fail: the branch answers only for what it did. On the base branch they fail.
- **A full run in a branch judges as `check` does.** It compares with the commit where the branch began. A problem from before the branch, with no line, is told and does not fail, and the run writes no line for it. A problem that the branch added fails, and so does a problem whose line the branch removed. Then the baseline stays as it is, so `baseline rename` still finds the old lines. On the base branch, each problem with no line fails.
- **A full run that cannot compare does not stop.** With no Git, or no commit where the branch began, each problem with no line fails, as on the base branch, and the run says in one line why it could not compare.
- **A baseline that the run cannot read** stops the run with exit code 2. The run shows why, and the number of problems that it did not compare. It does not show these problems, because it cannot say which ones the baseline accepts.

## A new name

When a function moves, or gets a new name, the run reads the old file from Git: from the last commit, or in `check` from the commit where the branch began. The lines follow the function only when all of these are true:

- The old place is gone.
- Exactly one definition now has the same code as the old one in Git, except for its own name. It can be in another file.
- The same code means the same tokens in the same order. White space and comments do not count. The text in a string counts. Each use of the own name counts as one sign on both sides, so a function that calls itself can have a new name. A use of the name is the name alone: not after a `.`, as in `money.get_price`, and not a label, as in `get_price:`.
- That definition has no line in the baseline yet.

In all other cases, such as a new name with other code, the problems are in a place with no line, so they fail. The same is true for a file or a rule with a new name. The run then names each place of the baseline that is gone, with the arguments of `baseline rename` that carry its lines.

### Carry the lines of a function <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/commands/baseline_rename.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- baseline rename "src/shop.gleam:fn get_price" "src/shop.gleam:fn get_cost"
```

### What baseline rename says <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/baseline_rename.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Carried 1 line of the baseline from src/shop.gleam:fn get_price to src/shop.gleam:fn get_cost.
```

- **A definition** is its path and its place, with a colon: `src/shop.gleam:fn get_price`.
- **A file** is its path: `src/shop.gleam`.
- **A rule** is its name: `Lint.NoNestedCase`.
- **The old name must be gone, and the new name must be there.** Else the command changes nothing, and stops with exit code 2.

## Check a branch in CI

CI runs `check`. It runs the same rules, and writes nothing. It compares with the commit where the branch began on the base branch, which Git calls the merge base. So the work that others merged later does not change the result.

### Run the check <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/commands/check.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- check
```

The base branch is `main`. For another base branch, add `set_base_branch("develop")` to the standards. With no local branch of that name, `check` uses the branch of `origin`, such as `origin/main`.

One base branch in the standards fails when pull requests go into several branches, such as `main` and `release/1.0`. Then give the base of each run with `--base`. It wins over `set_base_branch` for that run, and it also goes with a full run and `changed`. In CI, give the base of the pull request, as [CI and pull requests](pull-requests.md#check-each-pull-request) shows.

### Check a branch of release/1.0 <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/commands/check_base.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- check --base=release/1.0
```

| The check finds | In a branch | On the base branch |
| --- | --- | --- |
| A problem that the branch added | Fails | Fails |
| A problem that came back, when an old line would cover it | Fails | Is not seen. The check of the branch finds it |
| A problem whose line the branch removed: the commit where the branch began has the line, and the branch does not | Fails | Fails |
| A line that the branch made old: it removed the problem, and kept the line | Fails | Is told, and does not fail |
| A line that was old before the branch | Is told, and does not fail | Is told, and does not fail |
| A problem from before the branch, with no line | Is told, and does not fail | Fails |

### A line that the branch made old <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/check_made_old.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Off: Lint.NoPanic
src/shop.gleam: the baseline has 1 line of Lint.NoNestedCase in fn get_price with no problem. This branch made it old: a full run removes it.
No problems, but the check fails. standards_baseline/rules.jsonl is up to date.
```

- **A full run removes the old lines.** Run it in the branch, and commit the baseline.
- **A branch answers for each line that it removes.** When the commit where the branch began has a line for a problem, and the branch does not, the problem fails, and its message says that this branch removed the line. This also happens when a branch repairs a problem, records that, and a later commit brings the old code back. A move that Git proves carries its line, so it still passes.
- **A branch that changes the rules gets a strict check.** Then each problem must have its line, each line its problem, and `STANDARDS.md` and `rules.jsonl` must have the text of the rules. The rules are `gleam.toml`, `manifest.toml`, the modules in `dev/`, and each module of the package that they import. A `rules.jsonl` that does not have the rules of the standards makes the check strict too.
- **With no base commit, `check` stops with exit code 2.** A check must not pass when it cannot compare. In CI, fetch the whole history, such as with `fetch-depth: 0`.
- **`check` takes no path.** It compares the whole package. `--only` runs one rule, and compares only the lines of that rule.

## Flags for Git hooks

A Git hook can run the tool on a copy of the staged files, outside the repository. Then the run cannot find the repository by its folder. Two flags tell it where the repository is: `--git-dir` and `--package-path`. They go together, once each, and only with a full run or `check` of the whole package. The other flags of the table give the run what the hook knows, and each row says where it goes. The hooks of `hook install` give them for you: see [Git hooks](git-hooks.md).

| Flag | Value |
| --- | --- |
| `--git-dir=<folder>` | The Git folder. For a linked worktree, give the Git folder of that worktree, such as `.git/worktrees/feature`, so that the run reads the branch of that worktree. A relative folder starts at the folder where the run started. |
| `--package-path=<path>` | The folder of the package in the repository. It is empty for a package at the root: `--package-path=` |
| `--head=<commit>` | The commit to judge, in place of `HEAD`. The `pre-push` hook gives each pushed commit. It goes with a full run or `check`. |
| `--branch=<name>` | The name of the branch, in place of the branch that Git checked out. The `pre-push` hook gives the name that the branch gets on the remote. |
| `--tree=<id>` | With `message` only: the tree of the commit, from `git write-tree`. The checklist reads the staged files from it. |
| `--hook-lines=<file>` | Only for the hooks. When the run is complete, with exit code 0 or 1, the run writes to this file the files of the standards that it wrote. With exit code 2 it writes no file. So a hook knows that the run gave an answer. A line says when the checklist is in the pull request, or when only the checklist of a commit failed `message`. It goes alone too, and with `message`. |

The run compares the files of the copy with the commit where the branch began. It reads that commit from the Git folder, and does not use the index or the files of the repository. During a merge that is not committed yet, the branches that come in count as part of the branch, so a problem of the base branch does not fail the merge.

One flag without the other, a flag that comes twice, or a folder that is not a Git folder stops the run with exit code 2.

## Common pitfalls

- **`baseline record` for each rule at once.** Record one rule, and read its problems first. A problem that the team records stays until somebody repairs it.
- **A line that you write by hand.** The run trusts each line. Let `baseline record` and the full run write the lines.
- **A full run in CI.** CI writes files that nobody keeps, and an old file passes. Use `check`.
