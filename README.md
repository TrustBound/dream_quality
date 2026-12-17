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

You write the rules and their settings in Gleam, so the compiler checks them too. Dream Quality holds no rule set of its own. It comes with general rules, such as no nested case and no dropped error reason, and your team picks the rules that it uses and their settings. A rule that your team writes runs the same way. A run with no rule stops with exit code 2, so an empty run never looks clean.

You can trust what it reports. A rule reports only what it can know for certain. When correct code could get a report, the rule claims less. A rule can carry examples, and each run first checks that the rule reports the bad example and accepts the good one. The tests give each rule the code that it must report, the code that it must accept, and the edges between them. Dream Quality checks its own code with every rule on, and finds nothing.

## Features

### General rules

[The rules guide](docs/guides/rules.md) finds and fixes the offenses in a file, and shows what each rule reports and what passes. No rule is on until your team adds it.

| Feature | What you get |
| --- | --- |
| 🧭 **No nested `case`** | A `case` inside another `case` gets a report. You set how deep a `case` can go. |
| 🧯 **No dropped error reason** | A `case` directly on a call that drops the reason of an `Error` gets a report. |
| 🏷️ **No module name in a function name** | `pool.pool_size` gets a report, and `pool.get_size` passes. |
| 🔢 **Labels on many parameters** | A function with more parameters without a label than your team allows gets a report. Your team picks the number. |
| 🎯 **Only certain reports** | A rule claims less when correct code could get a report. |

### Rules of your own

[The writing rules guide](docs/guides/writing-rules.md) writes three rules of a team from start to finish.

| Feature | What you get |
| --- | --- |
| 🧩 **A rule is a Gleam value** | Your rules run with the same engine, output and exit codes as the general rules. |
| ⚙️ **Settings of its own** | A setting is a labelled argument, and the check reads back the same value. |
| 📦 **Each file, or all files together** | A check gets one file at a time, or every file of the package, for checks such as a module with no test. |
| 🧪 **Examples that are checked** | A rule carries a bad and a good source. Before each run, the rule must report the bad one and accept the good one. |
| 📍 **Places that are checked** | A finding at a place outside its file stops the run for that file, so a broken rule cannot hide. |
| 💬 **A why and a link** | A rule can say why it exists and link to a page of your team. |

### Your standards in Gleam

[The configuration guide](docs/guides/configuration.md) writes the standards of a package, runs them, and reads the output.

| Feature | What you get |
| --- | --- |
| ✅ **Settings that compile** | A misspelled setting or a value of the wrong type does not compile. |
| 👯 **One rule, more than once** | Run a rule with one setting in `src` and another in `test`. |
| 🛑 **Checked before the run** | Two rules with one name, a name that is not `Department.Name`, a wrong example, or a pattern that matches no file stops the run with exit code 2. |
| 🚦 **No empty run** | A run with no rule that is on, no file to check, or a rule that covers no file stops with exit code 2. |
| 📄 **Reporters** | Problems in groups by rule, with the why one time, for people. A short form for a coding agent. The JSON form for tools. A reporter of your team, as one Gleam function. |
| 🔍 **One rule at a time** | `--only=RULE` runs one rule, and the output names the rules that did not run. `--quiet` and `--times` change what it shows. |
| 💡 **`explain`** | See what a rule checks, its settings in your run, and its why and link when it has them. |

### Suppressions with a reason

[The suppressions guide](docs/guides/suppressions.md) turns off one rule on one line, and shows when a suppression is an offense.

| Feature | What you get |
| --- | --- |
| 🔕 **One rule on one line** | `// nolint:Rule -- reason` turns off one rule on the next line of code. |
| 🧹 **No stale suppressions** | A suppression that covers nothing, names an unknown rule or has no reason is an offense. |

## A Quick Example

### Run two rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/rules.md#run-two-rules-on-one-file-"><img align="right" alt="Guide: Rules" title="Guide: Rules" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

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

**Run this:** `get_rule_names_in_file("src/app.gleam")` → `Ok(["Lint.NoNestedCase"])` for a file with one nested case.

## Installation

```sh
gleam add --dev dream_quality
```

Dream Quality 0.1.0 is not on Hex yet. Until it is, add it from GitHub as a path or Git dependency.

Then write [the standards module of your package](docs/guides/configuration.md) in `dev/our_standards.gleam`, add the rules that your team picks, and run `gleam run -m our_standards` from the package root. `gleam run -m dream_quality` alone runs no rule: it says how to add one, and stops with exit code 2.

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
