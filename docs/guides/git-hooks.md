# Git hooks

The hooks of the tool check each commit with the standards, before Git makes it. A new problem stops the commit, and a repair puts the smaller baseline in the same commit. So the commits of a branch pass `check` in CI.

The hooks are a choice of each person. CI runs `check` with or without them.

## Contents

- [Install the hooks](#install-the-hooks)
- [What the hooks do](#what-the-hooks-do)
- [A commit with a new problem](#a-commit-with-a-new-problem)
- [A commit that repairs a problem](#a-commit-that-repairs-a-problem)
- [The message of a commit](#the-message-of-a-commit)
- [The checklist of a commit](#the-checklist-of-a-commit)
- [When the check cannot run](#when-the-check-cannot-run)
- [A hook that is there already](#a-hook-that-is-there-already)
- [Standards in another module](#standards-in-another-module)
- [Several packages in one repository](#several-packages-in-one-repository)
- [Remove the hooks](#remove-the-hooks)
- [Common pitfalls](#common-pitfalls)

## Install the hooks

Run `hook install` in the package, with the module of your standards.

### Install the hooks <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/commands/hook_install.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- hook install
```

### What hook install writes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/hook_install.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
hook install wrote the hooks of the module our_standards, for the package at the root of the repository.
Wrote .git/hooks/pre-commit
Wrote .git/hooks/post-commit
Wrote .git/hooks/commit-msg
Wrote .git/hooks/pre-push
The scripts are in .git/dream_quality-hooks/%2F. hook remove deletes them.
```

- **The hooks are small.** Each runs the script of its name in `.git/dream_quality-hooks`, when the script is there. That script runs the script of each package that installed the hooks. The folder of a package has the name of its path, with `%2F` for each `/`: `%2F` is the package at the root.
- **The output names the module.** The hooks run `gleam run -m our_standards`. When that is not the module of your standards, see [Standards in another module](#standards-in-another-module).
- **A linked worktree uses the same hooks.** Git keeps them in the common Git folder.

## What the hooks do

| Hook | What it does |
| --- | --- |
| `pre-commit` | Copies the staged files to a private folder in the Git folder, and runs the standards on that copy. A new problem stops the commit. When the run changes `STANDARDS.md` or the baseline, the hook stages the new text. It also reads `git commit -a` and `git commit <path>` correctly, because it uses the files that Git puts in the commit. |
| `post-commit` | After `git commit <path>`, gives the normal index the files of the standards that went in the commit. |
| `commit-msg` | Checks the message of the commit with the rules of messages of the staged standards. A problem stops the commit, and Git keeps the message. When the checklist is at each commit, it also asks for the items that fit the staged files. |
| `pre-push` | Runs the check on each branch that the push sends, with the name that the branch gets on the remote. It checks the commits from the start of the branch on the base branch, as CI does, and skips tags. When it finds a problem, it says that CI will fail. It says to run the standards only when a file of the standards is out of date. When the checklist is in the pull request, it says to look at the checklist again. It does not stop the push. |

The check uses the staged files and the staged rules, not the files on disk. A change that you did not stage stays on disk, as it is.

## A commit with a new problem

The hook shows the report of the staged files, and Git makes no commit.

### A commit stops <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/hook_commit_stops.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoNestedCase, 1 error
src/shop/page.gleam:7:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper

Baseline: 1 problem in 1 file
1 problem. STANDARDS.md is up to date. standards_baseline was not written, because the run found a problem that it does not have.
dream_quality: the commit stops. The report is about the staged files.
```

The hook builds a copy of the staged files in the Git folder. A warning of the compiler names a path in that copy, such as `.git/dream_quality/%2F/tree/src/shop/page.gleam`: the file is `src/shop/page.gleam` in your package.

Repair the problem, stage it, and commit again. `git commit --no-verify` makes the commit with no check, and CI then checks it.

## A commit that repairs a problem

When the staged code repairs a problem of the baseline, the hook removes its line, and the commit gets the smaller baseline.

### A repair updates the baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/hook_commit_repair.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
dream_quality: updated standards_baseline/src/shop/cart.gleam.jsonl in this commit
```

When your file on disk has other changes, the hook stages the new text, and the file on disk stays as it is.

## The message of a commit

When your standards have [rules of messages](writing-rules.md#write-a-rule-of-messages), the `commit-msg` hook runs `message` on the message of the commit. It cleans the message first, as Git does: it reads `commit.cleanup` and `core.commentChar`, and it removes the comment lines and the lines below the scissors line only when Git opened an editor. A merge is a `MergeCommit`, and a commit whose title starts with `fixup!` is a `FixupCommit`, so a rule of `Commit` does not read them.

A commit whose title starts with `Revert "`, as `git revert` writes it, is a `Commit`. So a rule of titles reads that title.

A message with a problem stops the commit, and the hook says where Git keeps the message. Change the message and commit again, or add a line `Nolint: Rule -- reason` to its body.

The hooks judge only the message of the new commit. An earlier commit of the branch with a bad message, such as one that `--no-verify` made, does not stop the next commit, but `check` in CI and the `pre-push` hook report it.

- **Before the push,** change that message: `git commit --amend` for the last commit, or `git rebase -i` for an earlier one.
- **After the push,** do not change the commits that others have. Add a line to the message of a later commit of the branch that names the rule and the commit: `Nolint: Rule a1b2c3d -- reason`. The name of the commit is 4 to 40 letters of its hash.

A line that names no commit of the branch, a name that fits more than one commit, a line with no reason, and a line that covers no problem are problems of the [rules of exceptions](exceptions.md).

## The checklist of a commit

With `set_checklist_moment(AtEachCommit)`, the `commit-msg` hook shows each [item of the checklist](writing-rules.md#write-an-item-of-the-checklist) that fits the staged files: its title, its steps, what good looks like, and what to do if not. A change only to the docs gets no item for the code.

- **With a terminal,** the hook asks: `Did you do these checks? [y/N]`. A yes adds the line `Checklist: done` to the message, above the scissors line of `git commit -v`. Any other answer stops the commit.
- **With no terminal,** as for an agent or a Git app, the hook stops the commit, and says to commit again with the line `Checklist: done`.
- **A message with that line passes,** with no question.

The hook asks only when it can open a terminal. It does not guess whether a person or an agent commits, and the text is the same for both.

## When the check cannot run

The hooks never stop your work for a problem of the tool. When the command `gleam` is missing, or the private copy of the staged files does not build, the hook says why in one line, and Git goes on. CI checks the commit. The hook cannot tell code that does not compile from a copy that cannot build, so the line gives the first error of Gleam.

When the run itself cannot finish, such as for a wrong setting or a path that the standards name and that is missing, the hook shows the report. Its line then says "the tool could not check the staged files, so this commit is not checked", and gives the first line of the report.

CI fails for the same cause, so repair the standards before you push.

- **The first commit of a repository** has no base commit. The hooks check all its files and its message.
- **A repository with no base branch,** such as a new repository, a clone of one branch, or a base branch with another name, has nothing to compare with. The hooks judge as on the base branch: each problem that the baseline does not have stops the commit, and the report says why in one line. Give the base branch its right name with `set_base_branch`, or fetch it.
- **When Git checked out no branch,** as during a bisect, the hooks check the files and the message. The rules of the branch name do not run, and the hook says so in one line. During a rebase, the hooks read the name of the branch that the rebase changes.

A private build that is broken, such as after a move of the repository or a stopped run, gets one more try from the start.

## A hook that is there already

`hook install` never changes a hook that is there. It writes the others, and shows the line to add at the end of that hook.

### A pre-push hook was there <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/hook_install_kept.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
hook install wrote the hooks of the module our_standards, for the package at the root of the repository.
Wrote .git/hooks/pre-commit
Wrote .git/hooks/post-commit
Wrote .git/hooks/commit-msg
.git/hooks/pre-push is there already, and hook install did not change it. Add this line at its end, so that it runs after the other checks:
dream_quality_hook="$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/pre-push"; [ ! -x "$dream_quality_hook" ] || "$dream_quality_hook" "$@" || exit 1
The scripts are in .git/dream_quality-hooks/%2F. hook remove deletes them.
```

When Git has `core.hooksPath`, other people can share that folder. Then `hook install` writes only the scripts, and shows a line for each hook.

### With core.hooksPath <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/hook_install_shared.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
hook install wrote the hooks of the module our_standards, for the package at the root of the repository.
core.hooksPath is shared. Other people can share that folder, so hook install wrote nothing there. Add each line at the end of the hook of its name, so that it runs after the other checks:
pre-commit: dream_quality_hook="$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/pre-commit"; [ ! -x "$dream_quality_hook" ] || "$dream_quality_hook" "$@" || exit 1
post-commit: dream_quality_hook="$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/post-commit"; [ ! -x "$dream_quality_hook" ] || "$dream_quality_hook" "$@" || exit 1
commit-msg: dream_quality_hook="$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/commit-msg"; [ ! -x "$dream_quality_hook" ] || "$dream_quality_hook" "$@" || exit 1
pre-push: dream_quality_hook="$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/pre-push"; [ ! -x "$dream_quality_hook" ] || "$dream_quality_hook" "$@" || exit 1
The scripts are in .git/dream_quality-hooks/%2F. hook remove deletes them.
```

## Standards in another module

The hooks run `our_standards`, the module of `dev/our_standards.gleam`. For another module, add `--module=` with its name, such as `--module=tools/standards` for `dev/tools/standards.gleam`.

- **The file must be there.** `hook install` looks for the module in `dev/` and `src/`. When it finds no file, it writes nothing, and stops with exit code 2.
- **Only a name of a Gleam module.** A name with a space, a quote or another sign stops `hook install` with exit code 2.

## Several packages in one repository

Run `hook install` in each package. Each package keeps its own check, and a second package does not change the check of the first. A package can be in a folder of another package.

- **A commit checks the files of each package that has a staged file** in its folder. A file in a package in a folder belongs to both packages.
- **Each package with a problem shows its report,** and the report starts with the name of its package, such as `The package in two:` or `The package at the root:`. Then the commit stops one time, and the last line names each package, such as `the commit stops. The reports are about the staged files of the package at the root and of the package in two.`
- **The rules of messages of each package** check the message of each commit, also of a commit that changes no file of a package.
- **The checklist items of all packages show together,** with the name of each package, and one question.
- **A report names the package** when the package is in a folder. For a push, the line is such as `CI will fail for feature, for the package in two.`
- **A package that the branch moved or deleted** is not checked, and the hook says so. Run `hook remove` in its old folder, if it is there, and `hook install` in the new one.

## Remove the hooks

### Remove the hooks <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/commands/hook_remove.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- hook remove
```

### What hook remove deletes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/hook_remove.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Deleted .git/dream_quality-hooks/%2F/pre-commit
Deleted .git/dream_quality-hooks/%2F/post-commit
Deleted .git/dream_quality-hooks/%2F/commit-msg
Deleted .git/dream_quality-hooks/%2F/pre-push
Deleted .git/hooks/pre-commit
Deleted .git/hooks/post-commit
Deleted .git/hooks/commit-msg
Deleted .git/hooks/pre-push
Deleted .git/dream_quality-hooks/pre-commit
Deleted .git/dream_quality-hooks/post-commit
Deleted .git/dream_quality-hooks/commit-msg
Deleted .git/dream_quality-hooks/pre-push
```

`hook remove` deletes only the files that are exactly as `hook install` wrote them. A file that somebody changed stays, and the output says so.

`hook remove` deletes the scripts and the private folder of its own package, also in each linked worktree. When another package still uses the hooks, the hooks stay. The last package deletes the hooks too.

## Common pitfalls

- **A hook as the only check.** A person can skip the hooks. Keep `check` in CI. See [Check a branch in CI](baseline.md#check-a-branch-in-ci).
- **Your own hook after the line of the tool.** The line of the tool can stop the commit, so the hooks after it do not run. Add the line at the end.
- **The flags of the hooks in your own scripts.** The hooks give `--git-dir`, `--package-path` and `--hook-lines` to the run. [Flags for Git hooks](baseline.md#flags-for-git-hooks) tells what they do.
