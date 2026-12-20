# Configuration and the command line

Your team picked its rules, and now CI must check them. This guide writes the standards of one team into its package, runs them, and reads the output. The team in the example uses a rule of its own and two optional rules. Your team can use others. To pick them first, read [Choose the rules of your team](choosing-rules.md).

## Contents

- [Write the standards of your package](#write-the-standards-of-your-package)
- [The rules](#the-rules)
- [Run one rule more than once](#run-one-rule-more-than-once-)
- [The guidance of your team](#the-guidance-of-your-team-)
- [The run](#the-run)
- [What the run checks first](#what-the-run-checks-first)
- [Run the standards in a program](#run-the-standards-in-a-program)
- [The files of the standards](#the-files-of-the-standards)
- [The command line](#the-command-line)
- [Check the files that changed](#check-the-files-that-changed-)
- [Fix problems](#fix-problems)
- [The terminal reporter](#the-terminal-reporter)
- [The agent reporter](#the-agent-reporter)
- [A reporter of your team](#a-reporter-of-your-team)
- [Exit codes](#exit-codes)
- [The SARIF reporter](#the-sarif-reporter)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Write the standards of your package

1. Make a module in `dev/`, such as `dev/our_standards.gleam`. You can start from this blank file, or let `gleam run -m dream_quality -- init` write it, as [the start guide](getting-started.md) shows. It runs no rule yet, so it stops with exit code 2 and says how to add one.

### Start your standards <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/blank_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command_line}
import dream_quality/standards.{create_standards}

pub fn main() -> Nil {
  create_standards()
  |> run_command_line
}
```

2. Add the rules that your team picked. This is the file of one team. Its own rule, `no_float_total`, comes from the [writing rules guide](writing-rules.md#give-a-rule-examples-a-why-and-a-link).

### The standards of one team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/team_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{few_parameters}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/severity.{Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_exclude,
}
import snippets/no_float_total.{no_float_total}

/// The command of the package: `gleam run -m our_standards`. It runs the
/// standards of the team, prints the report, and exits with the code of
/// the run.
pub fn main() -> Nil {
  run_command_line(get_team_standards())
}

/// What this team picked: a rule of its own, and two optional rules, one
/// of them as a warning. The fixtures are left out of the package.
pub fn get_team_standards() -> Standards {
  create_standards()
  |> add_rule(no_float_total())
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> add_rule(no_module_prefix() |> set_severity(Warn))
  |> set_exclude(["test/fixtures/**"])
}
```

3. Run it from the package root with `gleam run -m our_standards`. It prints the problems in groups by rule, then a count, as [the report of the team](#the-report-of-the-team-) shows.
4. Fix each problem, or turn off one rule on one line with an [exception](exceptions.md).
5. Add the same command to CI. The command exits with code 1 for a problem at error severity, and with code 2 for a diagnostic, so CI fails on both.

All settings are Gleam code, so the compiler checks them. `run_command_line(standards)` is the whole command: it reads the arguments, prints the report and exits with the code of the run.

### The rules

`create_standards()` starts with the four rules of the exceptions, and with no rule that checks the code. Add and change rules with these functions:

| Function | What it does |
| --- | --- |
| `add_rule(standards, rule)` | Adds a rule at the end and keeps every rule that is there. Use it for a new rule and for each copy of a rule |
| `set_rule(standards, rule)` | Replaces the rule with the same name, in its place, such as a rule of standards that another module made. With no such rule, it adds nothing and the run stops with exit code 2 |
| `set_severity(rule, severity)` | `Error`, `Warn` or `Off`. A rule that is off does not run, and its `nolint` comments do nothing |
| `set_include(rule, patterns)` | The files that the rule reports on. The default, an empty list, is every file |
| `set_exclude(rule, patterns)` | The files that the rule does not report on, also when its include matches them |
| `set_input(rule, input)` | `EachFile` or `AllFiles`: what one call of the check gets. See the [writing rules guide](writing-rules.md#how-a-rule-works) |
| `set_name(rule, name)` | A name of its own, for a second copy of a rule. Reports, `nolint` comments, `explain` and SARIF use it |

The settings of a rule are the labelled arguments of the function that makes it, such as `no_nested_case(max_depth: 2)` or `few_parameters(max_unlabelled: 2)`. A value of the wrong type, a misspelled setting and a setting of another rule do not compile.

### Run one rule more than once <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rule_copies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_exclude, set_include, set_name}
import dream_quality/rules/code.{few_parameters}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Two copies of the parameter rule: at most 2 parameters without a label
/// outside the tests, and at most 4 in them. Each copy needs a name of its
/// own.
pub fn get_standards_with_copies() -> Standards {
  let tests = ["test/**"]
  create_standards()
  |> add_rule(few_parameters(max_unlabelled: 2) |> set_exclude(tests))
  |> add_rule(
    few_parameters(max_unlabelled: 4)
    |> set_name("Functions.FewParametersInTests")
    |> set_include(tests),
  )
}
```

A package can run the same rule more than once. Each copy has a name of its own, and its own settings, severity, input and files. Add each copy with `add_rule`. A copy that you forget to name has the name of the first rule, and the run stops with exit code 2, so neither copy hides the other. When two copies cover the same file, both run and both report. A `nolint` comment names one copy and leaves the other reporting. A rule with no name of its own keeps the name that its author gave it.

### The guidance of your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/guided_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_guidance, set_part_guidance}
import dream_quality/rules/git.{
  NeedsScope, commit_sections, commit_title, create_template, create_title_form,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The commit rules of a shop, with the guidance of the team for the scope
/// and for each heading of the template.
pub fn get_guided_standards() -> Standards {
  let title = create_title_form(types: ["feat", "fix"], scope: NeedsScope)
  let template = create_template(headings: ["## Why", "## What"])
  create_standards()
  |> add_rule(
    commit_title(title)
    |> set_guidance("The scope is the part of the shop: cart, pay or stock."),
  )
  |> add_rule(
    commit_sections(template)
    |> set_part_guidance(
      part: "## Why",
      text: "The reason for the change, which the diff does not show.",
    )
    |> set_part_guidance(part: "## What", text: "Each change, one per line."),
  )
}
```

The why of a rule says why it exists. The guidance says how to do well what it asks, in the words of your team, such as what a scope names. The tool never checks the guidance. The terminal reporter prints it as a line `  How: ...` below the header of the group of the rule, and the agent reporter adds `. How: ...` to that header, so each prints it one time for the rule; `--quiet` hides it. The section for agents holds it too. A text of only spaces is no guidance, and a second `set_guidance` replaces the first.

Some rules have parts, and `get_parts` names them: the headings of the template for `Git.CommitSections`, `Git.CommitSectionOrder`, `Git.EmptyCommitSection` and `Git.TextBeforeSections`. Give the guidance of one part with `set_part_guidance`. A problem about a part names it, and the reporters print the guidance of that part below that problem only: `  How: ...` in the terminal and `  how: ...` for agents. A reporter of your team reads the part with `get_part`. A part with spaces at its end is the part without them. The run stops with exit code 2 before it checks a file when a guidance names a part that the rule does not have, names one part two times, or is on a rule with no parts, so a typo never hides the guidance.

### The rules of the exceptions

Each new standards has four rules that check the `nolint` comments: `Exceptions.NoReason`, `Exceptions.UnknownRule`, `Exceptions.Repeated` and `Exceptions.Unused`. They are on because an exception hides a problem. A reviewer can trust an exception only when it names a real rule, gives its reason, and still covers a problem. [The exceptions guide](exceptions.md#when-an-exception-is-a-problem) shows what each one reports.

They are rules like all others, in the module `dream_quality/rules/exceptions`. Change one with `set_rule`, or turn it off with `set_severity(Off)`:

### Change the rules of the exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/exception_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/rules/exceptions.{no_reason, unused}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{type Standards, create_standards, set_rule}

/// The four rules of the exceptions are on in each new standards. This
/// team makes an exception that covers nothing a warning, and turns off
/// the rule that asks for a reason.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> set_rule(unused() |> set_severity(Warn))
  |> set_rule(no_reason() |> set_severity(Off))
}
```

A rule of the exceptions reports only on a file that it covers, and only when it is on. `Exceptions.Unused` needs the rule of the comment: it reports an exception only for a rule that ran on that file.

### The run

| Function | What it does |
| --- | --- |
| `create_standards()` | A run over the whole package with the four rules of the exceptions, with no excluded files, where only an error fails the run |
| `set_paths(standards, paths)` | The folders and files to lint when the command line names no paths, relative to the package root |
| `set_exclude(standards, patterns)` | The files that are not part of the package: no rule reads them, also not an `AllFiles` rule. Use it for files such as fixtures that do not parse |
| `set_warn_fails(standards, True)` | A warning fails the run with exit code 1 |

Patterns are relative to the package root. `*` matches within one folder name, and `**` matches any number of folders, also none.

The tool never reads the folders of outputs and dependencies: `build`, `_build`, `ebin`, `gen`, `deps`, `node_modules` and `.git`, at any depth, except under the folders `src`, `test` and `dev` beside a `gleam.toml`, where Gleam compiles each module. It does not follow a link to a folder. A path that you give to `set_paths` or on the command line is read by each kind of rule, also inside such a folder, but the walk below it skips them again.

### What the run checks first

The compiler cannot check everything. Before it reads a file, the run checks the rules. Each problem is a diagnostic with exit code 2:

- No rule that checks the code is on. A run that checks nothing must not look clean, so it says how to add the first rule. The four rules of the exceptions do not count, because they only check the `nolint` comments for other rules.
- Two rules with the same name. Replace the first with `set_rule`, or give one of them its own name with `set_name`.
- A rule name that does not have the form `Department.Name`: two parts or more, split by dots, each made of letters, digits and `_`. A `nolint` comment must be able to name the rule.
- A `set_rule` with no rule of that name to replace. Use `add_rule` for a rule that is not there yet.
- A setting below its least value, such as `max_depth: 0`.
- An input that the rule does not allow, such as `EachFile` for a rule that needs the whole package.
- A link that is not a URI. SARIF tools and editors open the link, so it needs its scheme, such as `https://`, and a space must be `%20`.
- An example that the rule gets wrong: it does not report the bad source, it reports the good source, or a source does not parse.

After it finds the package, the run checks each pattern: the `exclude` of the run, and the include and exclude of each rule. A pattern that matches no Gleam file of the package is most likely a typo, so it is a diagnostic with exit code 2. The run still lints the files and reports their problems.

A run that checks nothing must not look clean. These are diagnostics with exit code 2 too:

- The run has no Gleam file to check. The paths hold none, the package is empty, or the `exclude` of the run covers every file.
- A rule that is on covers no file of the package. Each of its patterns matches a file, but together with the `exclude` of the run they leave none. For example, the include and the exclude of the rule are both `src/**`.

A run on a part of the package, such as `-- src/pool.gleam`, is different. A rule that covers no file of that part, but covers files of the package, is correct, and the run goes on.

### Run the standards in a program

`run_command_line` ends the program. To use the result in a program, call `run_standards(standards)` from `dream_quality/command`. It runs the same check as the command with no argument, and gives the `RunResult`. It prints nothing, writes no file, and does not end the program. Read the result with the functions of `dream_quality/result`, such as `get_problems`, `get_diagnostics` and `get_exit_code`, or turn it into text with `format_result` from `dream_quality/reporter`. Give it `create_terminal_reporter()`, `create_agent_reporter()`, `create_sarif_reporter()` or a reporter of your team, and it gives the text that the command prints with `--reporter` set to that reporter.

Use it to send the problems to another system, or to check which files your `set_paths` and `set_exclude`, and the include and exclude of each rule, cover. A problem of the standards, such as a wrong rule name, a pattern that matches no file, or no rule that checks the code, is a diagnostic in the result, and `get_exit_code` gives 2, as the command does.

### Find the files with problems <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/problem_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{type Problem}
import dream_quality/command.{run_standards}
import dream_quality/result.{get_problems}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{add_rule, create_standards, set_root}
import gleam/list.{map, unique}

/// The files where the standards of the team find a problem in the package
/// at `root`, for a dashboard of the team. It runs the same check as the
/// command, prints nothing and does not end the program.
pub fn run_problem_files(root root: String) -> List(String) {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> set_root(root)
  |> run_standards
  |> get_problems
  |> map(get_problem_path)
  |> unique
}

fn get_problem_path(problem: Problem) -> String {
  problem.path
}
```

## The files of the standards

A full run writes the rules into a Markdown file, such as `STANDARDS.md`, for people to read before they write code. Name the file with `set_document`. A full run also keeps a section for agents up to date in a file that you name with `set_agent_document`, such as `AGENTS.md`. The section holds all that an agent must follow, and names no other file. Both are optional. `init` names both.

### Standards that write both files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/documented_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  create_example, set_examples, set_exclude, set_include, set_link, set_name,
  set_severity, set_why,
}
import dream_quality/rules/code.{few_parameters, no_nested_case, no_panic}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_agent_document, set_document,
  set_root,
}

/// The standards of a shop that write STANDARDS.md and AGENTS.md
/// at each full run in the package at `root`.
pub fn get_documented_standards(root: String) -> Standards {
  create_standards()
  |> add_rule(
    no_nested_case(max_depth: 1)
    |> set_why(
      "Each level adds a condition that the reader must remember. A function gives that condition a name.",
    )
    |> set_examples([
      create_example(
        path: "src/shop/cart.gleam",
        bad: "pub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        good: "pub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n\npub fn get_fence() -> String {\n  \"\n```gleam\n\"\n}\n",
      ),
    ])
    |> set_link("https://example.com/shop/nested-case"),
  )
  |> add_rule(
    few_parameters(max_unlabelled: 2)
    |> set_severity(Warn)
    |> set_exclude(["test/**"]),
  )
  |> add_rule(
    few_parameters(max_unlabelled: 4)
    |> set_name("Functions.FewParametersInTests")
    |> set_include(["test/**"]),
  )
  |> add_rule(no_panic() |> set_severity(Off))
  |> set_document("STANDARDS.md")
  |> set_agent_document("AGENTS.md")
  |> set_root(root)
}
```

### What the run says <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/document_run.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Off: Lint.NoPanic
No problems. STANDARDS.md was written. AGENTS.md was written.
```

### The section for agents that the run writes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/agents.md"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```markdown
<!-- dream_quality:agents:start doc-agents -->

Follow these rules in each change to the package `doc-agents`. `gleam run -m our_standards` checks the first list.

- `Exceptions.NoReason`: A nolint comment gives its reason after --.
- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.
- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.
- `Exceptions.Unused`: A nolint comment covers a problem of its rule.
- `Lint.NoNestedCase`: Cases are nested at most `max_depth` levels deep. `max_depth` is `1`.
- `Functions.FewParameters`: A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record. `max_unlabelled` is `2`. Not in `test/**`. A problem is a warning.
- `Functions.FewParametersInTests`: A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record. `max_unlabelled` is `4`. Only in `test/**`.

<!-- dream_quality:agents:end doc-agents -->
```

- **The run writes only between two lines:** `<!-- dream_quality:start -->` and `<!-- dream_quality:end -->` in `STANDARDS.md`, and `<!-- dream_quality:agents:start NAME -->` and `<!-- dream_quality:agents:end NAME -->` in `AGENTS.md`, with the name of the package from its `gleam.toml`. Your own text before and after them stays, byte for byte. `init` writes a `STANDARDS.md` and an `AGENTS.md` with their lines. When `AGENTS.md` is there already, `init` does not change it, and prints the two lines to add.
- **The section for agents** starts with what to do and the command that checks the rules. Then it has one line for each rule that the tool checks, with its settings and its files. A setting longer than 120 characters goes below its rule as a list, one item for each text, numbered when the rule marks the setting with `set_ordered`. Then it has each rule that no tool checks, with its steps, what is good and what to do if not. A rule that is off is not in it. When the checklist is in the pull request, one line says to tick each box, in place of the two rules of the boxes.
- **Packages can share one file for agents.** `AGENTS.md` is often at the top of a repository, so the path can leave the package, such as `../AGENTS.md`. Each package keeps a section of its own, between markers with its name, and a run changes only that section. The command in the section starts with `cd` to the package when the file is in another folder. The first package makes the file. Before the first run of each further package, add the two lines with its name to the file: a file without them stops the run, as the next items say, and the message gives the two lines.
- **A file that is not there** is made with the two lines and the rules.
- **A file with no markers stops the run** with exit code 2, also when `check` compares it, and the file stays as it is. The message names the two lines to add. Two start markers, or an end marker before the start marker, stop the run in the same way.
- **The full file** has a `##` heading for each group of rules, such as `Lint`, in the order in which the standards first name it. Each rule has a `###` heading, its description, its why, its examples, how it runs and its link. An example with a code fence in it gets a longer fence. The rules that are off are a list at the end. [The full file of the example](https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/standards.md) shows all of these.
- **The text comes from the rules, not from the code.** So two runs give the same bytes, also when the code has problems. The run writes a file only when its text changed, and says "is up to date" when it did not. Line ends do not count: a file that Git on Windows wrote with `\r\n` is up to date when its text is the same.
- **The template of a pull request** holds the checklist when a rule is checked by a reader, with the same two markers. See [Write an item of the checklist](writing-rules.md#write-an-item-of-the-checklist). The folder of a new template is made too.
- **These runs write nothing:** a run with `--only`, `fix`, a run that stopped with a diagnostic, and `run_standards`.

## The command line

These are the words that can come first after `--`. With no word, the run is a [full run](getting-started.md#a-full-run).

| Word | What it does |
| --- | --- |
| `check` | Checks the files that changed on the branch, as [Check a branch in CI](baseline.md#check-a-branch-in-ci) shows. |
| `changed` | Checks the files that changed and are not committed yet, as [Check the files that changed](#check-the-files-that-changed-) shows. |
| `fix` | Makes the safe fixes of the rules, as [Fix problems](#fix-problems) shows. |
| `explain RULE` | Gives what a rule checks, why, and its settings. |
| `baseline record RULE` | Adds the problems of a rule to the baseline, as [the baseline guide](baseline.md#accept-the-problems-of-a-rule) shows. `baseline rename OLD NEW` gives the problems of a rule its new name. |
| `message FILE` | Checks one commit message, as [Commit messages](commit-messages.md#run-the-rules-on-one-message) shows. |
| `hook` | Installs and runs the Git hooks, as [Git hooks](git-hooks.md) shows. |
| `report FILE` | Shows a saved SARIF log again. |
| `numbers FOLDER` | Adds the numbers of the commit to a folder of history. |

`init` is a word of `gleam run -m dream_quality`, not of your module: it writes your module, as [Getting started](getting-started.md) shows.

The command runs with your own module, with paths after `--`, such as `gleam run -m our_standards -- src`. Each path is a file or a folder, and every path must be in the same package. Paths on the command line replace the paths of the standards.

- `--only=RULE` runs one rule of the standards, with the four rules of the exceptions that are on, so the `nolint` comments for the rule are still checked. The rule must be on. A name tells capitals apart. `--only` with a rule of the exceptions runs that rule alone, except `Exceptions.Unused`: it needs the rule of each comment to run, so the run stops and says so.
- `--quiet` leaves out the why of each rule.
- `--all` also lists each problem that the baseline records, below the line `Baseline:`. See [the baseline guide](baseline.md#list-the-problems-of-the-baseline).
- `--times` shows the time of each rule, and the number of files that it looked at. For a rule that reads text files, such as `gleam.toml`, it also names them.
- `--numbers` shows, for each rule, its problems, the files that have none, and their percentage. `check` on a branch, and a full run of a package with a baseline, also give the numbers of the commit where the branch began, such as `27 -> 24 problems`. When the run cannot know them, it says why in one line, and gives only the numbers of today. A rule that a reader checks has no numbers.
- `--save-result=FILE` also writes the result of a full run, `check` or `message` to FILE, as a SARIF log. `report FILE` shows that log again with any reporter, such as `report build/standards.sarif --reporter=github`, and takes `--config`. It runs no rule and reads no source file.
- `numbers FOLDER` adds the numbers of the commit that Git checked out to `FOLDER/history.jsonl`, and writes the page `FOLDER/README.md` again. A workflow runs it after each merge, as [CI and pull requests](pull-requests.md#keep-the-numbers-of-main) shows.
- `--exceptions` lists each problem that a `nolint` comment covers, with its reason. Without it, the run gives only their count.
- `--config` shows the final settings of each rule that ran: its severity, its include and exclude patterns, and each setting. A rule that the team changed from its rule package names the package, and each changed value says what the package has. A change with no short value, such as the why, is named. The last line names the rules that are off. The terminal and `agent` reporters show it. The SARIF log holds every setting already, so it is the same with or without the flag. `report FILE --config` shows the settings of a saved result, and a run saved with `--config` saves nothing more.
- `--base=BRANCH` compares a full run, `check` or `changed` with this base branch, in place of the base branch of the standards, such as the base of a pull request: `--base=release/1.0`. See [the baseline guide](baseline.md#check-a-branch-in-ci).
- `--reporter=NAME` chooses the reporter: `terminal`, the default, `agent`, `sarif`, `github`, or a reporter of your team. `github` gives the requests of a check run of the Checks API, with at most 50 annotations in each.
- `--help` or `-h` prints the usage.

Give `--only` and `--reporter` one time each, with `=`. A name that is empty, wrong or given two times stops the run with exit code 2.

On a branch that added a second nested `case`, `check --numbers` ends with these lines:

### The numbers of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/numbers.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Numbers:
  Exceptions.NoReason       no change: 0 problems, 100%
  Exceptions.UnknownRule    no change: 0 problems, 100%
  Exceptions.Repeated       no change: 0 problems, 100%
  Exceptions.Unused         no change: 0 problems, 100%
  Lint.NoNestedCase         1 -> 2 problems   50.0% -> 0.0% of files have none
  Docs.ModuleDoc            no change: 0 problems, 100%
  Docs.FenceLanguage        no change: 0 problems, 100%
  Docs.LinkText             no change: 0 problems, 100%
  Functions.FewParameters   no change: 0 problems, 100%
```

With `--config`, a team that adds the rule package `shop_standards`, raises the limit of `Functions.FewParameters` to 3, turns off `Lint.NoErrorDiscard` and adds a `Lint.NoPanic` of its own for `src/**` sees these lines above the count:

### The final settings of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/config.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Settings:
  Exceptions.NoReason: severity error
  Exceptions.UnknownRule: severity error
  Exceptions.Repeated: severity error
  Exceptions.Unused: severity error
  Lint.NoNestedCase: severity error, max_depth 1
  Functions.FewParameters from shop_standards: severity error, exclude test/**, max_unlabelled 3 (the package has 2)
  Imports.DependencyLevels: severity error, levels shop_money; shop_cart, shop_tax; shop_web
  Lint.NoPanic: severity error, include src/**
  Off: Lint.NoErrorDiscard
```

To read a rule as the run has it, use the word `explain`: `gleam run -m our_standards -- explain Lint.NoNestedCase`. It prints the name, severity and input, then the description and the settings. Then come the include and the exclude patterns, the why and the link, each when the rule has it. Each part is one line. `explain` takes one rule name, and no flag or path.

### Check the files that changed <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/commands/changed.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```bash
gleam run -m our_standards -- changed
```

The word `changed` checks only the Gleam files and the text files of the rules that differ from the commit where your branch began on the base branch, `main` unless the standards set another with `set_base_branch`. It takes the files that the branch committed, the staged and the unstaged changes, and the new files that Git does not ignore. A deleted file is not checked. A moved file is checked at its new path. A file that changed on the base branch after the branch began is not checked. On the base branch itself, it checks the changes that are not committed yet. In a package in a subfolder of the repository, it takes the files of that package only.

The output has the same form as a normal run. When no file changed, it says `No problems.`. `changed` takes no path, because Git chooses the files: to check some files, give their paths with no word. It writes no file, and the baseline compares as in a normal run. With no Git repository, it stops with exit code 2 and says so.

The changed files act as paths of the run: they choose which files report problems. An `AllFiles` rule still reads the whole package, as [What an AllFiles rule sees](writing-rules.md#what-an-allfiles-rule-sees) says, so it does not answer from a part of the package. A problem in a file that did not change is not reported.

### Fix problems

Some rules give a fix with each problem: the optional rules with `Safe` or `Unsafe` in the column Fix of [all rules](../rules.md), and each rule of your team that calls `add_fix`. The word `fix` makes these fixes.

### Make the fixes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/commands/fix.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```bash
gleam run -m our_standards -- fix
```

The tool does not change your files until it has proof. It copies the package to a temporary folder, and makes the fixes there, in rounds. In the copy only, each path dependency of `gleam.toml` and `manifest.toml` names its real folder, so the copy builds as the package does. In each round, each file gets the fixes of one rule. A fix can change more than one file: each edit goes to the file that it names, and the tool writes all the edits of a fix or none. Then the tool formats the changed files and runs the rules again. Each fix must remove its problem. When two fixes of a file change the same place, the tool makes the first one, and the other waits: the next round finds it at its new place, or finds its problem gone. The rounds stop when a run finds no fix to make. Each fix removes a problem, so the rounds end. As a guard, the tool also stops after 20 rounds, writes nothing, and names the rules whose fixes ran in the last two rounds.

Then the tool builds the copy and compares it with the package before the fixes:

- The code compiles, with no new warning.
- The compiled code of each module is the same. The tool reads the Erlang forms that Gleam writes, in any order, with no line numbers. A crash, such as a failed `let assert`, holds the place of its code in the source, and the tool also leaves out these places: a longer import moves them.
- The public interface, from `gleam export package-interface`, is the same. A new name for a label of a public function gives the same compiled code, but each caller that writes the label no longer compiles.
- No rule has more problems in a file than before.
- Each changed file has the same comment lines.
- The tests pass: the tool runs `gleam test` in the copy. A test can read a line number or the text of a file, so the same compiled code is not enough. When the package has no `test/<package>_test.gleam`, Gleam has no tests to run, and the output says so.

The proofs build the package for Erlang. So the package must have the Erlang target: a package for the JavaScript target gets no fix. The tool also holds the fixes of a file when the Erlang build leaves out some of its code: a function or a constant with `@target(javascript)`, or the Gleam body of a function with `@external(erlang, ...)`. A fix there can change the JavaScript code while the Erlang code stays the same.

When each proof passes, the tool writes the changed files. Before it writes, it compares each file of the package with the text that it copied. When one has changed, as when you saved it while `fix` worked, it writes nothing, and says so. A run without the word `fix` never writes a file.

One wrong fix does not stop the others. When a proof fails, the tool puts the files of the fixes in groups: two fixes that change one file are in the same group. It tries half of the groups, then the other half, and splits each half that fails again, until each group that fails is alone. Then it writes the fixes of the groups that pass, and lists each group that fails under `Not fixed:`, with the reason, and the rule, the place and the title of each of its fixes. The output says how many sets of fixes the tool tried, the first set with all the fixes. Each try builds the copy, and runs the tests only when the build and the other proofs pass. With 1,000 groups and one wrong group, the tool needs 19 to 21 tries in all, the first try of all the fixes included. A fix that fails a proof of the compiler, so that the package does not build, has a new warning, or has other compiled code or another public interface, is a fault of its rule, and the output says so: tell the author of the rule. When each group fails, the tool writes nothing.

A search can take long, so after each try the tool prints one line to stderr, with the number of the try, the number of files that its fixes may change, and its time in seconds, such as `fix: try 3, 12 files, 41.7 s`. The report on stdout does not change.

When a build after the fixes fails, the tool builds the package again with no fix. When that build fails too, the failure does not come from the fixes: something outside them changed while the tool worked, such as the source of a path dependency or a file of the package. No set of fixes can pass then, so the tool stops at once, writes nothing, and gives the output of the compiler. Make the package build, then run `fix` again. The same holds for the tests: when they fail with no fix, the tool stops.

The copy is as large as the package with its `build` folder. The tool removes it when the run ends, when the run fails, and when the system stops the program with `TERM` or `QUIT`, which then exits with 143 or 131. `KILL`, `USR1`, which makes a crash dump of Erlang, and Ctrl-C with abort in the break menu of Erlang end the program before it can remove anything. So at its start, each run of `fix` also removes the copies of earlier runs whose program no longer runs. It looks only in the folder for temporary files (`TMPDIR`, or `/tmp`), only at folders named `dream_quality_fix_<process>_<number>`, and never follows a link.

In this package, `src/shop.gleam` writes `price.get_price()` on line 4, and no other name of the file is `get_price`. The fix adds `get_price` to `import shop/price`, and writes `get_price()`:

### What fix says <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/fix.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Fixed 1 problem in 1 file:
  src/shop.gleam:4  Imports.NoNeedlessQualification  Import get_price

In a copy, the tool proved: the code compiles with no new warning, the tests pass, the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make.
The compiled code and the public interface are the same.
```

- `--show` makes the fixes in the copy and proves them, lists them, and writes nothing.
- `--rule=RULE` makes only the fixes of one rule. `fix` takes it in place of `--only`. A name that no rule of the standards has, a rule that is off, and a rule that finds problems and gives a fix to none of them stop the run with exit code 2 and write nothing. A rule that finds no problem gives `No fix to make.`
- `--unsafe` also makes the unsafe fixes. A rule makes a fix unsafe when the fix can change what the code does. Then the tool does not prove that the compiled code and the public interface are the same. The other proofs still run.
- `--choose=PATH:LINE:NUMBER` makes one suggestion. A rule gives suggestions when a person must decide, such as two names to pick from. `fix` does not make them, and lists each one with its place after the fixes. The number counts the suggestions of that line. After a choice, the next run numbers the suggestions that are left again, so run `fix` to see the places before each choice. A place that has no suggestion writes nothing, and the output gives the places of that file, at most 10. `--choose` goes alone: not with `--unsafe` or `--rule`, and one time only.
- `--recorded` also fixes the problems that the [baseline](baseline.md) records. Without it, `fix` leaves them, because the team decided to keep them for now.
- `--allow-uncommitted` also writes to a file that Git has not committed. Without it, the tool writes nothing when a file to change has changes that Git has not committed, or when Git ignores it, or when the package is not in a Git repository. So you can always see the changes of a fix with `git diff`, and undo them. The tool asks Git about the files of the fixes before it copies the package, and about the changed files again before it writes.
- Paths after `fix` choose the files that get fixes, as for a run.

The tool holds the fixes of a file, and says so, under `Not fixed:`, when the file is not formatted, because the formatter would change other lines too. This is stricter than formatting the file: you see only the lines of the fixes in `git diff`. It also holds them when the same two fixes meet at one place again in the next round, because each one brings back the place of the other, and when the Erlang build leaves out some code of the file. A fix that changes a held file waits too, whichever file its problem is in.

A fix can change a file that is not a Gleam module, such as a Markdown guide or `gleam.toml`. The proof of the same compiled code does not see such a file, so a safe fix of it must keep the package the same by its kind:

- In Markdown, a safe fix changes only the text outside the code. Each fence, block of indented code, HTML block and comment keeps its text, byte for byte. A fix can move them, as when it moves a section with its code, but it cannot change, add or remove one. Code in a fence can be a tested snippet.
- A safe fix of `gleam.toml` or `manifest.toml` never runs: they set how the package builds. The rule must make the fix unsafe, and `fix --unsafe` makes it.
- The tool proves a safe fix of no other kind of file. An unsafe fix of one runs with `--unsafe`.

When the tests fail with a set of fixes, the tool runs them again on the package with no fix, so the output says only what is certain. It lists the fixes of that set, and the output of `gleam test` with no terminal codes, and the files of these fixes stay as they were:

- When the tests pass with no fix, a fix changed what a test sees. A fix that changes what the code does is a fault of its rule. A test that reads the source of a file fails for any change of that file, such as a fixture whose line numbers a test checks: leave that file out of the rule with `set_exclude`, and run `fix` again.
- When the tests fail with no fix too, the tool cannot prove a fix with them, and stops after the first try. Make the tests pass, then run `fix` again. The output is the output of `gleam test` with no fix.

When the tool makes no fix, as when it holds each file, the output lists the held files and says nothing about the proofs.

### The terminal reporter

The terminal reporter puts the problems in groups by rule, in the order of the rule names. Each group starts with the rule, the count and the severity. Then comes the why of the rule, one time, when the rule has one. Then each problem has one line: the file, the line, the column, the rule in brackets, and the message. Diagnostics come before the groups, and the count comes last. A line break in a message, a path or a pattern shows as a space. The text has no color codes, so a pipe or a file gets plain text.

The team above has a file `src/cart.gleam`, with a `total` that is a `Float` and a function `cart_total`. This is its report. The rule `Shop.NoFloatTotal` of the [writing rules guide](writing-rules.md) has a why, and `Naming.NoModulePrefix` has none:

### The report of the team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/team.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.NoModulePrefix, 1 warning
src/cart.gleam:5:1: [Naming.NoModulePrefix] the function name starts with the module name cart: remove it, or name the module after its subject

Shop.NoFloatTotal, 1 error
  A `Float` cannot hold each cent. We lost 3 cents on a real order.
src/cart.gleam:1:1: [Shop.NoFloatTotal] Cart has a total that is a Float

2 problems.
```

The first problem is an error, so this run exits with code 1. A run that finds nothing prints `No problems.` and exits with code 0. A run that could not check your code says why, and exits with code 2:

### A run with no rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/no_rule.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
No rule that checks the code is on, so nothing was checked: the four rules of the exceptions only check the nolint comments for other rules. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.
```

The lines under the groups tell you what did not run:

- `Off:` names the rules that are off in the standards.
- `Not run:` names the rules that `--only` left out. A run with `--only` is not a full run, and this line says so.
- `Times:` shows the time and the files of each rule, with `--times`.
- `Settings:` shows the final settings of each rule, and the rules that are off, with `--config`. The `Off:` line is then left out, because this block names them.
- `Numbers:` shows the problems, the files with none and their percentage of each rule, with `--numbers`.
- `Exceptions:` counts the problems that a `nolint` comment covers, and the files that they are in. `--exceptions` lists each one with its reason. See [Exceptions](exceptions.md#each-run-counts-its-exceptions).
- `The run stopped with N diagnostics, so it is not complete. In the part that it checked:` comes before the count when a diagnostic stopped the run after it checked a part of the code. The count is only for that part.

A run that stopped before it checked a file, such as a run with a wrong argument or a problem of the rules, shows only its diagnostics. It has no count, no `Off:` and no `Not run:` line, because nothing ran. Each diagnostic says what to do. For a wrong argument, it says to add `--help`:

### A wrong argument <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/wrong_argument.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
unknown option: --json. Add --help to see the options
```

A file that cannot be read or parsed, and a finding at a place that is not in its file, is a diagnostic: `path:line:column: message`, or `path: message` when there is no place. A problem of the rules, a pattern or an argument is a diagnostic with no path.

### The agent reporter

`--reporter=agent` prints a short form for a coding agent. Each group is one line, with the why when the rule has one. Each problem is one line, then its line of code. The last line gives the count and the exit code. This is the same run of the team, with `gleam run -m our_standards -- --reporter=agent`:

### The agent report of the team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/team_agent.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.NoModulePrefix, 1 warning
- src/cart.gleam:5:1: the function name starts with the module name cart: remove it, or name the module after its subject
  code: pub fn cart_total(cart: Cart) -> Float {
Shop.NoFloatTotal, 1 error. Why: A `Float` cannot hold each cent. We lost 3 cents on a real order.
- src/cart.gleam:1:1: Cart has a total that is a Float
  code: pub type Cart {
Result: 2 problems, exit code 1.
```

When a diagnostic stops the run after it checked a part of the code, the agent reporter lists it under `The run stopped, so it is not complete:`, and the last line gives the count for that part, such as `Result: 2 problems in the part that it checked, exit code 2.` A run that stopped before it checked a file lists its diagnostics under `The run stopped before it checked a file:`, and the last line is `Result: nothing checked, exit code 2.`

### A reporter of your team

A reporter is a name and a function from the result of the run to text. Make one with `reporter.create_reporter`, add it with `standards.add_reporter`, and choose it with `--reporter=NAME`. A name that a reporter of the run already has stops the run with exit code 2: `the reporter name sarif is there already: give the reporter of the team another name`. The function gets a `result.RunResult`: the rules that ran, with their time, the problems, the exceptions with their reasons, the diagnostics, the rules that are off and the rules that did not run. `result.get_exit_code` gives the exit code of the run.

### Write a reporter of your own <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/count_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{type RunResult, get_problems}
import gleam/int.{to_string}
import gleam/list.{length}

/// A reporter that prints only the number of problems, for a script that
/// counts them. `--reporter=count` chooses it.
pub fn count_reporter() -> Reporter {
  create_reporter(name: "count", format: format_count)
}

fn format_count(run: RunResult) -> String {
  run
  |> get_problems
  |> length
  |> to_string
}
```

A name holds only letters, digits, `_` and `-`. The names `terminal`, `agent`, `sarif` and `github` belong to the tool. Two reporters with one name stop the run with exit code 2.

### Exit codes

| Exit code | When |
| --- | --- |
| 0 | Each rule of the run ran, and found no problem, or only warnings with `warn_fails` off |
| 1 | A problem at error severity, or a warning with `warn_fails` on |
| 2 | Something did not run: no rule that checks the code, a problem of the rules, a reporter or a pattern, no file to check, a rule that covers no file, a read or parse failure, a place outside a file, or a bad argument |

`fix` exits with 0 when it wrote each fix that it could make, or had none to make. It exits with 1 when it wrote some fixes and a fix failed its proof, so a script sees that a part is not made. It exits with 2 when it wrote nothing because of a failure: each fix failed its proof, or a check before the fixes stopped it. With `--show`, it writes nothing, and the codes say the same about the fixes that it would write. It does not report the problems that are left: run the rules again to see them.

With `--only`, the rules of the run are the one rule and the rules of the exceptions. Exit code 0 tells you that this rule found nothing. It does not tell you that the standards pass, and the `Not run:` line says so.

## The SARIF reporter

`--reporter=sarif` prints the run as one SARIF 2.1.0 log. SARIF is the OASIS standard for the output of tools that check code, so other tools can read the log. The tests check each log against the schema of OASIS.

This is the same run of the team, with `gleam run -m our_standards -- --reporter=sarif`. The time of each rule differs in each run:

### The SARIF log of the team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/team.sarif"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```json
{
  "$schema": "https://docs.oasis-open.org/sarif/sarif/v2.1.0/errata01/os/schemas/sarif-schema-2.1.0.json",
  "version": "2.1.0",
  "runs": [
    {
      "tool": {
        "driver": {
          "name": "dream_quality",
          "version": "1.0.0",
          "informationUri": "https://github.com/TrustBound/dream_quality",
          "rules": [
            {
              "id": "Exceptions.NoReason",
              "shortDescription": {
                "text": "A nolint comment gives its reason after --."
              },
              "fullDescription": {
                "text": "A reviewer can only check an exception that says why the rule does not hold here."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "error",
                "parameters": {}
              },
              "properties": {
                "input": "each_file",
                "settings": [],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            },
            {
              "id": "Exceptions.UnknownRule",
              "shortDescription": {
                "text": "A nolint comment names a rule of the run."
              },
              "fullDescription": {
                "text": "A comment with a misspelled rule name covers nothing, and the problem that it was meant for stays."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "error",
                "parameters": {}
              },
              "properties": {
                "input": "each_file",
                "settings": [],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            },
            {
              "id": "Exceptions.Repeated",
              "shortDescription": {
                "text": "A nolint comment does not repeat another for the same rule and line."
              },
              "fullDescription": {
                "text": "Two reasons for one exception leave a reviewer to guess which one is true."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "error",
                "parameters": {}
              },
              "properties": {
                "input": "each_file",
                "settings": [],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            },
            {
              "id": "Exceptions.Unused",
              "shortDescription": {
                "text": "A nolint comment covers a problem of its rule."
              },
              "fullDescription": {
                "text": "When the code changes and the problem goes away, a comment that stays would hide the next problem on that line."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "error",
                "parameters": {}
              },
              "properties": {
                "input": "each_file",
                "settings": [],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            },
            {
              "id": "Shop.NoFloatTotal",
              "shortDescription": {
                "text": "A field named `total` is not a `Float`."
              },
              "fullDescription": {
                "text": "A `Float` cannot hold each cent. We lost 3 cents on a real order."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "error",
                "parameters": {}
              },
              "properties": {
                "input": "each_file",
                "settings": [],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            },
            {
              "id": "Functions.FewParameters",
              "shortDescription": {
                "text": "A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "error",
                "parameters": {
                  "max_unlabelled": 2
                }
              },
              "properties": {
                "input": "each_file",
                "settings": [
                  {
                    "name": "max_unlabelled",
                    "description": "The most parameters without a label in one function.",
                    "int": 2
                  }
                ],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            },
            {
              "id": "Naming.NoModulePrefix",
              "shortDescription": {
                "text": "A public function name does not start with the module name."
              },
              "defaultConfiguration": {
                "enabled": true,
                "level": "warning",
                "parameters": {}
              },
              "properties": {
                "input": "each_file",
                "settings": [],
                "include": [],
                "exclude": [],
                "files": 1,
                "microseconds": 0
              }
            }
          ]
        }
      },
      "invocations": [
        {
          "executionSuccessful": true,
          "ruleConfigurationOverrides": [],
          "toolExecutionNotifications": []
        }
      ],
      "columnKind": "utf16CodeUnits",
      "results": [
        {
          "ruleId": "Shop.NoFloatTotal",
          "ruleIndex": 4,
          "level": "error",
          "message": {
            "text": "Cart has a total that is a Float"
          },
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/cart.gleam"
                },
                "region": {
                  "startLine": 1,
                  "startColumn": 1
                }
              }
            }
          ],
          "properties": {
            "code": "pub type Cart {",
            "column": 1,
            "span": [
              0,
              38
            ]
          }
        },
        {
          "ruleId": "Naming.NoModulePrefix",
          "ruleIndex": 6,
          "level": "warning",
          "message": {
            "text": "the function name starts with the module name cart: remove it, or name the module after its subject"
          },
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/cart.gleam"
                },
                "region": {
                  "startLine": 5,
                  "startColumn": 1
                }
              }
            }
          ],
          "properties": {
            "code": "pub fn cart_total(cart: Cart) -> Float {",
            "column": 1,
            "span": [
              40,
              95
            ]
          }
        }
      ],
      "properties": {
        "schemaVersion": 4,
        "warnFails": false,
        "quiet": false,
        "timed": false,
        "exceptionsListed": false,
        "strict": false,
        "shownProblems": "new",
        "packageFolder": "",
        "numbers": [
          {
            "rule": "Exceptions.NoReason",
            "problems": 0,
            "clean": 1,
            "whole": 1,
            "percent": "100"
          },
          {
            "rule": "Exceptions.UnknownRule",
            "problems": 0,
            "clean": 1,
            "whole": 1,
            "percent": "100"
          },
          {
            "rule": "Exceptions.Repeated",
            "problems": 0,
            "clean": 1,
            "whole": 1,
            "percent": "100"
          },
          {
            "rule": "Exceptions.Unused",
            "problems": 0,
            "clean": 1,
            "whole": 1,
            "percent": "100"
          },
          {
            "rule": "Shop.NoFloatTotal",
            "problems": 1,
            "clean": 0,
            "whole": 1,
            "percent": "0.0"
          },
          {
            "rule": "Functions.FewParameters",
            "problems": 0,
            "clean": 1,
            "whole": 1,
            "percent": "100"
          },
          {
            "rule": "Naming.NoModulePrefix",
            "problems": 1,
            "clean": 0,
            "whole": 1,
            "percent": "0.0"
          }
        ],
        "numbered": false,
        "start": {
          "reason": "only check, and a full run of a package with a baseline, compare with the commit where the branch began"
        },
        "offRules": [],
        "rulesNotRun": [],
        "notes": [],
        "exceptions": [],
        "documents": [],
        "recorded": [],
        "oldProblems": [],
        "gonePlaces": [],
        "staleLines": []
      }
    }
  ]
}
```

What the log holds:

- `tool.driver.rules`: first the rules that ran, in the order of the standards, then the rules that are off, then the rules that `--only` left out. The four rules of the exceptions are rules that ran, so they come first in a new standards. A rule has its description, its why as `fullDescription`, its link as `helpUri`, its severity as `level` and its settings as `parameters`. A rule that is off has `enabled: false`.
- `results`: one for each problem, with its rule, `level`, message and place. A `{` or `}` in a message is a brace of the text, because SARIF uses one brace for a placeholder.
- `fixes`: a result whose problem has a fix lists each fix, with its title as `description` and its safety in `properties`: `safe`, `unsafe` with `because`, or `suggestion`. Each edit is a `replacement` whose `deletedRegion` gives `byteOffset` and `byteLength`, because an edit replaces bytes. A fix that edits more than one file has an `artifactChanges` entry for each run of edits in the same file, in the order of the edits, so `report` shows the fix as the run did.
- `invocations`: `executionSuccessful` is `false` when a diagnostic stopped the run. A run that stopped before it checked a file has no `results` and no rules, as the schema allows for a log that is not of a scan, so no reader takes it for a clean run. Each diagnostic is a `toolExecutionNotifications` entry, with its place when it has one. `ruleConfigurationOverrides` turns off each rule that `--only` left out.
- `columnKind` is `utf16CodeUnits`: a column counts UTF-16 code units, as SARIF tools expect. The terminal counts graphemes, so the two columns differ on a line with an emoji before the problem.
- A path is a URI: a space is `%20`, and a letter outside ASCII is its UTF-8 bytes, such as `%C3%A9`. An absolute path starts with `file://`.
- What SARIF has no field for is in `properties`: the input, the patterns, the settings, the files and the time of each rule (`textPaths` names the files of a rule that reads text files), the guidance of a rule and of each of its parts (`guidance`, `partGuidances`), the rule package that gave a rule (`package`), the line of code of each problem, its better text (`suggestion`) and the part of the rule that it is about (`part`), and the version of the format (`schemaVersion`). The properties of the run hold the rest of the run: the exceptions with their reasons, the notes, the numbers, the baseline and the files of the standards.
- `--save-result=FILE` writes this log during a run, and `report FILE` shows it again with any reporter, as [CI and pull requests](pull-requests.md) does with the `github` reporter.
- A log keeps the version of its bags in `schemaVersion`, and `report` reads only the version of the dream_quality that runs it. A log from an older or a newer version stops `report` with exit code 2, and the message says both versions, such as "the file has the bags of version 3, and this dream_quality reads version 4". After an upgrade, run `check` again with `--save-result` to write a new log. A saved log is not a record to keep: the baseline and the numbers keep what lasts.

## Common pitfalls

- **`set_rule` for a rule that is not there.** It adds nothing, and the run stops with exit code 2. Use `add_rule` for a new rule.
- **A second copy with no name of its own.** Two rules with one name stop the run with exit code 2. Give the copy a name with `set_name`.
- **A pattern with a typo.** A pattern that matches no Gleam file stops the run with exit code 2, so check the message.
- **Paths on the command line.** They replace the paths of the standards. They do not add to them.
- **Paths in two packages.** Every path of one run must be in the same package.
- **The two excludes.** The `exclude` of the run takes files out of the package for every rule. The `exclude` of a rule only stops that rule from reporting there.
- **A run with every rule off.** It checks nothing, so it stops with exit code 2. Turn on at least one rule that checks the code. The four rules of the exceptions do not count.
- **A file that does not parse.** It is a diagnostic, not a problem, and the run exits with code 2. The diagnostic names the line and the column where the parser stopped. Fix the syntax first, or add the file to the `exclude` of the run when it is a fixture that must not parse.
- **An exclude for one function.** An `exclude` hides each problem of the rule in the whole file, from every reader. For one place, use a `nolint` comment with a reason, as [the exceptions guide](exceptions.md) shows.
- **`--only` in CI.** It runs one rule and the rules of the exceptions, so exit code 0 does not mean that the standards pass. Run every rule in CI.
- **A rule name in the wrong capitals.** `--only` and `explain` tell capitals apart. The message names the rule that the standards have.
- **Warnings in CI.** A warning does not fail the run until you call `set_warn_fails(standards, True)`.

## Where to go next

- [All rules](../rules.md): what each one reports, and when a team wants it.
- [Writing rules](writing-rules.md): write a rule of your team and add it here.
- [Exceptions](exceptions.md): turn off one rule on one line, with a reason.
- [The baseline](baseline.md): accept the problems of old code, so that only a new or worse problem fails a run.
