# Configuration and the command line

Your team picked its rules, and now CI must check them. This guide writes the standards of one team into its package, runs them, and reads the output. The team in the example uses a rule of its own and two optional rules. Your team can use others. To pick them first, read [Choose the rules of your team](choosing-rules.md).

## Contents

- [Write the standards of your package](#write-the-standards-of-your-package)
- [The rules](#the-rules)
- [Run one rule more than once](#run-one-rule-more-than-once-)
- [The run](#the-run)
- [What the run checks first](#what-the-run-checks-first)
- [The command line](#the-command-line)
- [The JSON form](#the-json-form)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Write the standards of your package

1. Make a module in `dev/`, such as `dev/our_standards.gleam`. You can start from this blank file. It runs no rule yet, so it stops with exit code 2 and says how to add one.

### Start your standards <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/blank_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command}
import dream_quality/standards.{create_standards}

pub fn main() -> Nil {
  create_standards()
  |> run_command
}
```

2. Add the rules that your team picked. This is the file of one team. Its own rule, `no_float_total`, comes from the [writing rules guide](writing-rules.md#give-a-rule-examples-a-why-and-a-link).

### The standards of one team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/team_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/command.{run_command}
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
  run_command(get_team_standards())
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

3. Run it from the package root with `gleam run -m our_standards`. It prints one line for each offense, then a count, as [the report of the team](#the-report-of-the-team-) shows.
4. Fix each offense, or turn off one rule on one line with a [suppression](suppressions.md).
5. Add the same command to CI. The command exits with code 1 for an offense at error severity, and with code 2 for a diagnostic, so CI fails on both.

All settings are Gleam code, so the compiler checks them. `run_command(standards)` is the whole command: it reads the arguments, prints the report and exits with the code of the run.

### The rules

`create_standards()` starts with no rule. Add and change rules with these functions:

| Function | What it does |
| --- | --- |
| `add_rule(standards, rule)` | Adds a rule at the end and keeps every rule that is there. Use it for a new rule and for each copy of a rule |
| `set_rule(standards, rule)` | Replaces the rule with the same name, in its place, such as a rule of standards that another module made. With no such rule, it adds nothing and the run stops with exit code 2 |
| `set_severity(rule, severity)` | `Error`, `Warn` or `Off`. A rule that is off does not run, and its `nolint` comments do nothing |
| `set_include(rule, patterns)` | The files that the rule reports on. The default, an empty list, is every file |
| `set_exclude(rule, patterns)` | The files that the rule does not report on, also when its include matches them |
| `set_scope(rule, scope)` | `EachFile` or `AllFiles`: what one call of the check gets. See the [writing rules guide](writing-rules.md#how-a-rule-works) |
| `set_name(rule, name)` | A name of its own, for a second copy of a rule. Reports, `nolint` comments, `--explain` and the JSON form use it |

The settings of a rule are the labelled arguments of the function that makes it, such as `no_nested_case(max_depth: 2)` or `few_parameters(max_unlabelled: 2)`. A value of the wrong type, a misspelled setting and a setting of another rule do not compile.

### Run one rule more than once <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rule_copies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

A package can run the same rule more than once. Each copy has a name of its own, and its own settings, severity, scope and files. Add each copy with `add_rule`. A copy that you forget to name has the name of the first rule, and the run stops with exit code 2, so neither copy hides the other. When two copies cover the same file, both run and both report. A `nolint` comment names one copy and leaves the other reporting. A rule with no name of its own keeps the name that its author gave it.

### The run

| Function | What it does |
| --- | --- |
| `create_standards()` | A run with no rule over the whole package, with no excluded files, where only an error fails the run |
| `set_paths(standards, paths)` | The folders and files to lint when the command line names no paths, relative to the package root |
| `set_exclude(standards, patterns)` | The files that are not part of the package: no rule reads them, also not an `AllFiles` rule. Use it for files such as fixtures that do not parse |
| `set_warn_fails(standards, True)` | A warning fails the run with exit code 1 |

Patterns are relative to the package root. `*` matches within one folder name, and `**` matches any number of folders, also none.

### What the run checks first

The compiler cannot check everything. Before it reads a file, the run checks the rules. Each problem is a diagnostic with exit code 2:

- No rule that is on. A run that checks nothing must not look clean, so it says how to add the first rule.
- Two rules with the same name. Give one of them its own name with `set_name`.
- A rule name that does not have the form `Department.Name`: two parts or more, split by dots, each made of letters, digits and `_`. A `nolint` comment must be able to name the rule.
- The rule name `nolint`, in any case. The tool reports the problems of `nolint` comments under this name, so a rule cannot have it.
- A `set_rule` with no rule of that name to replace. Use `add_rule` for a rule that is not there yet.
- A setting below its least value, such as `max_depth: 0`.
- A scope that the rule does not allow, such as `EachFile` for a rule that needs the whole package.
- An example that the rule gets wrong: it does not report the bad source, it reports the good source, or a source does not parse.

After it finds the package, the run checks each pattern: the `exclude` of the run, and the include and exclude of each rule. A pattern that matches no Gleam file of the package is most likely a typo, so it is a diagnostic with exit code 2. The run still lints the files and reports their offenses.

A run that checks nothing must not look clean. These are diagnostics with exit code 2 too:

- The run has no Gleam file to check. The paths hold none, the package is empty, or the `exclude` of the run covers every file.
- A rule that is on covers no file of the package. Each of its patterns matches a file, but together with the `exclude` of the run they leave none. For example, the include and the exclude of the rule are both `src/**`.

A run on a part of the package, such as `-- src/pool.gleam`, is different. A rule that covers no file of that part, but covers files of the package, is correct, and the run goes on.

## The command line

The command runs with your own module, with paths after `--`, such as `gleam run -m our_standards -- src`. Each path is a file or a folder, and every path must be in the same package. Paths on the command line replace the paths of the standards.

- `--json` prints the JSON form.
- `--explain RULE` prints the rule as the run has it: its severity, scope, description, settings, the files that it covers and skips, and its why and its link when it has them. Each part is one line.
- `--help` or `-h` prints the usage.

In the text form, each offense and each diagnostic is one line, then a count. A line break in a message, a path or a pattern shows as a space. The JSON form keeps the text as it is.

The team above has a file `src/cart.gleam`, with a `total` that is a `Float` and a function `cart_total`:

### The report of the team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/team.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
src/cart.gleam:1:1: [Shop.NoFloatTotal: error] Cart has a total that is a Float
src/cart.gleam:5:1: [Naming.NoModulePrefix: warn] the function name starts with the module name cart: remove it, or name the module after its subject
2 offense(s)
```

The first offense is an error, so this run exits with code 1. A run that finds nothing prints `0 offense(s)` and exits with code 0. A run that could not check your code says why, and exits with code 2:

### A run with no rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/no_rule.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
No rule is on, so nothing was checked. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.
0 offense(s)
1 diagnostic(s)
```

A file that cannot be read or parsed, and a finding at a place that is not in its file, is a diagnostic: `path:line:column: message`, or `path: message` when there is no place. A problem of the rules or a pattern is a diagnostic with no path.

| Exit code | When |
| --- | --- |
| 0 | No offense, or only warnings with `warn_fails` off |
| 1 | An offense at error severity, or a warning with `warn_fails` on |
| 2 | A diagnostic: no rule that is on, a problem of the rules or a pattern, no file to check, a rule that covers no file, a read or parse failure, a place outside a file, or a bad argument |

## The JSON form

`--json` prints one object, with these fields:

- `schema_version`: 1.
- `rules`: the rules of the run. Each has `name`, `severity`, `scope` (`each_file` or `all_files`), `include`, `exclude`, `settings` (an object of the name and the value of each setting), `why` and `link`. `why` and `link` are `null` when the rule has none.
- `diagnostics`: objects with `path`, `line`, `column` and `message`. `line` and `column` are `null` when there is no place.
- `offenses`: objects with `path`, `line`, `column`, `rule`, `severity`, `message` and `link`. `link` is `null` when the rule has none, and for a `nolint` offense.

## Common pitfalls

- **`set_rule` for a rule that is not there.** It adds nothing, and the run stops with exit code 2. Use `add_rule` for a new rule.
- **A second copy with no name of its own.** Two rules with one name stop the run with exit code 2. Give the copy a name with `set_name`.
- **A pattern with a typo.** A pattern that matches no Gleam file stops the run with exit code 2, so check the message.
- **Paths on the command line.** They replace the paths of the standards. They do not add to them.
- **Paths in two packages.** Every path of one run must be in the same package.
- **The two excludes.** The `exclude` of the run takes files out of the package for every rule. The `exclude` of a rule only stops that rule from reporting there.
- **A run with every rule off.** It checks nothing, so it stops with exit code 2. Turn on at least one rule.
- **Warnings in CI.** A warning does not fail the run until you call `set_warn_fails(standards, True)`.

## Where to go next

- [All optional rules](../rules.md): what each one reports, and when a team wants it.
- [Writing rules](writing-rules.md): write a rule of your team and add it here.
- [Suppressions](suppressions.md): turn off one rule on one line, with a reason.
