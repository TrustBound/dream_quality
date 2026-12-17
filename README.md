<div align="center">
  <img src="https://raw.githubusercontent.com/TrustBound/dream/main/ricky_and_lucy.png" alt="Ricky Moony and Lucy, a moon shaped mascot for Dream with the star shaped mascot for Gleam, each with cute cartoon eyes and a smile" width="200">

<b>Your team's coding standards, checked by machine.</b>

</div>

<br />

<div align="center">
  <a href="https://hex.pm/packages/dream_quality"><img src="https://img.shields.io/hexpm/v/dream_quality" alt="Hex Package"></a>
  <a href="https://github.com/TrustBound/dream_quality/releases"><img src="https://img.shields.io/github/v/release/TrustBound/dream_quality?label=Release" alt="Latest Release"></a>
  <a href="https://hexdocs.pm/dream_quality"><img src="https://img.shields.io/badge/hex-docs-lightgreen.svg" alt="HexDocs"></a>
  <a href="https://github.com/TrustBound/dream_quality/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://github.com/TrustBound/dream_quality/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/TrustBound/dream_quality/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
  <a href="https://gleam.run"><img src="https://img.shields.io/badge/gleam-%E2%9C%A8-ffaff3" alt="Gleam"></a>
</div>

<br />

## What is Dream Quality?

Your team agrees on coding standards, and then a review misses one. Each reviewer remembers the standards a little differently, and nobody wants to argue about a nested case again. Dream Quality checks your Gleam code against your standards on every run. It tells you the file, the line and the rule of each problem, and how to fix it.

You write the rules and their settings in Gleam, so the compiler checks them too. Dream Quality comes with general rules, such as no nested case and no dropped error reason. Your team picks the rules that it uses and their settings. A rule that your team writes runs the same way.

You can trust what it reports. A rule reports only what it can know for certain. When correct code could get a report, the rule claims less. The tests give each rule the code that it must report, the code that it must accept, and the edges between them. Dream Quality checks its own code with every rule on, and finds nothing.

## Features

### Built-in rules

[The rules guide](docs/guides/rules.md) finds and fixes the offenses in a file, and shows what each rule reports and what passes.

| Feature | What you get |
| --- | --- |
| 🧭 **No nested `case`** | A `case` inside another `case` gets a report. You set how deep a `case` can go. |
| 🧯 **No dropped error reason** | A `case` directly on a call that drops the reason of an `Error` gets a report. |
| 🏷️ **No module name in a function name** | `pool.pool_size` gets a report, and `pool.get_size` passes. |
| 🔢 **Labels on many parameters** | A function with more parameters without a label than your team allows gets a report. Your team picks the number. |
| 🎯 **Only certain reports** | A rule claims less when correct code could get a report. |

### Rules of your own

[The writing rules guide](docs/guides/writing-rules.md) writes two rules of a team from start to finish.

| Feature | What you get |
| --- | --- |
| 🧩 **A rule is a Gleam value** | Your rules run with the same engine, output and exit codes as the built-in rules. |
| ⚙️ **Settings of its own** | A setting is a labelled argument, and the check reads back the same value. |
| 📦 **Each file, or all files together** | A check gets one file at a time, or every file of the package, for checks such as a module with no test. |

### Your standards in Gleam

[The configuration guide](docs/guides/configuration.md) writes the standards of a package, runs them, and reads the output.

| Feature | What you get |
| --- | --- |
| ✅ **Settings that compile** | A misspelled setting or a value of the wrong type does not compile. |
| 👯 **One rule, more than once** | Run a rule with one setting in `src` and another in `test`. |
| 🛑 **Checked before the run** | Two rules with one name, or a pattern that matches no file, stops the run with exit code 2. |
| 📄 **Text or JSON** | One line for each offense for people, or the JSON form for tools. |
| 💡 **`--explain`** | See what a rule checks, its settings in your run, and where its standard is written. |

### Suppressions with a reason

[The suppressions guide](docs/guides/suppressions.md) turns off one rule on one line, and shows when a suppression is an offense.

| Feature | What you get |
| --- | --- |
| 🔕 **One rule on one line** | `// nolint:Rule -- reason` turns off one rule on the next line of code. |
| 🧹 **No stale suppressions** | A suppression that covers nothing, names an unknown rule or has no reason is an offense. |

## A Quick Example

### Run the default rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/rules.md#run-the-default-rules-on-one-file-"><img align="right" alt="Guide: Rules" title="Guide: Rules" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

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

**Run this:** `get_rule_names_in_file("src/app.gleam")` → `Ok(["Lint.NoNestedCase"])` for a file with one nested case.

## Installation

```sh
gleam add --dev dream_quality
```

Dream Quality 0.1.0 is not on Hex yet. Until it is, add it from GitHub as a path or Git dependency.

Then run `gleam run -m dream_quality` from the package root. It runs the default rules with their default settings over the whole package. To pick your own rules and settings, write [the standards module of your package](docs/guides/configuration.md).

## Guides

- [Rules](docs/guides/rules.md): find and fix the offenses in a file, and see what each rule reports and what passes.
- [Writing rules](docs/guides/writing-rules.md): write a rule with a setting, and a rule that sees all files.
- [Configuration and the command line](docs/guides/configuration.md): write the standards of your package, run them in CI, and read the text and JSON output.
- [Suppressions](docs/guides/suppressions.md): turn off one rule on one line, with a reason.

## Requirements

- Gleam 1.19.2 or newer.
- Erlang/OTP 28 or newer. Dream Quality runs on Erlang only.

## About Dream

[Dream](https://github.com/TrustBound/dream) is a collection of Gleam packages for building production web applications. Each package implements its standards completely and is fully tested. All of them share one naming style. TrustBound builds Dream for its own production systems and shares it in the hope that it helps yours.

Dream Quality works on its own. You don't need the rest of Dream to use it.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
