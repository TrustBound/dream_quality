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

Your team agrees on coding standards, and then a review misses one. Each reviewer remembers the standards a little differently, and nobody wants to have the same argument again. Dream Quality checks your Gleam code against your standards on every run. It tells you the file, the line and the rule of each problem, and how to fix it.

Your team decides what the standards are. Dream Quality starts with no rule that checks your code. Only the four rules that check the `nolint` comments are on. Write your own rules, turn on some of the optional rules that come with it, or do both. You write all of it in Gleam, so the compiler checks your settings too.

You can trust what it reports. The optional rules report only what they can know for certain. When correct code could get a report, they claim less. Each rule can carry examples, and each run first checks that the rule reports the bad example and accepts the good one. The tests give each rule the code that it must report, the code that it must accept, and the edges between them. Dream Quality checks its own code with the rules of its own standards, and finds nothing.

## Features

### Your standards in Gleam

[The configuration guide](docs/guides/configuration.md) writes the standards of a package, runs them, and reads the output.

| Feature | What you get |
| --- | --- |
| ✅ **Settings that compile** | A misspelled setting or a value of the wrong type does not compile. |
| 👯 **One rule, more than once** | Run a rule with one setting in `src` and another in `test`. |
| 🛑 **Checked before the run** | Two rules with one name, a name that is not `Department.Name`, a link that is not a URI, a wrong example, or a pattern that matches no file stops the run with exit code 2. |
| 🚦 **No empty run** | A run with no rule that checks the code, no file to check, or a rule that covers no file stops with exit code 2. |
| 📄 **Reporters** | Problems in groups by rule, with the why one time, for people. A short form for a coding agent. A reporter of your team, as one Gleam function. |
| 🤝 **SARIF for other tools** | The machine output is SARIF 2.1.0, the OASIS standard: `--reporter=sarif`. The tests check it against the schema of OASIS. |
| 🙋 **Exceptions that are counted** | A `nolint` comment needs a reason. Each run counts the problems that the comments cover, and `--exceptions` lists them with their reasons. |
| 🔍 **One rule at a time** | `--only=RULE` runs one rule with the rules of the exceptions, and the output names the rules that did not run. `--quiet` and `--times` change what it shows. |
| 💡 **`explain`** | See what a rule checks, its settings in your run, and its why and link when it has them. |
| 🔧 **`fix`, with proof** | Makes the fixes in a copy of the package. Writes them only when the copy compiles with no new warning, has the same compiled code and the same public interface, and passes its tests. |

### Rules of your own

[The writing rules guide](docs/guides/writing-rules.md) writes three rules of a team from start to finish.

| Feature | What you get |
| --- | --- |
| 🧩 **A rule is a Gleam value** | Your rules run with the same engine, output and exit codes as the optional rules. |
| ⚙️ **Settings of its own** | A setting is a labelled argument, and the check reads back the same value. |
| 📦 **Each file, or all files together** | A check gets one file at a time, or every file of the package, for checks such as a module with no test. |
| 🔬 **The types of the public API** | A check can read the types that the compiler gives, also the ones that the code does not write. The compiler runs only when such a rule is on. |
| 🧪 **Examples that are checked** | A rule carries a bad and a good source. Before each run, the rule must report the bad one and accept the good one. |
| 📍 **Places that are checked** | A finding at a place outside its file stops the run for that file, so a broken rule cannot hide. |
| 💬 **A why and a link** | A rule can say why it exists and link to a page of your team. |
| 🔧 **Fixes of your own** | A finding can carry a fix, safe or unsafe. `fix` proves it before it writes it. |
| ✅ **A test kit** | A test runs your rule on sample code in memory, the same way as the command, and states the exact problems. [The testing rules guide](docs/guides/testing-rules.md) shows it from the first test to a test that fails. |

### Optional rules to pick from

Dream Quality comes with some rules that are ready to use. Each one is off until your team adds it, and you can use Dream Quality with none of them. [The list of all rules](docs/rules.md) shows what each one reports, when a team wants it, and when a team does not.

| Feature | What you get |
| --- | --- |
| 🧭 **Nested `case`** | Reports a `case` deeper than the level that you set. |
| 🧯 **Dropped error reasons** | Reports a `case` directly on a call that drops the reason of an `Error`. |
| 🏷️ **Module names in function names** | Reports a name such as `pool.pool_size`, where `pool.get_size` passes. |
| 🔢 **Parameters without labels** | Reports a function with more of them than the number that you set. |
| 🔬 **The public API** | Reports a public function that returns a function, a `String` or `Nil` error, a type that a user cannot import, or an error type that does not reach the shared error of your team. |

These rows are 5 of the 88 optional rules, in 12 groups. [The list of all rules](docs/rules.md) has each one:

| Group | Rules | What they check |
| --- | --- | --- |
| `Git` | 16 | commit messages, branch names, pull requests and the files in Git |
| `Docs` | 15 | doc comments, the README, guides and links |
| `Lint` | 14 | the code of each function |
| `Functions` | 8 | parameters, return types, paths and the size of a function |
| `Naming` | 7 | the words of names |
| `Imports` | 7 | imports and dependencies |
| `Tests` | 6 | the form of tests |
| `Api` | 6 | the public API |
| `Modules` | 4 | the order and the place of modules |
| `Types` | 2 | the fields of types |
| `Files` | 2 | the size and the presence of files |
| `Erlang` | 1 | Erlang code |

### Exceptions with a reason

[The exceptions guide](docs/guides/exceptions.md) turns off one rule on one line, and shows when an exception is a problem.

| Feature | What you get |
| --- | --- |
| 🔕 **One rule on one line** | `// nolint:Rule -- reason` turns off one rule on the next line of code. |
| 🧹 **No unused exceptions** | Four rules, on by default, report an exception that covers nothing, names an unknown rule, has no reason or repeats another. Each one is a rule like all others, so your team can turn it off. |

## A Quick Example

This team tries one optional rule, as a warning. No other rule checks the code.

### Start with one rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/init/one_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/choosing-rules.md#start-with-one-rule-"><img align="right" alt="Guide: Choose the rules of your team" title="Guide: Choose the rules of your team" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_agent_document, set_baseline,
  set_document,
}

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The standards of the package, for `main`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 2) |> set_severity(Warn))
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
}
```

This is the file that `init` writes in `dev/our_standards.gleam` (see [Installation](#installation)), with one `add_rule` line and its imports. Run it with `gleam run -m our_standards`.

Put this file in `src/price.gleam`:

### The code that the rule checks <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/price.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/choosing-rules.md#the-code-that-the-rule-checks-"><img align="right" alt="Guide: Choose the rules of your team" title="Guide: Choose the rules of your team" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```gleam
pub fn get_price(size: Int, color: Int, is_sale: Bool) -> Int {
  case size {
    1 ->
      case color {
        1 ->
          case is_sale {
            True -> 5
            False -> 10
          }
        _ -> 12
      }
    _ -> 20
  }
}
```

`max_depth: 2` allows a `case` inside a `case`. The third `case`, on line 6, is one level too deep.

### What you see when the rule finds something <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/one_rule.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/choosing-rules.md#a-report-of-one-rule-"><img align="right" alt="Guide: Choose the rules of your team" title="Guide: Choose the rules of your team" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```text
Lint.NoNestedCase, 1 warning
src/price.gleam:6:11: [Lint.NoNestedCase] case nested inside case, factor it into a helper

1 problem. STANDARDS.md was updated. AGENTS.md was updated. standards_baseline was not written, because the run found a problem that it does not have. Each of them is a warning, which does not fail the run. To accept them, run baseline record with each rule: Lint.NoNestedCase.
```

The first line names the rule, the count and the severity. Then each problem has one line: the file, the line, the column, the rule and what to do. The last line gives the count. This rule is a warning, so the command exits with code 0 and your CI still passes. The baseline records warnings too, so a warning that it does not have keeps the baseline from being written, and the last line says how to accept it with `baseline record`. See [the baseline guide](docs/guides/baseline.md#start-a-baseline).

### What you see when it finds nothing <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/clean.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/choosing-rules.md#a-report-with-nothing-to-fix-"><img align="right" alt="Guide: Choose the rules of your team" title="Guide: Choose the rules of your team" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```text
No problems. STANDARDS.md was updated. AGENTS.md was updated. standards_baseline was written.
```

### Let fix repair a problem

The Fix column of [the list of all rules](docs/rules.md) names the rules that `fix` repairs by itself: `Safe` or `Unsafe`. `Imports.NoNeedlessQualification` is one. Say that `src/shop.gleam` writes `price.get_price()` on line 4, and no other name of the file is `get_price`. Its fix adds `get_price` to `import shop/price`, and writes `get_price()`.

### Make the fixes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/fix.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/configuration.md#make-the-fixes-"><img align="right" alt="Guide: Configuration and the command line" title="Guide: Configuration and the command line" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```bash
gleam run -m our_standards -- fix
```

`fix` makes the fixes in a copy of the package first, and writes them only when the copy passes each proof:

### What fix says <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/fix.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/guides/configuration.md#what-fix-says-"><img align="right" alt="Guide: Configuration and the command line" title="Guide: Configuration and the command line" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```text
Fixed 1 problem in 1 file:
  src/shop.gleam:4  Imports.NoNeedlessQualification  Import get_price

In a copy, the tool proved: the code compiles with no new warning, the tests pass, the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make.
The compiled code and the public interface are the same.
```

[Fix problems](docs/guides/configuration.md#fix-problems) lists each proof, and the options of `fix`.

## Installation

```sh
gleam add --dev dream_quality
```

### Before the release

Dream Quality 0.1.0 is not on Hex yet, so `gleam add` cannot find it. Until it is, add this line under `[dev_dependencies]` in `gleam.toml` in place of the command above:

```toml illustration
dream_quality = { git = "https://github.com/TrustBound/dream_quality.git", ref = "release/0.1.0" }
```

Each guide that gives `gleam add dream_quality` means this line until the release.

Then let `init` write the standards of your package in `dev/our_standards.gleam`. It starts blank, or with all rules of a rule package of your team (`--package=NAME`). [Start from an empty folder](docs/guides/getting-started.md) shows both starts and their output.

```sh illustration
gleam run -m dream_quality -- init
```

Add the rules that your team picks, and run `gleam run -m our_standards` from the package root. `gleam run -m dream_quality` alone runs no rule: it says how to add one, and stops with exit code 2.

## Guides

- [Start from an empty folder](docs/guides/getting-started.md): write the first standards of a package with `init`, blank or from a rule package.
- [All rules](docs/rules.md): every rule that comes with Dream Quality, on one page.
- [Choose the rules of your team](docs/guides/choosing-rules.md): try one rule on your code as a warning, then decide.
- [Writing rules](docs/guides/writing-rules.md): write a rule with a setting, and a rule that sees all files.
- [Testing rules](docs/guides/testing-rules.md): test a rule on sample code, and read a test that fails.
- [Make a rule package](docs/guides/rule-packages.md): give the same rules to each package of your team, and let each team change them.
- [Configuration and the command line](docs/guides/configuration.md): write the standards of your package, run them in CI, and read the text and SARIF output.
- [Exceptions](docs/guides/exceptions.md): turn off one rule on one line, with a reason, and list the exceptions of a run.
- [The baseline](docs/guides/baseline.md): accept the problems of old code, so that only a new or worse problem fails a run.
- [Git hooks](docs/guides/git-hooks.md): check each commit with the standards before Git makes it.
- [Commit messages](docs/guides/commit-messages.md): give your team its own form of the title, template of the body, and words on how to write each part.
- [Editors](docs/guides/editors.md): put the problems of a run in the quickfix list of Neovim, and check only the files that changed.

## Requirements

- Gleam 1.19.2 or newer.
- Erlang/OTP 28 or newer. Dream Quality runs on Erlang only.

## About Dream

[Dream](https://github.com/TrustBound/dream) is a collection of Gleam packages for building production web applications. Each package implements its standards completely and is fully tested. All of them share one naming style. TrustBound builds Dream for its own production systems and shares it in the hope that it helps yours.

Dream Quality works on its own. You don't need the rest of Dream to use it.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

After each merge into `main`, the workflow `.github/workflows/standards-numbers.yml` saves the numbers of each rule on the branch `standards-reports`. It makes that branch at the first merge into `main`.

## License

[MIT](LICENSE)
