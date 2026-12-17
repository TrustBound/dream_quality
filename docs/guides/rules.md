# Rules

Your package has code that is hard to read or that loses the reason of an error, and you want to find it before a review does. This guide runs two optional rules on one file, reads each report, and fixes the code. Then it shows each optional rule: the code that gets a report, the code that passes, and the settings.

## Contents

- [Find and fix the offenses in a file](#find-and-fix-the-offenses-in-a-file)
- [The optional rules](#the-optional-rules)
- [Lint.NoNestedCase](#lintnonestedcase)
- [Lint.NoErrorDiscard](#lintnoerrordiscard)
- [Naming.NoModulePrefix](#namingnomoduleprefix)
- [Functions.FewParameters](#functionsfewparameters)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Find and fix the offenses in a file

You have a module, `src/app.gleam`, with a `case` inside another `case`. You want a list of what is wrong with it.

1. Add Dream Quality as a dev dependency, as the [installation steps of the README](https://github.com/TrustBound/dream_quality#installation) show.
2. Copy this function into a test or a dev module. It runs two rules on one file and returns the rule of each offense.

### Run two rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_errors.{type Error}
import dream_quality.{type Offense, type QualityError, run_rules_on_file}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import gleam/list
import gleam/result

/// Runs two rules over one file and returns the rule of each offense, in
/// the order of the file.
pub fn get_rule_names_in_file(
  path: String,
) -> Result(List(String), Error(QualityError)) {
  let rules = [no_nested_case(max_depth: 1), no_error_discard()]
  use report <- result.map(run_rules_on_file(path, rules))
  list.map(report.offenses, get_rule)
}

fn get_rule(offense: Offense) -> String {
  offense.rule
}
```

3. Call `get_rule_names_in_file("src/app.gleam")`. For a file with one nested case, it returns `Ok(["Lint.NoNestedCase"])`.
4. Find each rule in the sections below. Change the code as the example that passes shows.
5. Call the function again. When it returns `Ok([])`, the file follows the two rules.

`run_rules_on_file` reads the file, parses it, runs the rules that you give it, and applies the `nolint` comments of the file. The rules are all its settings: it reads no other file. An error is a `dream_errors.Error(QualityError)`, with `FileUnreadable`, `SourceUnparseable` or `PlaceOutsideFile` as its cause.

To check the whole package from the command line, write the standards module of your package. The [configuration guide](configuration.md) shows the module, the command and its output.

## The optional rules

Each optional rule checks one thing that makes code easier to read or safer to change. No rule is on until your team adds it to its [standards](configuration.md). A rule is at error severity when you add it. The standards can make it a warning, turn it off, or change its settings. An optional rule has no link and no why. To add those of your team, use `set_link` and `set_why`, as the [writing rules guide](writing-rules.md) shows.

| Rule | Module | Settings | What it reports |
| --- | --- | --- | --- |
| `Lint.NoNestedCase` | `dream_quality/rules/code` | `max_depth`, at least 1 | A `case` more than `max_depth` levels deep |
| `Lint.NoErrorDiscard` | `dream_quality/rules/code` | | A pattern that drops the reason of an `Error`, in a `case` directly on a call |
| `Functions.FewParameters` | `dream_quality/rules/code` | `max_unlabelled`, at least 0 | A function with more than `max_unlabelled` parameters without a label |
| `Naming.NoModulePrefix` | `dream_quality/rules/names` | | A public function whose name starts with the module name and has no `_to_` |

A rule reports only what it can know for certain. When correct code could get a report, the rule claims less.

The examples below are files that the tests lint. The tests check that each rule reports the first function of its example and nothing else.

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

`no_nested_case(max_depth: 2)` allows one `case` inside another and reports the third level. A `case` in the subject of another `case` counts as one level down, the same as one in a clause. The least value is 1.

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

A module that declares or imports its own `Error` or `Ok` constructor gets no report for that constructor, because the pattern can be something other than a `Result`.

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

The module is the namespace. A caller writes `pool.get_size(pool)`, so `pool_size` says pool twice. The rule checks only public functions in `src`, and only the last part of the module path (`app/pool` is `pool`). It skips external functions and test modules.

A name with `_to_` gets no report, because it can be a conversion from the type of the module, such as `pool_to_string(pool: Pool)`. The rule cannot see whether the first argument has that type, so it claims less.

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

The offense is on the function. Two values of the same type can swap at the call, and the code still compiles. A label says what each value is. The rule counts the parameters without a label of every top-level function, public or private. It reports a function with more than `max_unlabelled` of them. `few_parameters(max_unlabelled: 0)` asks for a label on every parameter. The least value is 0.

Add it to your standards with `add_rule(few_parameters(max_unlabelled: 2))`. Your team picks the number.

## Common pitfalls

- **A dropped reason in a `case` on a name gets no report.** The name can keep the reason, so the rule cannot be sure. Look for these in a review.
- **A name with `_to_` gets no report.** The rule cannot see the type of the first argument. `pool_to_hidden` in module `pool` passes, also when it is not a conversion.
- **A module named after a verb gets many reports.** In a module `format`, the function `format_price` gets a report. Name the module after its subject instead, such as `price`.
- **`run_rules_on_file` does not read your standards.** It runs only the rules that you give it, with their settings. The command line reads your standards module.
- **A file that does not parse gives an error, not an offense.** Fix the syntax first. The error names the line and the column where the parser stopped.
- **An exclude hides the offense from everybody.** For one exception, use a `nolint` comment with a reason, as the [suppressions guide](suppressions.md) shows.

## Where to go next

- [Configuration and the command line](configuration.md): run these rules over the whole package, with your own settings and severities.
- [Writing rules](writing-rules.md): check a standard of your team that these rules do not check.
- [Suppressions](suppressions.md): turn off one rule on one line, with a reason.
