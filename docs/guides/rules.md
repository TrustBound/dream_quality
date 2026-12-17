# Rules

Dream Quality has four rules. Each rule checks one part of the [Dream coding standards](https://github.com/TrustBound/dream/tree/main/docs). The first three are in `default_rules()`, on at error severity. The fourth has a number that each team picks, so a package adds it to its [standards](configuration.md). The standards can also make any rule a warning, turn it off, or change its settings.

| Rule | Settings | What it flags |
| --- | --- | --- |
| `Lint.NoNestedCase` | `max_depth`, default 1 | A `case` more than `max_depth` levels deep |
| `Lint.NoErrorDiscard` | | A pattern that drops the reason of an `Error`, in a `case` directly on a call |
| `Naming.NoModulePrefix` | | A public function whose name starts with the module name and has no `_to_` |
| `Functions.FewParameters` | `max_unlabelled`, not in the defaults | A function with more than `max_unlabelled` parameters without a label |

The examples below are files that the tests lint. The tests check that each rule flags the first function of its example and nothing else.

A rule reports only what it can know for certain. If correct code could get a report, the rule claims less.

## Lint.NoNestedCase

### A nested case and its fix <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/nested_case.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: a case inside a case clause.
pub fn format_reply(status: Int, body: String) -> String {
  case status {
    200 ->
      case body {
        "" -> "empty"
        _ -> body
      }
    _ -> "failed"
  }
}

/// Passes: the inner case is a helper with a name.
pub fn format_reply_with_helper(status: Int, body: String) -> String {
  case status {
    200 -> format_body(body)
    _ -> "failed"
  }
}

fn format_body(body: String) -> String {
  case body {
    "" -> "empty"
    _ -> body
  }
}
```

The offense is on the inner `case`. A helper with a name says what the inner choice is about, and each function stays one table of clauses.

`no_nested_case(max_depth: 2)` allows one `case` inside another and flags the third level. A `case` in the subject of another `case` counts as one level down, the same as one in a clause. The least value is 1.

## Lint.NoErrorDiscard

### A dropped reason and its fixes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/error_reason_discard.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int
import gleam/io

pub type PortError {
  NotANumber(text: String)
}

/// Flagged: the fallback hides why the port could not be read.
pub fn parse_port(text: String) -> Result(Int, PortError) {
  case parse_port_number(text) {
    Ok(port) -> Ok(port)
    Error(_) -> Ok(8080)
  }
}

/// Passes: the reason goes up to the caller.
pub fn parse_port_or_fail(text: String) -> Result(Int, PortError) {
  case parse_port_number(text) {
    Ok(port) -> Ok(port)
    Error(reason) -> Error(reason)
  }
}

/// Passes: the `Result` has a name first, and the name keeps the reason.
pub fn parse_port_after_log(text: String) -> Int {
  let parsed = parse_port_number(text)
  log_failure(parsed)
  case parsed {
    Ok(port) -> port
    Error(_) -> 8080
  }
}

/// Passes: `int.parse` fails with `Nil`, so there is no reason to keep.
pub fn parse_port_or_default(text: String) -> Int {
  case int.parse(text) {
    Ok(port) -> port
    Error(Nil) -> 8080
  }
}

fn log_failure(parsed: Result(Int, PortError)) -> Nil {
  case parsed {
    Ok(_) -> Nil
    Error(NotANumber(text:)) -> io.println_error("not a port: " <> text)
  }
}

fn parse_port_number(text: String) -> Result(Int, PortError) {
  case int.parse(text) {
    Ok(port) -> Ok(port)
    Error(Nil) -> Error(NotANumber(text:))
  }
}
```

The rule looks only at a `case` directly on a function call, also through a pipe. The value of a call has no name, so a pattern that drops its reason loses it for good. Two patterns drop it:

- `Error(_)` or `Error(_reason)`, also inside a tuple, a list, another constructor or one alternative of a clause. A pattern under `as` keeps the whole value, so `Error(_) as failure` passes.
- `_` or `_name` in a `case` on one call, when every other pattern is `Ok(..)`. Then each `Error` comes to the `_`.

A `case` on a name gets no report, because the name can still hold the reason. To handle the reason first, put the `Result` in a name, as `parse_port_after_log` does. When the error type is `Nil`, as with `int.parse`, write `Error(Nil)`.

A module that declares or imports its own `Error` or `Ok` constructor gets no report for that constructor, because the pattern may not be a `Result`.

## Naming.NoModulePrefix

### A name that repeats the module <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/pool.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub type Pool {
  Pool(size: Int)
}

/// Flagged: the module is the namespace, so `pool.pool_size` says pool
/// twice.
pub fn pool_size(pool: Pool) -> Int {
  pool.size
}

/// Passes: the name starts with a verb, so a caller writes `pool.get_size`.
pub fn get_size(pool: Pool) -> Int {
  pool.size
}

/// Passes: a conversion from the module's own type may start with the
/// module name.
pub fn pool_to_string(pool: Pool) -> String {
  "pool of " <> int_to_string(pool.size)
}

fn int_to_string(size: Int) -> String {
  case size {
    1 -> "1"
    _ -> "many"
  }
}
```

The module is the namespace: a caller writes `pool.get_size(pool)`, so `pool_size` says pool twice. The rule checks only public functions, and only the last segment of the module path (`app/pool` is `pool`). It skips external functions and test modules. A name with `_to_` gets no report, because it can be a conversion from the module's own type, such as `pool_to_string(pool: Pool)`. The rule cannot see whether the first argument has that type, so it claims less.

When the module name is a verb, such as `format`, the function `format_price` gets a report. Name the module after its subject instead, such as `price`.

## Functions.FewParameters

### Parameters without labels and their fix <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/few_parameters.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged with `few_parameters(max_unlabelled: 2)`: which number is the
/// timeout?
pub fn run_jobs(jobs: List(String), limit: Int, timeout: Int) -> Int {
  limit + timeout + count(jobs)
}

/// Passes: the labels say what each number is at the call.
pub fn run_jobs_labelled(
  jobs: List(String),
  limit limit: Int,
  timeout timeout: Int,
) -> Int {
  limit + timeout + count(jobs)
}

fn count(jobs: List(String)) -> Int {
  case jobs {
    [] -> 0
    [_, ..rest] -> 1 + count(rest)
  }
}
```

The offense is on the function. Two values of the same type can swap at the call and the code still compiles; a label says what each one is. The rule counts the parameters without a label of every top-level function, public or private, and flags a function with more than `max_unlabelled` of them. `few_parameters(max_unlabelled: 0)` asks for a label on every parameter. The least value is 0.

## Run the default rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_errors.{type Error}
import dream_quality.{
  type Offense, type StandardsError, default_rules, run_rules_on_file,
}
import gleam/list
import gleam/result

/// Runs the default rules over one file and returns the rule of each
/// offense, in the order of the file.
pub fn get_rule_names_in_file(
  path: String,
) -> Result(List(String), Error(StandardsError)) {
  use report <- result.map(run_rules_on_file(path, default_rules()))
  list.map(report.offenses, get_rule)
}

fn get_rule(offense: Offense) -> String {
  offense.rule
}
```

`run_rules_on_file` reads the file, parses it, runs the rules you give it, and applies the `nolint` comments of the file. The rules are all its settings: it reads no other file. An error is a `dream_errors.Error(StandardsError)`, with `FileUnreadable` or `SourceUnparseable` as its cause.

## Write a rule of your own <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/custom_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

`create_rule` makes a rule from its name in the form `Department.Name`, a description, the link to the standard it checks, and its check. It starts at error severity, with the scope `EachFile`, covering every file. The `set_` functions change it, as the [configuration guide](configuration.md#the-rules) shows. Built-in rules and your own rules are the same type and run the same way.

A setting is a labelled argument of the function that makes the rule. `create_int_setting` describes a whole-number setting once: its name, a description, its default and its least value. The function passes the argument to `set_int`, and the check reads it back with `get_int`, so `--explain` and the JSON form show the value that the check uses. A value below the least value stops the run with exit code 2. A check that reads a setting that the rule never set gets the setting's default, and `--explain` does not list that setting.

The check gets `Files` and the rule's `Settings`, and returns one `FileFinding` for each offense. `get_files` gives the files of the call, and `get_snapshot` gives the `ModuleSnapshot` of one file: the path, the module name as an `import` writes it (`src/shop/cart.gleam` is `shop/cart`), the kind (`Source`, `Test` or `Dev`, from the first `src`, `test` or `dev` folder of the path), the source and the glance AST. A check always reads a list of files, so it never assumes that it got one file. A rule whose findings in a file depend only on that file uses `get_file_findings(files, check)`, which runs a check of one snapshot on each file. Run your rule with `run_rules_on_file(path, [long_function_name(max_length: 30)])`, or add it to your standards with `add_rule`.

## Write a rule that sees all files <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/all_files_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

The scope says which files one call of the check gets:

- **`EachFile`**: one call for each file, with that one file. The four built-in rules use it.
- **`AllFiles`**: one call, with every file of the package. Use it for a check that needs them all, such as public code that nothing uses, or a module with no test.

Each `FileFinding` names the `File` that it belongs to, so the line, the column, the severity, the excludes and the `nolint` comments work the same for both scopes. Only a run makes `Files` or a `File`, so a finding can only name a file that the check got.

What an `AllFiles` rule sees:

- **The whole package, whatever the paths of the run.** When such a rule is on, the command reads every Gleam file under the package root, so a rule such as "nothing uses this" never answers from a part of the package. The paths of the run, from the command line or the standards, choose only which files report offenses.
- **Not the files that the run's `exclude` covers.** The run's `exclude` takes a file out of the package: use it for files that are not part of the package, such as fixtures that do not parse. The rule does not see those files, so a function that only an excluded file uses can look unused.
- **The files that the rule's own `exclude` covers.** A rule's `exclude` only stops the rule reporting in those files. The rule still sees them.
- **Nothing, when a file does not parse.** If a file of the package cannot be read or parsed, the run reports it and exits 2, and no `AllFiles` rule runs. The `EachFile` rules still run on the other files.

With no `AllFiles` rule on, the command reads only the files that it reports on.

`run_rules_on_package(files, rules)` is the same run in the library. Each file is a `CheckedFile`, which reports offenses and can name rules that it skips, or a `ContextFile`, which `AllFiles` rules see and which reports nothing. A file that cannot be read or parsed gives an error in its `FileOutcome`. `run_rules` and `run_rules_on_file` give every check only the one file.

## Run your own rules from the command line

Give your rules to `create_standards` in a module of your own, and run it with `gleam run -m`. The [configuration guide](configuration.md#your-packages-standards) shows the whole module. Your rules get the same severities, include and exclude patterns, `nolint` comments, `--explain`, JSON form and exit codes as the built-in rules.
