# Editors

This guide puts the problems of a run in the list of your editor, so you can go from one problem to the next. It shows Neovim, the one editor where each step below was run. The last part says what is tested and what is not.

## Contents

- [The line of a problem](#the-line-of-a-problem)
- [Neovim](#neovim)
- [Only the files that changed](#only-the-files-that-changed)
- [What is tested](#what-is-tested)

## The line of a problem

The terminal reporter gives each problem on one line: the file from the package root, the line, the column, the rule in brackets and the message. Other lines name a rule and its count, or give the total.

### A report of one rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/one_rule.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoNestedCase, 1 warning
src/price.gleam:6:11: [Lint.NoNestedCase] case nested inside case, factor it into a helper

1 problem. STANDARDS.md was updated. AGENTS.md was updated. standards_baseline was not written, because the run found a problem that it does not have. Each of them is a warning, which does not fail the run. To accept them, run baseline record with each rule: Lint.NoNestedCase.
```

An editor that reads `file:line:column: message` reads these lines. The rule stays at the start of the message.

## Neovim

Put these two lines in a file, such as `quality.vim`, and load it with `:source quality.vim`, or type them in Neovim:

```vim illustration
set makeprg=gleam\ run\ -m\ our_standards
set errorformat=%f:%l:%c:\ %m,%-G%.%#
```

Then `:make` runs the standards and fills the quickfix list. The first part of `errorformat` reads a line of a problem. The second part drops each other line, so the list has only problems. `:cfirst` opens the file of the first problem at its line and column, `:cnext` goes to the next one, and `:copen` shows the list.

Run `:make` from the package root, where `gleam.toml` is. The paths of the lines start at the package root, so Neovim finds the files from there.

## Only the files that changed

To check only the files that differ from the base branch, as you work on a branch, use the word `changed`:

### Check the changed files <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/changed.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```bash
gleam run -m our_standards -- changed
```

In Neovim:

```vim illustration
set makeprg=gleam\ run\ -m\ our_standards\ --\ changed
```

[Check the files that changed](configuration.md#check-the-files-that-changed-) says which files `changed` takes.

## What is tested

- **Tested by the test suite:** the line of a problem, as the reports above show, and the command `changed`.
- **Run by hand, not by a test:** the Neovim settings, on Neovim 0.11.2 on macOS: `:make` filled the quickfix list with one entry for one problem, and none for the other lines, and `:cfirst` opened the file at the line and column of the problem. The same with `changed`. A change of the output form would break them, and no test would see it.
- **Not tested:** Vim, Visual Studio Code, Helix, Zed, Emacs and other editors, Windows, and the agent and SARIF reporters in an editor. A problem matcher of Visual Studio Code is not here, because nobody ran one.
