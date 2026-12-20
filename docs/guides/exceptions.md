# Exceptions

Your team turned on a rule. One function breaks it for a good reason, and the rest of the file must still follow it. This guide turns off one rule on one line, in one function, type or constant, or in one file. It writes down the reason, and shows how the tool keeps each exception honest.

| Level | The comment | What it covers |
| --- | --- | --- |
| One line | `// nolint:Rule -- reason` | The next line of code, or the line of the comment |
| One definition | `// nolint-definition:Rule -- reason` | The function, type or constant after the comment |
| One file | `// nolint-file:Rule -- reason` | Every line of the file |

Use the smallest level that holds the problem. An exception never covers a problem outside its lines.

## Contents

- [Turn off one rule on one line](#turn-off-one-rule-on-one-line)
- [What a comment covers](#what-a-comment-covers)
- [Turn off one rule in one function, type or constant](#turn-off-one-rule-in-one-function-type-or-constant)
- [Turn off one rule in one file](#turn-off-one-rule-in-one-file)
- [Exceptions in Markdown and other text files](#exceptions-in-markdown-and-other-text-files)
- [A file that cannot hold a comment](#a-file-that-cannot-hold-a-comment)
- [A rule that allows no exception](#a-rule-that-allows-no-exception)
- [When an exception is a problem](#when-an-exception-is-a-problem)
- [Each run counts its exceptions](#each-run-counts-its-exceptions)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Turn off one rule on one line

Your team uses the optional rule `Lint.NoNestedCase`. It reports a `case` inside another `case` that reads best as one table.

1. Find the line where the problem starts. The report gives it as `path:line:column`. For a nested case, it is the line of the inner `case`.
2. Put `// nolint:Lint.NoNestedCase -- reason` on its own line directly above that line. Write a reason that a reviewer can check.
3. Run the rules again. The problem is gone, and the other rules still check the line.
4. When the code changes and the rule finds nothing on the line, the run reports that the exception covers no problem. Remove it.

This file shows two exceptions. The tests lint it and find no problem.

### Two exceptions <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/exceptions.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int

/// A nolint comment on its own line covers the next line of code.
pub fn format_reply(status: Int, body: String) -> String {
  case status {
    200 ->
      // nolint:Lint.NoNestedCase -- the two cases read as one table here
      case body {
        "" -> "empty"
        _ -> body
      }
    _ -> "failed"
  }
}

/// gleam format moves a comment that follows code onto its own line above
/// that code, where it still covers the code.
pub fn get_count(text: String) -> Int {
  case int.parse(text) {
    Ok(value) -> value
    // nolint:Lint.NoErrorDiscard -- an example of a recovered default
    Error(_) -> 0
  }
}
```

## What a comment covers

- A comment on its own line covers the next line of code. Blank lines, other comments and doc comments in between are skipped.
- A comment after code on the same line covers that line. `gleam format` moves such a comment onto its own line above the code, where it still covers the code.
- A problem is covered when it starts on the covered line. A nested case starts at its inner `case`, so the comment goes directly above that `case`, after the `->`.
- `Naming.NoModulePrefix` starts at the function. Put the comment above the doc comment of the function, or between the doc comment and `pub fn`.
- A doc comment (`///`) or a module comment (`////`) is never an exception.

One comment can hold several: `// nolint:Lint.NoErrorDiscard -- first reason nolint:Lint.NoNestedCase -- second reason`.

## Turn off one rule in one function, type or constant

Put `// nolint-definition:Rule -- reason` on its own line above the definition. Doc comments and attributes, such as `@deprecated`, can be between the comment and `pub fn`. The comment can also follow the first line of the definition: `pub fn parse(text: String) -> Int { // nolint-definition:Lint.NoNestedCase -- the old parser`.

- It covers each problem of the rule that starts on a line of that definition, from its first line to its last line. The function after it, and the function before it, still follow the rule.
- A function, a custom type, a type alias and a constant can have one. An import cannot.
- A comment inside a function, on the last line of a function, before an import, or at the end of the file covers nothing. `Exceptions.Unused` reports it: `this exception for Lint.NoNestedCase is not before a function, type or constant, so it covers nothing: put it on the line before the definition, or use nolint: for one line`.

## Turn off one rule in one file

Put `// nolint-file:Rule -- reason` anywhere in the file. The top of the file is the place where a reader looks for it. It covers each problem of the rule in the file, and the other rules still check every line.

Use it for a file that a tool writes, or for a file that is a list of test cases. For one function, use `nolint-definition:`, so that a new function in the file still follows the rule.

## Exceptions in Markdown and other text files

A rule that reads texts can have exceptions in the text too, with the comment form of the file:

| File | One line | One part | The whole file |
| --- | --- | --- | --- |
| Markdown (`.md`) | `<!-- nolint:Rule -- reason -->` | `<!-- nolint-section:Rule -- reason -->` | `<!-- nolint-file:Rule -- reason -->` |
| TOML, YAML, shell (`.sh`), `Makefile`, `Dockerfile` | `# nolint:Rule -- reason` | None | `# nolint-file:Rule -- reason` |

- A line exception covers the next line that is not blank and not a comment.
- A section exception covers the section of the heading above it, down to the next heading of the same level or a higher one. With no heading above it, `Exceptions.Unused` reports it.
- In Markdown, a comment counts only when it starts a line and is not inside a code fence. So an example of an exception in a fence is not an exception.
- A `#` comment counts only when `#` is the first character of the line. A `#` later in the line can be in a string. In TOML, a line inside a multi-line string, with `"""` or `'''`, is text of the string, so a `#` at its start is not a comment. In a shell here-document, a line that starts with `#` still counts as a comment, so do not start such a line with `# nolint`.
- A problem about a whole file, such as a missing section, has no line. Only a file exception covers it.
- Other files, such as JSON and `LICENSE`, have no exception in the file. Give it in the standards, as the next part shows.

## A file that cannot hold a comment

Some files cannot hold a `nolint` comment: a file in a format with no comments, or a file that a tool writes again, so a comment in it does not stay. Give the exception in the standards with `add_exception(rule, file:, reason:)` from `dream_quality/standards`, where `rule` is the rule value. The path is relative to the root of the package.

### An exception for a file that a tool writes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/file_exception.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type FileException, type Standards, add_exception, add_rule, create_standards,
  get_file_exceptions,
}

/// Standards with an exception for a file that a tool writes again from a
/// grammar, so a comment in it does not stay. The rule is made one time,
/// and the same value is added and excepted.
pub fn get_generated_standards() -> Standards {
  let nested_case = no_nested_case(max_depth: 1)
  create_standards()
  |> add_rule(nested_case)
  |> add_exception(
    nested_case,
    file: "src/shop/generated/parser.gleam",
    reason: "a tool writes this file from the grammar",
  )
}

/// The exceptions of the standards, for a report of the team.
pub fn get_generated_exceptions() -> List(FileException) {
  get_file_exceptions(get_generated_standards())
}
```

`add_exception` takes the rule value, the same value that `add_rule` takes. Make the rule one time, and give that value to both, so a rule that is misspelt does not compile. A rule set that gives its rules as functions works the same way: call the function again.

### An exception in a ready rule set <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/file_exception_rule_set.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{type Rule}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type Standards, add_exception, add_rule, create_standards,
}

/// The rule of the rule set of the shop for nested cases. A rule set gives
/// each of its rules as a function, so a team can name the rule again.
pub fn nested_case() -> Rule {
  no_nested_case(max_depth: 1)
}

/// The ready rule set of the shop.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(nested_case())
}

/// The rule set of the shop, with an exception for a file that a tool
/// writes.
pub fn get_parser_standards() -> Standards {
  create_shop_standards()
  |> add_exception(
    nested_case(),
    file: "src/shop/generated/parser.gleam",
    reason: "a tool writes this file from the grammar",
  )
}
```

The value tells the run which rule to except: the run matches it by the name of the rule. `validate_standards` refuses an exception for a rule that the standards do not have, with exit code 2, because the compiler cannot see that the rule was added.

The exception covers each problem of the rule in the file, as `nolint-file:` does. `--exceptions` lists each covered problem with the reason of the standards, and `fix` makes no fix for it.

- When the rule runs on the file and finds nothing, `Exceptions.Unused` reports it on line 1 of the file: `the exception of the standards for Lint.NoNestedCase covers no problem in this file: remove its add_exception`.
- When the package has no file at the path, `Exceptions.Unused` reports it for the whole file, with no line: `the exception of the standards for Lint.NoNestedCase names a file that the package does not have: correct the path, or remove its add_exception`. A file that was moved, removed or named with a wrong letter gets this report. It needs a run that covers the path, with the rule of the exception and `Exceptions.Unused` both on. A run with other paths, or with `--only` for another rule, gives no report. A file that exists, but that the rule skips, gets no report.
- A file that the run does not check, or that the rule skips, gives no such problem.
- The run stops with exit code 2 before it reads a file when an exception names a rule that the standards do not have, has an empty reason, has a path that is not relative to the root, or repeats an exception for the same rule and file. `validate_standards` gives the same problems.

## A rule that allows no exception

A team can decide that nobody hides a problem of a rule. `set_exceptions_allowed(rule, False)` from `dream_quality` does this.

### Forbid the exceptions of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{type Rule, is_exceptions_allowed, set_exceptions_allowed}
import dream_quality/rules/code.{no_error_discard}

/// The rule for dropped reasons, with no exception: a `nolint` comment for
/// it is a problem of the rule, and it hides nothing.
pub fn get_strict_discard_rule() -> Rule {
  no_error_discard()
  |> set_exceptions_allowed(False)
}

/// Checks whether a team can write an exception for the rule.
pub fn can_have_exceptions(rule: Rule) -> Bool {
  is_exceptions_allowed(rule)
}
```

- A `nolint` comment of any level for the rule hides nothing. The problem stays, and the comment is a problem of the rule itself, at its severity: `Lint.NoErrorDiscard allows no exception in these standards, so this comment hides nothing: remove it, and change the code`.
- The rule reports each comment, also a line comment inside a file comment. Such a comment covers nothing, so it repeats nothing, and `Exceptions.Repeated` does not report it.
- The rule itself reports the comment, so a team that turns off the rules of the exceptions still sees it.
- `add_exception` for the rule stops the run with exit code 2.

## When an exception is a problem

Four rules check the exceptions. They are on in each new standards, because an exception hides a problem, and a reviewer must be able to trust it. Each message says what to do:

| Rule | It reports | Its message |
| --- | --- | --- |
| `Exceptions.Unused` | An exception whose rule ran on the file and found nothing on the covered lines, and a definition exception with no definition | `this exception covers no problem of Lint.NoNestedCase on line 19: remove it`. For a definition or a file, the message names the first and the last line: `on lines 4 to 11` |
| `Exceptions.UnknownRule` | A rule name that is not a rule of the run | `this exception names Lint.Nope, which is not a rule of the run: correct the name, or remove the exception` |
| `Exceptions.NoReason` | No reason after `--` | `this exception for Lint.NoNestedCase has no reason: write why after --, such as // nolint:Lint.NoNestedCase -- the reason` |
| `Exceptions.Repeated` | A second exception for the same rule that covers a line of the first one, such as a line exception inside a file exception | `this exception repeats one for Lint.NoNestedCase on line 19: remove one of them`. The line is the first line of the first exception |

They are rules like all others, in `dream_quality/rules/exceptions`. To make one a warning or to turn it off, see [the rules of the exceptions](configuration.md#the-rules-of-the-exceptions). A rule of the exceptions that is off reports nothing.

A known rule name is the name of a rule of the run. An exception for a rule of the run that did not run on the file is left alone: a rule that is off, or that skips the file. A rule that is not in the run is unknown, because the tool has no list of rules beside the run. A run with `--only` runs one rule and the rules of the exceptions, but the other rules of the standards are still known: an exception for one of them is neither unknown nor reported by `Exceptions.Unused`.

## Each run counts its exceptions

A problem that an exception covers is an exception. It does not fail the run, but the run counts it, so a reviewer sees each one. The terminal reporter puts the count, such as `Exceptions: 2 in 1 file`, above the summary.

`--exceptions` lists each exception under the count, with its reason. Here, one team picked `Lint.NoNestedCase` and `Lint.NoErrorDiscard`. It runs them on the file above with `gleam run -m our_standards -- --exceptions`:

### The exceptions of the file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/output/exceptions.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Exceptions: 2 in 1 file
  src/reply.gleam:8:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper -- the two cases read as one table here
  src/reply.gleam:22:5: [Lint.NoErrorDiscard] This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`. -- an example of a recovered default
No problems.
```

A reporter of your team gets the exceptions from `result.get_exceptions`, each with its problem and its reason.

## Common pitfalls

- **The comment is on the wrong line.** For a nested case, the comment goes above the inner `case`, not above the outer one.
- **The reason is missing.** `// nolint:Lint.NoNestedCase` with no `--` and reason is a problem of its own.
- **The colon is missing.** `// nolint Lint.NoNestedCase` is not an exception, so the problem stays.
- **The word of the level is wrong.** `// nolint-files:` or `// nolint-function:` is not an exception. The words are `nolint:`, `nolint-definition:` and `nolint-file:`.
- **The level is too big.** A file exception for one function hides the problems of each new function in the file. Use the smallest level.
- **The comment is a doc comment.** A `///` comment never covers anything. Use `//`.
- **The rule name has a typo.** An unknown rule name is a problem. Copy the name from the report.
- **A rule that left the run.** Its exceptions now name an unknown rule. To keep them for later, turn the rule off with `set_severity(rule, Off)` instead.
- **The exception is for a second copy of a rule.** It names one copy, and the other copy still reports.

## Where to go next

- [All rules](../rules.md): what each rule reports, so that you can fix the code instead.
- [Configuration and the command line](configuration.md): turn a rule off for a whole folder, or make it a warning.
- [Writing rules](writing-rules.md): your own rules get the same exceptions.
