# Configuration and the command line

## Your package's standards <a href="https://github.com/TrustBound/dream_standards/blob/0.1.0/test/snippets/team_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_standards.{
  default_rules, few_parameters, no_module_prefix, set_severity,
}
import dream_standards/cli.{type CliOutcome}
import dream_standards/severity.{Warn}
import dream_standards/standards.{
  type Standards, add_rule, create_standards, set_exclude, set_rule,
}
import snippets/all_files_rule.{tested_module}

/// The package's own command: `gleam run -m team_standards`. It runs the
/// team's standards, prints the report, and exits with the code of the run.
pub fn main() -> Nil {
  cli.run_command(get_team_standards())
}

/// The same run as a function, for a test: the outcome holds the exit code
/// and the output.
pub fn run_team_rules(arguments: List(String)) -> CliOutcome {
  cli.run_with(arguments, get_team_standards())
}

/// The default rules with one of them made a warning, the parameter rule
/// and the team's own rule added, and the fixtures left out of the package.
/// `set_rule` changes a rule that is there; `add_rule` adds a new one.
fn get_team_standards() -> Standards {
  create_standards(default_rules())
  |> set_rule(no_module_prefix() |> set_severity(Warn))
  |> add_rule(few_parameters(max_unlabelled: 2))
  |> add_rule(tested_module())
  |> set_exclude(["test/fixtures/**"])
}
```

All settings are Gleam code, so the compiler checks them. A package with standards of its own puts a module like this one in `dev/`, such as `dev/team_standards.gleam`, and runs it with `gleam run -m team_standards`. Without such a module, `gleam run -m dream_standards` runs the default rules with their default settings over the whole package.

`cli.run_command(standards)` is the whole command: it reads the arguments, prints the report and exits with the code of the run. `cli.run_with(arguments, standards)` is the same run as a function that returns the exit code and the output, for a test.

### The rules

`default_rules()` is the list of built-in rules that are on by default, each with its default settings. Give it to `create_standards`, then add and change rules with these functions:

| Function | What it does |
| --- | --- |
| `add_rule(standards, rule)` | Adds a rule at the end and keeps every rule that is there. Use it for a new rule and for each copy of a rule |
| `set_rule(standards, rule)` | Replaces the rule with the same name, in its place. With no such rule, it adds nothing and the run stops with exit code 2 |
| `set_severity(rule, severity)` | `Error`, `Warn` or `Off`. A rule that is off does not run, and its `nolint` comments are inert |
| `set_include(rule, patterns)` | The files that the rule reports on. The default, an empty list, is every file |
| `set_exclude(rule, patterns)` | The files that the rule does not report on, even when its include matches them |
| `set_scope(rule, scope)` | `EachFile` or `AllFiles`: what one call of the check gets. See [the rules guide](rules.md#write-a-rule-that-sees-all-files) |
| `set_name(rule, name)` | A name of its own, for a second copy of a rule. Reports, `nolint` comments, `--explain` and the JSON form use it |

A rule's settings are the labelled arguments of the function that makes it, such as `no_nested_case(max_depth: 2)` or `few_parameters(max_unlabelled: 2)`. A value of the wrong type, a misspelled setting and a setting of another rule do not compile.

### Run one rule more than once <a href="https://github.com/TrustBound/dream_standards/blob/0.1.0/test/snippets/rule_copies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_standards.{
  default_rules, few_parameters, set_exclude, set_include, set_name,
}
import dream_standards/standards.{type Standards, add_rule, create_standards}

/// The default rules with two copies of the parameter rule: at most 2
/// parameters without a label outside the tests, and at most 4 in them.
/// `add_rule` keeps every rule, so each copy needs a name of its own.
pub fn get_standards_with_copies() -> Standards {
  let tests = ["test/**"]
  create_standards(default_rules())
  |> add_rule(few_parameters(max_unlabelled: 2) |> set_exclude(tests))
  |> add_rule(
    few_parameters(max_unlabelled: 4)
    |> set_name("Functions.FewParametersInTests")
    |> set_include(tests),
  )
}
```

A package can run the same rule more than once, each copy with a name of its own and its own settings, severity, scope and files. Add each copy with `add_rule`. A copy that you forget to name has the name of the first rule, and the run stops with exit code 2, so neither copy hides the other. When two copies cover the same file, both run and both report; neither wins over the other. A `nolint` comment names one copy and leaves the other reporting. A rule with no name of its own keeps the name that its author gave it.

### The run

| Function | What it does |
| --- | --- |
| `create_standards(rules)` | A run of the rules over the whole package, with no excluded files, where only an error fails the run |
| `set_paths(standards, paths)` | The folders and files to lint when the command line names no paths, relative to the package root |
| `set_exclude(standards, patterns)` | The files that are not part of the package: no rule reads them, not even an `AllFiles` rule. Use it for files such as fixtures that do not parse |
| `set_warn_fails(standards, True)` | A warning fails the run with exit code 1 |

Patterns are relative to the package root. `*` matches within one folder name, and `**` matches any number of folders, none included.

### What the run checks first

The compiler cannot check everything. Before it reads a file, the run checks the rules, and each problem is a diagnostic with exit code 2:

- Two rules with the same name. Give one of them its own name with `set_name`.
- A rule name that is empty, or that has a character other than a letter, a digit, `.` or `_`, so that a `nolint` comment cannot name it.
- A `set_rule` with no rule of that name to replace. Use `add_rule` for a rule that is not there yet.
- A setting below its least value, such as `max_depth: 0`.
- A scope that the rule does not allow, such as `EachFile` for a rule that needs the whole package.

After it finds the package, the run checks each pattern of the run's `exclude` and of each rule's include and exclude. A pattern that matches no Gleam file of the package is most likely a typo, so it is a diagnostic with exit code 2. The run still lints the files and reports their offenses.

## The command line

The command runs with `gleam run -m dream_standards`, or with your own module, with paths after `--`, such as `gleam run -m dream_standards -- src`. Each path is a file or a folder, and every path must be in the same package. Command line paths replace the paths of the standards.

- `--json` prints the JSON form.
- `--explain RULE` prints the rule as the run has it: its severity, scope, settings, the files it covers and skips, its description and the link to its standard.
- `--help` or `-h` prints the usage.

In the text form, each offense is one line, then a count:

```text illustration
src/pool.gleam:7:1: [Naming.NoModulePrefix: error] the function name starts with the module name pool: remove it, or start the name with a verb
1 offense(s)
```

A file that cannot be read or parsed is a diagnostic: `path:line:column: message`, or `path: message` when there is no place. A problem of the rules or a pattern is a diagnostic with no path.

| Exit code | When |
| --- | --- |
| 0 | No offense, or only warnings with `warn_fails` off |
| 1 | An offense at error severity, or a warning with `warn_fails` on |
| 2 | A diagnostic: a problem of the rules or a pattern, a read or parse failure, or a bad argument |

## The JSON form

`--json` prints one object. Its `schema_version` is 3. `rules` is a list of the rules of the run, each with `name`, `severity`, `scope` (`each_file` or `all_files`), `include`, `exclude`, `settings` (an object of each setting's name and value) and `standards_url`. `diagnostics` is a list of objects with `path`, `line`, `column` and `message`; `line` and `column` are `null` when there is no place. `offenses` is a list of objects with `path`, `line`, `column`, `rule`, `severity`, `message` and `standards_url`, which is `null` for a `nolint` offense.

### Read the rule of each offense <a href="https://github.com/TrustBound/dream_standards/blob/0.1.0/test/snippets/read_json.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_standards/cli
import gleam/dynamic/decode
import gleam/json

/// Runs the command line with `--json` and reads the rule of each offense
/// from the JSON form.
pub fn get_offense_rules(
  path: String,
) -> Result(List(String), json.DecodeError) {
  let outcome = cli.run(["--json", path])
  let rule = decode.at(["rule"], decode.string)
  json.parse(outcome.output, decode.at(["offenses"], decode.list(rule)))
}
```
