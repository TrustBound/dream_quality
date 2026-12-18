# Start from an empty folder

This guide starts the standards of a new package in two ways. A blank start gives a file with no rule, and you add the rules that your team picks. A start from a rule package gives a file with all rules of the package that your team uses. In both, `init` writes `dev/our_standards.gleam`, a `STANDARDS.md` and an `AGENTS.md`, and the file runs at once. Each full run writes the rules into `STANDARDS.md`, as [the configuration guide](configuration.md#the-files-of-the-standards) shows.

## Contents

- [Make a package](#make-a-package)
- [A blank start](#a-blank-start)
- [A start from a rule package](#a-start-from-a-rule-package)
- [Change a rule of the package](#change-a-rule-of-the-package)
- [Standards in a project of their own](#standards-in-a-project-of-their-own)
- [What init does not do](#what-init-does-not-do)

## Make a package

Make a package:

```sh illustration
gleam new shop
cd shop
```

Add Dream Quality as a development dependency:

```sh
gleam add --dev dream_quality
```

Until Dream Quality 0.1.0 is on Hex, `gleam add` cannot find it: add it from GitHub, as [Before the release](../../README.md#before-the-release) shows.

The first build prints `Deprecated value used` warnings from glexer and glance, the two packages that Dream Quality uses to read Gleam code. They come from calls of `string.byte_size`, a function that gleam_stdlib deprecates. They are not from your code or from Dream Quality, and the build goes on.

## A blank start

### Type this in the folder of the package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/init_blank.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m dream_quality -- init
```

### What init says <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/init_blank.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Wrote dev/our_standards.gleam, STANDARDS.md and AGENTS.md.
Each full run writes the rules into STANDARDS.md, between its two markers. Your own text around them stays.
Each full run writes the rules for agents into AGENTS.md, between its two markers. Your own text around them stays.
A full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.
To accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE
For no baseline, remove the line set_baseline.

No rule is on yet. Next:
1. Pick rules from the list of all rules: https://hexdocs.pm/dream_quality/rules.html
2. Add each one to the file with add_rule. The guide shows how: https://hexdocs.pm/dream_quality/choosing-rules.html
3. Run the checks: gleam run -m our_standards
Until you add a rule, the run says that no rule is on, and stops with exit code 2.
```

### A full run

A **full run** is `gleam run -m our_standards` with no word such as `check`, `changed` or `fix`, no path and no `--only`. It checks the whole package, and it is the only run that writes the files of the standards: `STANDARDS.md`, `AGENTS.md` and the baseline. The other runs check, and write nothing.

### The file that init writes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/init/blank.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command_line}
import dream_quality/standards.{
  type Standards, create_standards, set_agent_document, set_baseline,
  set_document,
}

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The standards of the package, for `main`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
}
```

`init` names the function after the package in `gleam.toml`, as `create_shop_standards` for the package `shop`: that is the convention, and a team can give it any name. When a rule package gives a function of the same name, the file calls that one through its module.

`set_baseline` turns the baseline on. Each problem fails the run until you repair it or accept the problems of its rule with `baseline record`, and the first full run with no new problem writes the folder `standards_baseline`. To start, read [Baseline](baseline.md#start-a-baseline).

### Run it <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/run.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards
```

### The run with no rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/no_rule.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
No rule that checks the code is on, so nothing was checked: the four rules of the exceptions only check the nolint comments for other rules. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.
```

The run stops with exit code 2 until you add a rule, so CI cannot pass with no check. To pick the rules, read [Choose the rules of your team](choosing-rules.md).

## A start from a rule package

A rule package is a Gleam package that gives a list of rules. A team writes one to use the same rules in each of its packages. To write one, read [Make a rule package](rule-packages.md). Here, the team uses the package `shop_standards`.

### Add the rule package, then start from it <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/init_package.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam add --dev dream_quality shop_standards
gleam run -m dream_quality -- init --package=shop_standards
```

Until Dream Quality 0.1.0 is on Hex, `gleam add` cannot find it: add it from GitHub, as [Before the release](../../README.md#before-the-release) shows.

`init` reads the source of the package to find its function that gives the rule package. It finds the source through `manifest.toml`, so add the package first.

### What init says for a rule package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/init_package.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Wrote dev/our_standards.gleam, STANDARDS.md and AGENTS.md.
Each full run writes the rules into STANDARDS.md, between its two markers. Your own text around them stays.
Each full run writes the rules for agents into AGENTS.md, between its two markers. Your own text around them stays.
A full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.
To accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE
For no baseline, remove the line set_baseline.

All rules of shop_standards are on. Next:
1. Run the checks: gleam run -m our_standards
2. Change a rule with set_rule, and give it your form of the rule. Import set_rule from dream_quality/standards, set_severity from dream_quality, and Warn from dream_quality/severity:
   |> set_rule(shop_standards.no_nested_case() |> set_severity(Warn))
3. Turn a rule off in the same way, with Off in place of Warn.
Each run shows what you changed.
```

### The file that init writes for a rule package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/init/package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command_line}
import dream_quality/standards.{
  type Standards, add_package, create_standards, set_agent_document,
  set_baseline, set_document,
}
import shop_standards

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The standards of the package, for `main`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_package(shop_standards.create_shop_standards())
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
}
```

### Run the rules of the package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/run.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards
```

### The run of a new package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/package_run.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
No problems. STANDARDS.md was updated. AGENTS.md was updated. standards_baseline was written.
```

## Change a rule of the package

Nothing in a rule package is locked. Your team can change each rule, or turn it off. Give `set_rule` your form of the rule: it takes the place of the rule with the same name.

### The file with two changes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/init/package_changed.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/command.{run_command_line}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_package, create_standards, set_rule,
}
import shop_standards.{few_parameters, no_nested_case}

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The file that init wrote, with two changes of the team: one rule of
/// the package is a warning, and one is off.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_package(shop_standards.create_shop_standards())
  |> set_rule(no_nested_case() |> set_severity(Warn))
  |> set_rule(few_parameters() |> set_severity(Off))
}
```

### The run shows what the team changed <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/package_changed.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Changed: Lint.NoNestedCase (severity: error -> warn)
Off: Functions.FewParameters
No problems.
```

The `Changed:` line names each rule of a package that your file changed, with each changed part. A part with a value shows the value from the package and your value. Other parts, such as the why, show only their name. A rule that is only off is not on the `Changed:` line: it is on the `Off:` line. The agent reporter shows the `Changed:` line too, and the SARIF log has the changes in the properties of the run.

## Standards in a project of their own

Some teams keep the standards out of the package. For example, a package cannot have a development dependency on a rule package that itself depends on the package. Then make a project for the standards in a folder of the package, and point it at the package with `--root`.

### Start the standards of the folder above <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/init_root.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
cd shop
gleam new standards
cd standards
gleam add --dev dream_quality
gleam run -m dream_quality -- init --root=..
```

### What init says for another root <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/init_root.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Wrote dev/our_standards.gleam, STANDARDS.md and AGENTS.md.
Each full run writes the rules into STANDARDS.md, between its two markers. Your own text around them stays.
Each full run writes the rules for agents into AGENTS.md, between its two markers. Your own text around them stays.
A full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.
To accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE
For no baseline, remove the line set_baseline.
It checks the package in the folder "..". Run it from this folder. It leaves out standards/**, the files of this project.

No rule is on yet. Next:
1. Pick rules from the list of all rules: https://hexdocs.pm/dream_quality/rules.html
2. Add each one to the file with add_rule. The guide shows how: https://hexdocs.pm/dream_quality/choosing-rules.html
3. Run the checks: gleam run -m our_standards
Until you add a rule, the run says that no rule is on, and stops with exit code 2.
```

### The file that init writes for another root <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/init/root.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command_line}
import dream_quality/standards.{
  type Standards, create_standards, set_agent_document, set_baseline,
  set_document, set_exclude, set_root,
}

pub fn main() -> Nil {
  run_command_line(create_standards_standards())
}

/// The standards of the package, for `main`.
pub fn create_standards_standards() -> Standards {
  create_standards()
  |> set_root("..")
  |> set_exclude(["standards/**"])
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
}
```

`set_root` makes each path of the run relative to the folder of the package: the paths of the command line, and each `include` and `exclude` pattern. The root must hold a `gleam.toml`. The project of the standards is in a folder of the package, so `init` leaves it out of the run with `set_exclude`.

You can give `--root` and `--package` together.

## What init does not do

- It never changes a file. When `dev/our_standards.gleam` is there, it stops with exit code 2, and writes nothing.
- It writes only `dev/our_standards.gleam`, `STANDARDS.md` and `AGENTS.md`. It does not add a dependency. Add the packages with `gleam add` first.
- It picks no rule for you. A blank start has no rule, and a start from a rule package has the rules of that package.

`gleam run -m our_standards -- init` does not run `init`: it stops and says to use `gleam run -m dream_quality -- init`.
