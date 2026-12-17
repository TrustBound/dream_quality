# Suppressions

A `nolint` comment turns off one rule on one line of code. Each one needs a reason after `--`:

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

The tests lint this file and find no offense.

## What a comment covers

- A comment on its own line covers the next line of code. Blank lines, other comments and doc comments in between are skipped.
- A comment after code on the same line covers that line. `gleam format` moves such a comment onto its own line above the code, where it still covers the code.
- An offense is covered when it starts on the covered line. A nested case starts at its inner `case`, so the comment goes directly above that `case`, after the `->`.
- `Naming.NoModulePrefix` starts at the function. Put the comment above the doc comment of the function, or between the doc comment and `pub fn`.
- A doc comment (`///`) or a module comment (`////`) is never a suppression.

One comment can hold several: `// nolint:Lint.NoErrorDiscard -- first reason nolint:Lint.NoNestedCase -- second reason`.

## When a suppression is an offense

These are offenses under the rule name `nolint`:

- A stale suppression: its rule ran on the file and found nothing on the covered line.
- An unknown rule name.
- A missing reason after `--`.
- A second suppression for the same rule on the same covered line.

A suppression for a rule that did not run on the file, because the rule is off, is not in the run, or skips the file, is left alone.
