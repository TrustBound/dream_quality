<div align="center">
  <img src="https://raw.githubusercontent.com/TrustBound/dream/main/ricky_and_lucy.png" alt="Ricky Moony and Lucy, a moon shaped mascot for Dream with the star shaped mascot for Gleam, each with cute cartoon eyes and a smile" width="200">

<b>Your team's coding standards, checked by machine.</b>

</div>

<br />

<div align="center">
  <a href="https://hex.pm/packages/dream_standards"><img src="https://img.shields.io/hexpm/v/dream_standards" alt="Hex Package"></a>
  <a href="https://github.com/TrustBound/dream_standards/releases"><img src="https://img.shields.io/github/v/release/TrustBound/dream_standards?label=Release" alt="Latest Release"></a>
  <a href="https://hexdocs.pm/dream_standards"><img src="https://img.shields.io/badge/hex-docs-lightgreen.svg" alt="HexDocs"></a>
  <a href="https://github.com/TrustBound/dream_standards/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://github.com/TrustBound/dream_standards/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/TrustBound/dream_standards/blob/main/LICENSE.md"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
  <a href="https://gleam.run"><img src="https://img.shields.io/badge/gleam-%E2%9C%A8-ffaff3" alt="Gleam"></a>
</div>

<br />

## What is Dream Standards?

Dream Standards is a linter for Gleam that checks any team's coding standards. It parses Gleam source with [glance](https://hexdocs.pm/glance), runs the rules you give it over the source, and reports each offense with its file, line, column, rule and severity. A rule is a Gleam value with a name, a description, a link to the standard it checks, a scope, its settings and a check. All settings are Gleam code, so the compiler checks them. It ships with rules from the [Dream coding standards](https://github.com/TrustBound/dream/tree/main/docs), which the Dream packages use, and a team adds its own rules the same way.

> Dream Standards 0.1.0 is not released on Hex yet. Until it is, add it from GitHub as a path or git dependency.

## Features

| Feature | What you get |
| --- | --- |
| 🧭 **Five rules from the Dream standards** | No nested `case`, no dropped failure, no dropped error reason, no public function that starts with the module name, and labels on functions with many parameters. [Read more](docs/guides/rules.md) |
| 🧩 **Rules of your own** | A rule is a value and a function, with settings of its own, run with the same engine as the built-in rules. [Read more](docs/guides/rules.md#write-a-rule-of-your-own-) |
| 📦 **Each file, or all files together** | A rule's scope says whether its check gets one file at a time or every file of the package, for checks such as a module with no test. The paths of a run choose only where offenses are reported. [Read more](docs/guides/rules.md#write-a-rule-that-sees-all-files-) |
| ⚙️ **Settings in Gleam** | A small module of your own sets the paths, the excludes, and each rule's severity, files and settings, such as `no_nested_case(max_depth: 2)`. A typo does not compile. [Read more](docs/guides/configuration.md) |
| 🔕 **Suppressions with a reason** | `// nolint:Rule -- reason` turns off one rule on one line. A stale or unknown suppression is an offense of its own. [Read more](docs/guides/suppressions.md) |
| 📄 **Text or JSON** | One line per offense for people, or the JSON form for tools, with the link to each rule's standard. [Read more](docs/guides/configuration.md#the-json-form) |
| 💡 **`--explain`** | Shows what a rule checks, how serious it is in your run, the values of its settings, and where its standard is written. [Read more](docs/guides/configuration.md#the-command-line) |

## A Quick Example

### Run the default rules on one file <a href="https://github.com/TrustBound/dream_standards/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_standards/blob/0.1.0/docs/guides/rules.md#run-the-default-rules-on-one-file-"><img align="right" alt="Guide: Rules" title="Guide: Rules" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```gleam
import dream_errors.{type Error}
import dream_standards.{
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
gleam add --dev dream_standards
```

Then run `gleam run -m dream_standards` from the package root. It runs the default rules with their default settings over the whole package. To pick your own rules and settings, write [a module of your own](docs/guides/configuration.md#your-packages-standards).

## Guides

- [Rules](docs/guides/rules.md): what each rule flags and what passes, with examples, and how to write a rule of your own.
- [Configuration and the command line](docs/guides/configuration.md): your package's standards in Gleam, what a run checks first, exit codes, `--explain` and the JSON form.
- [Suppressions](docs/guides/suppressions.md): where a `nolint` comment goes, what it covers, and when it is an offense.

## Requirements

- Gleam 1.19.2 or newer.
- Erlang/OTP 28 or newer. Dream Standards runs on Erlang only.

## About Dream

[Dream](https://github.com/TrustBound/dream) is a collection of Gleam packages for building production web applications. Each package implements its standards completely and is fully tested. All of them share one naming style. TrustBound builds Dream for its own production systems and shares it in the hope that it helps yours.

Dream Standards works on its own. You don't need the rest of Dream to use it.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE.md)
