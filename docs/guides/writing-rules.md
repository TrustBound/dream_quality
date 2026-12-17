# Writing rules

Your team has standards that the built-in rules do not check. A public function name must be short enough to read at a glance, and every module under `src` must have a test module. This guide writes both rules, runs them, and adds them to the standards of your package.

## Contents

- [Write a rule with a setting](#write-a-rule-with-a-setting)
- [Write a rule that sees all files](#write-a-rule-that-sees-all-files)
- [Add your rules to your standards](#add-your-rules-to-your-standards)
- [How a rule works](#how-a-rule-works)
- [What an AllFiles rule sees](#what-an-allfiles-rule-sees)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Write a rule with a setting

The first rule reports a public function whose name is longer than `max_length` characters. Each team picks the number, so it is a setting.

1. Put this module in your package, for example as `dev/team/long_function_name.gleam`.

### A rule of your own <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/custom_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type FileFinding, type Files, type Finding, type IntSetting,
  type ModuleSnapshot, type Rule, type Settings, Finding, create_int_setting,
  create_rule, get_file_findings, get_int, set_int, set_severity,
}
import dream_quality/severity.{Warn}
import glance.{type Definition, type Function, Definition, Public}
import gleam/list
import gleam/string

/// A rule of your own, with a setting: a public function name has at most
/// `max_length` characters. The setting is a labelled argument, and the
/// check reads the same value back.
pub fn long_function_name(max_length max_length: Int) -> Rule {
  create_rule(
    name: "Team.LongFunctionName",
    description: "A public function name is short enough to read at a glance.",
    standards_url: "https://example.com/standards#long-function-name",
    check: get_long_name_findings,
  )
  |> set_int(max_length_setting(), max_length)
  |> set_severity(Warn)
}

fn max_length_setting() -> IntSetting {
  create_int_setting(
    name: "max_length",
    description: "The most characters in a public function name.",
    default: 30,
    minimum: 1,
  )
}

fn get_long_name_findings(
  files: Files,
  settings: Settings,
) -> List(FileFinding) {
  let max_length = get_int(settings, max_length_setting())
  get_file_findings(files, get_long_names_in_module(_, max_length))
}

fn get_long_names_in_module(
  snapshot: ModuleSnapshot,
  max_length: Int,
) -> List(Finding) {
  list.filter_map(snapshot.ast.functions, get_long_name_finding(_, max_length))
}

fn get_long_name_finding(
  definition: Definition(Function),
  max_length: Int,
) -> Result(Finding, Nil) {
  let Definition(definition: function, ..) = definition
  case function.publicity, string.length(function.name) > max_length {
    Public, True -> Ok(Finding(function.location, "shorten the function name"))
    _, _ -> Error(Nil)
  }
}
```

2. Run it on one file with `run_rules_on_file(path, [long_function_name(max_length: 30)])`. The result holds one `Team.LongFunctionName` offense for each public function with a name of more than 30 characters.
3. Change the number at the call. The check reads the same value back with `get_int`, so the rule needs no other change.

## Write a rule that sees all files

The second rule reports a module under `src` with no test module under `test`. One file alone cannot answer that, so the rule gets every file of the package in one call.

1. Put this module next to the first one.

### A rule that sees all files <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/all_files_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type File, type FileFinding, type Files, type Rule, type Settings, AllFiles,
  FileFinding, Finding, Source, Test, create_rule, get_files, get_snapshot,
  set_allowed_scopes, set_scope, set_severity,
}
import dream_quality/severity.{Warn}
import glance
import gleam/list

/// A rule of your own that sees all files together: every module under
/// `src` has a test module under `test`, so `src/app/user.gleam` needs
/// `test/app/user_test.gleam`. One file alone cannot answer that, so the
/// rule allows only the scope `AllFiles`.
pub fn tested_module() -> Rule {
  create_rule(
    name: "Team.TestedModule",
    description: "Every module under src has a test module under test.",
    standards_url: "https://example.com/standards#tested-module",
    check: get_untested_findings,
  )
  |> set_scope(AllFiles)
  |> set_allowed_scopes([AllFiles])
  |> set_severity(Warn)
}

fn get_untested_findings(
  files: Files,
  _settings: Settings,
) -> List(FileFinding) {
  let modules = get_files(files)
  let test_names =
    modules
    |> list.filter(is_test_module)
    |> list.map(get_module_name)
  modules
  |> list.filter(is_untested(_, test_names))
  |> list.map(create_untested_finding)
}

fn is_test_module(module: File) -> Bool {
  get_snapshot(module).kind == Test
}

fn get_module_name(module: File) -> String {
  get_snapshot(module).name
}

fn is_untested(module: File, test_names: List(String)) -> Bool {
  let snapshot = get_snapshot(module)
  case snapshot.kind, snapshot.name {
    Source, name -> !list.contains(test_names, name <> "_test")
    _, _ -> False
  }
}

fn create_untested_finding(module: File) -> FileFinding {
  FileFinding(
    file: module,
    finding: Finding(
      span: glance.Span(start: 0, end: 0),
      message: "no test module for this module",
    ),
  )
}
```

2. Note the two scope calls. `set_scope(AllFiles)` gives the check every file in one call. `set_allowed_scopes([AllFiles])` stops a team that sets the scope back to `EachFile`: such a run stops with exit code 2.
3. Run it from the command line, as the next section shows. A rule with the scope `AllFiles` needs the whole package, so `run_rules_on_file` gives it only the one file.

## Add your rules to your standards

Give your rules to your standards with `add_rule`, in a module of your own, and run it with `gleam run -m`. The [configuration guide](configuration.md#write-the-standards-of-your-package) shows the whole module. Your rules get the same severities, include and exclude patterns, `nolint` comments, `--explain`, JSON form and exit codes as the built-in rules.

## How a rule works

`create_rule` makes a rule from its name in the form `Department.Name`, a description, the link to the standard that it checks, and its check. It starts at error severity, with the scope `EachFile`, and covers every file. The `set_` functions change it, as the [configuration guide](configuration.md#the-rules) shows. Built-in rules and your own rules are the same type and run the same way.

A setting is a labelled argument of the function that makes the rule. `create_int_setting` describes a whole-number setting once: its name, a description, its default and its least value. The function gives the argument to `set_int`, and the check reads it back with `get_int`. So `--explain` and the JSON form show the value that the check uses. A value below the least value stops the run with exit code 2. A check that reads a setting that the rule never set gets the default of the setting, and `--explain` does not list that setting.

The check gets `Files` and the `Settings` of the rule, and returns one `FileFinding` for each offense. `get_files` gives the files of the call, and `get_snapshot` gives the `ModuleSnapshot` of one file. A snapshot holds:

- the path
- the module name as an `import` writes it (`src/shop/cart.gleam` is `shop/cart`)
- the kind: `Source`, `Test` or `Dev`, from the first `src`, `test` or `dev` folder of the path
- the source
- the glance syntax tree

A check always reads a list of files, so it never expects exactly one file. A rule whose findings in a file depend only on that file uses `get_file_findings(files, check)`. It runs a check of one snapshot on each file.

The scope says which files one call of the check gets:

- **`EachFile`**: one call for each file, with that one file. The four built-in rules use it.
- **`AllFiles`**: one call, with every file of the package. Use it for a check that needs them all, such as public code that nothing uses, or a module with no test.

Each `FileFinding` names the `File` that it belongs to. So the line, the column, the severity, the excludes and the `nolint` comments work the same for both scopes. Only a run makes `Files` or a `File`, so a finding can only name a file that the check got.

## What an AllFiles rule sees

- **The whole package, whatever the paths of the run.** When such a rule is on, the command reads every Gleam file under the package root. So a rule such as "nothing uses this" never answers from a part of the package. The paths of the run, from the command line or the standards, choose only which files report offenses.
- **Not the files that the `exclude` of the run covers.** The `exclude` of the run takes a file out of the package. Use it for files that are not part of the package, such as fixtures that do not parse. The rule does not see those files, so a function that only an excluded file uses can look unused.
- **The files that the `exclude` of the rule covers.** The `exclude` of a rule only stops the rule from reporting in those files. The rule still sees them.
- **Nothing, when a file does not parse.** If a file of the package cannot be read or parsed, the run reports it and exits with code 2, and no `AllFiles` rule runs. The `EachFile` rules still run on the other files.

With no `AllFiles` rule on, the command reads only the files that it reports on.

`run_rules_on_package(files, rules)` is the same run in the library. Each file is a `CheckedFile`, which reports offenses and can name rules that it skips, or a `ContextFile`, which `AllFiles` rules see and which reports nothing. A file that cannot be read or parsed gives an error in its `FileOutcome`. `run_rules` and `run_rules_on_file` give every check only the one file.

## Common pitfalls

- **A bad name stops the run.** The name is empty, or it has a character other than a letter, a digit, `.` or `_`. Then a `nolint` comment cannot name it, and the run stops with exit code 2.
- **A check that expects one file.** A check gets a list, also for `EachFile`. Read the list with `get_files` or `get_file_findings`.
- **A forgotten `set_allowed_scopes`.** Without it, a team can run an `AllFiles` rule with `EachFile`. The check then sees one file at a time and gives wrong answers.
- **A setting that the rule never set.** The check gets the default, and `--explain` does not show the setting. Call `set_int` in the function that makes the rule.
- **An unused function that is used only in an excluded file.** An `AllFiles` rule does not see the files under the `exclude` of the run. Use the `exclude` of the rule to stop reports and keep the files in view.
- **A file that does not parse.** No `AllFiles` rule runs until the file parses.

## Where to go next

- [Configuration and the command line](configuration.md): add your rules to the standards of your package and run them in CI.
- [Suppressions](suppressions.md): turn off your rule on one line, with a reason.
- [Rules](rules.md): the built-in rules, as examples of real checks.
