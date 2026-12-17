# All rules

This page lists every rule that comes with Dream Quality. Four of them check the `nolint` comments, and they are on in each new standards. The others check the code. They are all optional, and they are all off until your team adds them. Use one, some or none of them. Your team can also [write its own rules](guides/writing-rules.md).

A rule on this page is not advice. Teams can disagree about each of them, so each rule says when a team wants it and when a team does not. To try a rule on your code before you decide, read [Choose the rules of your team](guides/choosing-rules.md).

| Rule | What it reports | Settings |
| --- | --- | --- |
| [`Lint.NoNestedCase`](#lintnonestedcase) | A `case` more than `max_depth` levels deep | `max_depth`, 1 or more |
| [`Lint.NoErrorDiscard`](#lintnoerrordiscard) | A `case` directly on a call that drops the reason of an `Error` | None |
| [`Functions.FewParameters`](#functionsfewparameters) | A function with more than `max_unlabelled` parameters without a label | `max_unlabelled`, 0 or more |
| [`Naming.NoModulePrefix`](#namingnomoduleprefix) | A public function whose name starts with the name of its module | None |
| [`Imports.DependencyLevels`](#importsdependencylevels) | A dependency in `gleam.toml` at the same level or higher | `levels`, the packages of each level |
| [`Imports.ForbiddenDevelopmentDependencies`](#importsforbiddendevelopmentdependencies) | A development dependency in `gleam.toml` that a package must not have | `forbidden`, the packages and their lists |

These four rules are on from the start. Each one reports a `nolint` comment that a reviewer cannot trust:

| Rule | What it reports | Settings |
| --- | --- | --- |
| [`Exceptions.NoReason`](#exceptionsnoreason) | An exception with no reason after `--` | None |
| [`Exceptions.UnknownRule`](#exceptionsunknownrule) | An exception for a rule that is not in the run | None |
| [`Exceptions.Repeated`](#exceptionsrepeated) | A second exception for the same rule on the same line | None |
| [`Exceptions.Unused`](#exceptionsunused) | An exception whose rule ran and found nothing on its line | None |

Each rule reports only what it can know for certain. When correct code could get a report, the rule claims less, and its section says what it skips.

To turn on a rule, import its function and give it to `add_rule` in [the standards of your package](guides/configuration.md). It then reports errors. Make it a warning with `set_severity`.

In each example, "Flagged" marks what the rule reports when it is on. The tests check that it reports that function and nothing else.

## Lint.NoNestedCase

- **Turn it on when** your team wants each choice in a function with a name.
- **Leave it off when** your team finds two small choices easier to read in one place. Or allow more levels with a higher `max_depth`.
- **Add it:** `no_nested_case(max_depth: 1)`, from `dream_quality/rules/code`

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

### The report for the nested case <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/nested_case.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoNestedCase, 1 error
src/nested_case.gleam:5:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper

1 problem.
```

The problem is on the inner `case`. A helper with a name says what the inner choice is about, and each function stays one table of clauses.

`no_nested_case(max_depth: 2)` allows one `case` inside another and reports the third level. A `case` in the subject of another `case` counts as one level down, the same as one in a clause. The least value is 1.

## Lint.NoErrorDiscard

- **Turn it on when** a lost reason costs your team time when something fails.
- **Leave it off when** your code often falls back to a default on purpose, and nobody needs the reason.
- **Add it:** `no_error_discard()`, from `dream_quality/rules/code`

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

### The report for the dropped reason <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/error_reason_discard.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoErrorDiscard, 1 error
src/error_reason_discard.gleam:12:5: [Lint.NoErrorDiscard] This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`.

1 problem.
```

The rule looks only at a `case` directly on a function call, also through a pipe. The value of a call has no name, so a pattern that drops its reason loses it for good. Two patterns drop it:

- `Error(_)` or `Error(_reason)`, also inside a tuple, a list, another constructor or one alternative of a clause. A pattern under `as` keeps the whole value, so `Error(_) as failure` passes.
- `_` or `_name` in a `case` on one call, when every other pattern is `Ok(..)`. Then each `Error` comes to the `_`.

A `case` on a name gets no report, because the name can still hold the reason. To handle the reason first, put the `Result` in a name, as `parse_port_after_log` does. When the error type is `Nil`, as with `int.parse`, write `Error(Nil)`.

A module that declares or imports its own `Error` or `Ok` constructor gets no report for that constructor, because the pattern can be something other than a `Result`.

## Functions.FewParameters

- **Turn it on when** your team mixed up two arguments of the same type before.
- **Leave it off when** your functions take their arguments by position on purpose, or a framework fixes their shape.
- **Add it:** `few_parameters(max_unlabelled: 2)`, from `dream_quality/rules/code`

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

### The report for the parameters <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/few_parameters.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.FewParameters, 1 error
src/few_parameters.gleam:3:1: [Functions.FewParameters] run_jobs has 3 parameters without a label, the most is 2: label them, or take a record

1 problem.
```

The problem is on the function. Two values of the same type can swap at the call, and the code still compiles. A label says what each value is. The rule counts the parameters without a label of every top-level function, public or private. It reports a function with more than `max_unlabelled` of them. `few_parameters(max_unlabelled: 0)` asks for a label on every parameter. The least value is 0.

Your team picks the number.

## Naming.NoModulePrefix

- **Turn it on when** your team calls functions with the module name, as in `pool.get_size`.
- **Leave it off when** your team imports functions by name. Then `pool_size` says where the function comes from.
- **Add it:** `no_module_prefix()`, from `dream_quality/rules/names`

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

### The report for the module name <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/pool.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.NoModulePrefix, 1 error
src/pool.gleam:7:1: [Naming.NoModulePrefix] the function name starts with the module name pool: remove it, or name the module after its subject

1 problem.
```

The module is the namespace. When a caller writes `pool.pool_size(pool)`, the call says pool twice. The rule checks only public functions in `src`, and only the last part of the module path (`app/pool` is `pool`). It skips external functions and test modules.

A name with `_to_` gets no report, because it can be a conversion from the type of the module, such as `pool_to_string(pool: Pool)`. The rule cannot see whether the first argument has that type, so it claims less.

A module named after a verb gets many reports. In a module `format`, the function `format_price` gets a report. Name the module after its subject instead, such as `price`, and the function `format`.

## Imports.DependencyLevels

- **Turn it on when** your team ships packages that use each other, and wants to release each one alone.
- **Leave it off when** your team ships one package, or its packages have no order.
- **Add it:** `dependency_levels(from_lowest: levels)`, from `dream_quality/rules/imports`

### The levels of a shop <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/levels.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command}
import dream_quality/rules/imports.{
  dependency_levels, forbidden_development_dependencies,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

pub fn main() -> Nil {
  run_command(get_shop_standards())
}

/// The packages of a shop, from the lowest level. A package ships only
/// with packages at a lower level. The money package must not use the
/// checks of the shop for its own tests.
pub fn get_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    dependency_levels(from_lowest: [
      ["shop_money"],
      ["shop_cart", "shop_tax"],
      ["shop_web"],
    ]),
  )
  |> add_rule(
    forbidden_development_dependencies(for_packages: [
      #("shop_money", ["shop_checks"]),
    ]),
  )
}
```

### A package that ships with a package at its own level <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_cart.toml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
name = "shop_cart"
version = "1.0.0"

[dependencies]
shop_money = ">= 1.0.0 and < 2.0.0"
shop_tax = ">= 1.0.0 and < 2.0.0"
```

### The report for the level <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/levels.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.DependencyLevels, 1 error
gleam.toml:6:1: [Imports.DependencyLevels] shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level

1 problem.
```

The levels come from your team. The rule has no level of its own. Give the lowest level first. A package ships only with packages at a lower level, so two packages at the same level cannot use each other. When two packages need each other, nobody can release one of them alone.

The rule reads the `gleam.toml` at the root of the package, and only its `[dependencies]` table. A development dependency does not ship, so it has no level. A package on no level gets no report, and neither does a dependency on no level, such as `gleam_stdlib`. When a name is on two levels, the lower one counts.

When the rule cannot read `gleam.toml`, it reports that on line 1, with the reason. Then it checks nothing in the file.

## Imports.ForbiddenDevelopmentDependencies

- **Turn it on when** some of your packages must not use some others for their tests, such as a package that a tool of your team itself uses.
- **Leave it off when** each package can use any package for its tests.
- **Add it:** `forbidden_development_dependencies(for_packages: lists)`, from `dream_quality/rules/imports`

### A package with a development dependency that it must not have <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_money.toml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
name = "shop_money"
version = "1.0.0"

[dependencies]
gleam_stdlib = ">= 0.44.0 and < 2.0.0"

[dev_dependencies]
shop_checks = ">= 1.0.0 and < 2.0.0"
```

### The report for the development dependency <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/forbidden.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.ForbiddenDevelopmentDependencies, 1 error
gleam.toml:8:1: [Imports.ForbiddenDevelopmentDependencies] shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own

1 problem.
```

The lists come from your team, as the levels example above shows. Each entry names a package and the development dependencies that it must not have. Two entries for the same package count as one.

The rule reads the `[dev_dependencies]` and `[dev-dependencies]` tables of `gleam.toml`, because Gleam accepts both. It does not read `[dependencies]`: `Imports.DependencyLevels` checks those. A package that is on no list gets no report.

To check a package with a tool that the package itself must not depend on, run the tool from a project of its own. [The start guide](guides/getting-started.md#standards-in-a-project-of-their-own) shows how.

## The rules of the exceptions

These four rules check the `nolint` comments, and each new standards has them. An exception hides a problem, so each one must name a real rule, give its reason, and still cover a problem. Each rule is a rule like all others: change one with `set_rule`, such as `set_rule(unused() |> set_severity(Warn))`, or turn it off with `set_severity(Off)`, as [the configuration guide](guides/configuration.md#the-rules-of-the-exceptions) shows. [The exceptions guide](guides/exceptions.md#when-an-exception-is-a-problem) shows the message of each rule.

## Exceptions.NoReason

- **Keep it on when** a reviewer must be able to check each exception. The reason says why the rule does not hold here.
- **Turn it off when** your team writes the reason in another place, such as the pull request.
- **Where:** `no_reason()`, from `dream_quality/rules/exceptions`

It reports `// nolint:Lint.NoNestedCase` with no `--` and reason after it.

## Exceptions.UnknownRule

- **Keep it on when** your team wants to know about a misspelled rule name. Such a comment covers nothing, and the problem that it was for stays.
- **Turn it off when** your team keeps comments for rules that other standards run.
- **Where:** `unknown_rule()`, from `dream_quality/rules/exceptions`

A known name is the name of a rule of the standards, also a rule that is off.

## Exceptions.Repeated

- **Keep it on when** a reviewer must see one reason for each exception.
- **Turn it off when** two reasons for one line are fine for your team.
- **Where:** `repeated()`, from `dream_quality/rules/exceptions`

It reports a second comment for the same rule on the same covered line.

## Exceptions.Unused

- **Keep it on when** your code changes often. When the problem goes away, a comment that stays would hide the next problem on that line.
- **Turn it off when** your team removes old comments in another way.
- **Where:** `unused()`, from `dream_quality/rules/exceptions`

It reports an exception only when the rule of the comment ran on the file and found nothing on the covered line. So `--only=Exceptions.Unused` cannot run it alone, and the run says so.
