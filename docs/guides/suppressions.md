# Suppressions

Your team turned on a rule. One function breaks it for a good reason, and the rest of the file must still follow it. This guide turns off one rule on one line, writes down the reason, and shows how the tool keeps each suppression honest.

## Contents

- [Turn off one rule on one line](#turn-off-one-rule-on-one-line)
- [What a comment covers](#what-a-comment-covers)
- [When a suppression is an offense](#when-a-suppression-is-an-offense)
- [Each run counts its exceptions](#each-run-counts-its-exceptions)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Turn off one rule on one line

Your team uses the optional rule `Lint.NoNestedCase`. It reports a `case` inside another `case` that reads best as one table.

1. Find the line where the offense starts. The report gives it as `path:line:column`. For a nested case, it is the line of the inner `case`.
2. Put `// nolint:Lint.NoNestedCase -- reason` on its own line directly above that line. Write a reason that a reviewer can check.
3. Run the rules again. The offense is gone, and the other rules still check the line.
4. When the code changes and the rule finds nothing on the line, the run reports the suppression as stale. Remove it.

This file shows two suppressions. The tests lint it and find no offense.

### Two suppressions <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/suppressed.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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
- An offense is covered when it starts on the covered line. A nested case starts at its inner `case`, so the comment goes directly above that `case`, after the `->`.
- `Naming.NoModulePrefix` starts at the function. Put the comment above the doc comment of the function, or between the doc comment and `pub fn`.
- A doc comment (`///`) or a module comment (`////`) is never a suppression.

One comment can hold several: `// nolint:Lint.NoErrorDiscard -- first reason nolint:Lint.NoNestedCase -- second reason`.

## When a suppression is an offense

Four rules check the suppressions in each run. Each problem has the name of its rule:

| Rule | It reports |
| --- | --- |
| `Exceptions.Unused` | A stale suppression: its rule ran on the file and found nothing on the covered line |
| `Exceptions.UnknownRule` | An unknown rule name |
| `Exceptions.NoReason` | A missing reason after `--` |
| `Exceptions.Repeated` | A second suppression for the same rule on the same covered line |

These names belong to the tool, so a rule of your own cannot have one of them.

A known rule name is the name of a rule of the run. A suppression for a rule of the run that did not run on the file is left alone: a rule that is off, or that skips the file. A rule that is not in the run is unknown, because the tool has no list of rules beside the run. A run with `--only` runs one rule, but the other rules of the standards are still known: a suppression for one of them is neither unknown nor stale.

## Each run counts its exceptions

An offense that a suppression covers is an exception. It does not fail the run, but the run counts it, so a reviewer sees each one. The terminal reporter puts the count, such as `Exceptions: 2 in 1 file`, above the summary.

`--exceptions` lists each exception under the count, with its reason. Here, one team picked `Lint.NoNestedCase` and `Lint.NoErrorDiscard`. It runs them on the file above with `gleam run -m our_standards -- --exceptions`:

### The exceptions of the file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/exceptions.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Exceptions: 2 in 1 file
  src/suppressed.gleam:8:7: [Lint.NoNestedCase] case nested inside case, factor it into a helper -- the two cases read as one table here
  src/suppressed.gleam:22:5: [Lint.NoErrorDiscard] This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`. -- an example of a recovered default
No problems.
```

A reporter of your team gets the exceptions from `result.get_exceptions`, each with its problem and its reason.

## Common pitfalls

- **The comment is on the wrong line.** For a nested case, the comment goes above the inner `case`, not above the outer one.
- **The reason is missing.** `// nolint:Lint.NoNestedCase` with no `--` and reason is an offense of its own.
- **The colon is missing.** `// nolint Lint.NoNestedCase` is not a suppression, so the offense stays.
- **The comment is a doc comment.** A `///` comment never suppresses anything. Use `//`.
- **The rule name has a typo.** An unknown rule name is an offense. Copy the name from the report.
- **A rule that left the run.** Its suppressions now name an unknown rule. To keep them for later, turn the rule off with `set_severity(rule, Off)` instead.
- **The suppression is for a second copy of a rule.** It names one copy, and the other copy still reports.

## Where to go next

- [All optional rules](../rules.md): what each rule reports, so that you can fix the code instead.
- [Configuration and the command line](configuration.md): turn a rule off for a whole folder, or make it a warning.
- [Writing rules](writing-rules.md): your own rules get the same suppressions.
