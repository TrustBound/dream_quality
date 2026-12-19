# Make a rule package

A rule package gives the same rules to each package of your team. It is a Gleam package with one function that gives a `RulePackage`: a name and a list of rules. A team adds it with `add_package`, and can change each rule or turn it off.

## Contents

- [Write the package](#write-the-package)
- [What a team can change](#what-a-team-can-change)
- [Rules that read other files](#rules-that-read-other-files)
- [Test the package](#test-the-package)
- [Publish the package](#publish-the-package)

## Write the package

1. Make a Gleam package:

```sh illustration
gleam new shop_standards
cd shop_standards
```

2. Add Dream Quality as a dependency, not a development dependency. The teams that use your package run its rules:

```sh
gleam add dream_quality
```

Until Dream Quality 0.1.0 is on Hex, `gleam add` cannot find it: add it from GitHub, as [Before the release](../../README.md#before-the-release) shows. Put the line under `[dependencies]` here.

3. In `src/shop_standards.gleam`, write one public function with no parameters that gives the rule package. `init --package` looks for this function, so give only one.

4. Write each rule as a public function of its own. Then a team can give its form of the rule to `set_rule`, such as `shop_standards.no_nested_case() |> set_severity(Warn)`.

### The rule package of a shop <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/shop_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The rule package of a shop team: a small rule package, as a team would
//// publish it on Hex. It gives names, limits, whys and links to the general
//// rules of Dream Quality. The links are placeholders.

import dream_quality.{
  type Rule, type RulePackage, create_package, set_exclude, set_link, set_why,
}
import dream_quality/rules/code
import dream_quality/rules/imports.{dependency_levels}

/// All rules of the shop team. A team that adds the package gets each one.
pub fn create_shop_standards() -> RulePackage {
  create_package(name: "shop_standards", rules: [
    no_nested_case(),
    no_error_discard(),
    few_parameters(),
    dependencies_point_down(),
  ])
}

/// No `case` inside a `case`.
pub fn no_nested_case() -> Rule {
  code.no_nested_case(max_depth: 1)
  |> set_why("A named function says what the inner choice is about.")
  |> set_link("https://example.com/shop-standards#nested-case")
}

/// A `case` on a call names the reason of each error.
pub fn no_error_discard() -> Rule {
  code.no_error_discard()
  |> set_why("The reason of an error is what a person needs to fix it.")
  |> set_link("https://example.com/shop-standards#error-reason")
}

/// At most two parameters without a label, except in the tests.
pub fn few_parameters() -> Rule {
  code.few_parameters(max_unlabelled: 2)
  |> set_exclude(["test/**"])
  |> set_why("A label says which value goes where.")
  |> set_link("https://example.com/shop-standards#labels")
}

/// The packages of the shop ship only with packages at a lower level.
pub fn dependencies_point_down() -> Rule {
  dependency_levels(from_lowest: [
    ["shop_money"],
    ["shop_cart", "shop_tax"],
    ["shop_web"],
  ])
  |> set_why("If two packages need each other, nobody can release one alone.")
  |> set_link("https://example.com/shop-standards#levels")
}
```

The rules can come with Dream Quality, as here, or be [rules of your own](writing-rules.md). Give each rule a why and a link to the page of your team, so that a person who reads a report knows the reason. The links in this example are placeholders.

The levels and lists of the [dependency rules](../rules.md#importsdependencylevels) come from your team, as all settings do. Dream Quality has no level or list of its own.

## What a team can change

Nothing in a rule package is locked. A team that adds your package gets each rule as you wrote it. Then it can:

- change a rule: `set_rule` takes the form of the team, such as a warning, other `include` and `exclude` patterns, or another limit.
- turn a rule off: `set_rule` with `set_severity(Off)`.

Each run shows what the team changed, on the `Changed:` line, and each rule that the team turned off, on the `Off:` line. [The start guide](getting-started.md#change-a-rule-of-the-package) shows both lines.

Two rules cannot have the same name in one standards. When the team adds a rule with `add_rule` that has the name of a rule of your package, the run stops with exit code 2. So does a second package with a rule of the same name. Use `set_rule` to change a rule of a package.

An `include` or `exclude` pattern of your package can match no file in a package of the team. For example, `test/**` matches nothing in a package with no tests. The run does not report a pattern of your package. It reports a pattern that the team wrote and that matches no file.

### Read a rule package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/package_rule_names.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{get_name, get_package_name, get_package_rules}
import gleam/list.{map}
import gleam/string.{join}
import shop_standards.{create_shop_standards}

/// The name of a rule package, and the names of its rules in their order:
/// "shop_standards: Lint.NoNestedCase, Lint.NoErrorDiscard, ...".
pub fn describe_package() -> String {
  let package = create_shop_standards()
  let names = map(get_package_rules(package), get_name)
  get_package_name(package) <> ": " <> join(names, ", ")
}
```

## Rules that read other files

A rule of your package can read a file that is not Gleam, such as `gleam.toml`, `README.md` or `LICENCE`. Give it the check `OnTexts`, with the paths of the files from the root of the package. A path can be a pattern: `*` stands for one part of a name, and `**` for any number of folders, also none. So `docs/**/*.md` names each Markdown file under `docs`. A pattern never names a Gleam module.

The rule gets the files in a `Texts`. `get_text_files` gives the files that the paths name. Each file is a `TextFile`: read its path with `get_text_path` and its text with `get_text`. Report a line with `create_text_finding`, and bytes of a line, such as one word, with `create_text_span_finding`: the report then shows the column.

### A rule that reads LICENCE <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/licence_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
  create_rule, create_text_finding, get_text, get_text_files, get_text_path,
  get_text_paths,
}
import gleam/list.{filter_map}
import gleam/string.{starts_with}

/// Reports a LICENCE file whose first line does not name the licence.
pub fn licence_named() -> Rule {
  create_rule(
    name: "Package.LicenceNamed",
    description: "The first line of LICENCE names the licence.",
    check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
  )
}

/// The files that the rule reads: ["LICENCE"].
pub fn get_licence_paths() -> List(String) {
  get_text_paths(licence_named())
}

fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
  filter_map(get_text_files(texts), check_first_line)
}

fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
  case starts_with(get_text(file), "Apache License") {
    True -> Error(Nil)
    False ->
      Ok(create_text_finding(
        file,
        line: 1,
        message: get_text_path(file) <> " does not start with Apache License",
      ))
  }
}
```

`explain`, `--times` and the SARIF log name the files of such a rule. When an exact path of `OnTexts` is not in the package, the run stops with exit code 2 and names the file. A pattern that matches no file stops nothing: a package can have no such file, as a package with no Erlang file has none for `**/*.erl`. `--times` then shows the rule with 0 files and its patterns, so you can still see a rule that reads nothing. A Markdown, TOML, YAML or shell file can hold an exception for the rule, as [the exceptions guide](exceptions.md#exceptions-in-markdown-and-other-text-files) shows. To leave a file out, a team uses `set_exclude` on the rule.

The tool reads a text only when it is UTF-8, has no zero byte, and has at most 1,000,000 bytes. For another file, the run stops with exit code 2 and says why. The tool never reads the folders of outputs and dependencies: `build`, `_build`, `ebin`, `gen`, `deps`, `node_modules` and `.git`, at any depth, except under the folders `src`, `test` and `dev` beside a `gleam.toml`, where Gleam compiles each module. A rule that names a file in such a folder gets a diagnostic that names the folder. It reads hidden folders, such as `.github`. It reads a file through a link, but it does not follow a link to a folder.

A rule that needs the modules and a text together, such as the modules and `gleam.toml`, takes the check `OnModulesAndTexts(paths:, find:)`. Its `find` gets all modules with their syntax, the texts that `paths` names, and the settings, in one call, so its input is always all files. Its findings are about modules, so its include, its exclude and the exceptions are about modules, and they never leave a text out. `Tests.NoHiddenCode` and `Api.NoInternalAttribute` read `gleam.toml` this way.

`get_paths` gives the path of each file of the package, also of files that no rule reads, such as images. A rule with `paths: []` reads no text, and gets only these paths. Report a whole file with `create_file_finding`: the problem has no line, so its line is 0. A file can be missing, as here. The run then reports it when it checks the path of the file.

### A rule about files that are not there <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/necessary_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type Finding, type Rule, type Settings, type Texts, OnTexts,
  create_file_finding, create_rule, get_paths, is_text_check,
}
import gleam/list.{contains, filter, map}

/// Reports each file of the list that the package does not have.
pub fn necessary_files() -> Rule {
  create_rule(
    name: "Package.NecessaryFiles",
    description: "The package has a README.md, a LICENSE and a CHANGELOG.md.",
    check: OnTexts(paths: [], find: find_missing_files),
  )
}

/// True: the rule reads no text, but its check is a check of texts, so it
/// gets the paths of the package.
pub fn is_necessary_files_text_check() -> Bool {
  is_text_check(necessary_files())
}

fn find_missing_files(texts: Texts, _settings: Settings) -> List(Finding) {
  let there = get_paths(texts)
  ["README.md", "LICENSE", "CHANGELOG.md"]
  |> filter(is_missing(_, there))
  |> map(create_missing_finding)
}

fn is_missing(path: String, there: List(String)) -> Bool {
  !contains(there, path)
}

fn create_missing_finding(path: String) -> Finding {
  create_file_finding(path, message: path <> " does not exist: add it")
}
```

### Read Markdown

`parse_markdown` of `dream_quality/markdown` gives the blocks of a Markdown text with their lines: each `Heading`, `Fence`, `Comment`, `Paragraph`, `Definition` and `OtherBlock`. It follows the block rules of CommonMark, with quotes, list items, underlined headings and HTML blocks. A heading or a comment inside a fence, indented code or an HTML block is not a block. `get_block_links` gives the links of the headings and paragraphs with their lines, and `get_plain_text` gives the text of a heading as a reader sees it. The tool has no reader for TOML or YAML: a rule package that needs one adds it as its own dependency.

A rule with a list setting uses a `TextsSetting`. A team gives its own list with `set_texts`.

### A rule with a list of words <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/allowed_words_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts,
  type TextsSetting, OnTexts, create_rule, create_text_finding,
  create_texts_setting, get_text, get_text_files, get_texts, set_texts,
}
import gleam/list.{append, filter, flat_map, map}
import gleam/string.{contains, split}

/// The words that README.md must not use. A team gives its own list.
pub fn words_setting() -> TextsSetting {
  create_texts_setting(
    name: "words",
    description: "The words that README.md must not use.",
    default: [],
  )
}

/// Reports each line of README.md with a word of the list.
pub fn banned_words() -> Rule {
  create_rule(
    name: "Docs.BannedWords",
    description: "README.md uses none of the banned words.",
    check: OnTexts(paths: ["README.md"], find: find_banned_words),
  )
  |> set_texts(setting: words_setting(), value: ["simply", "obviously"])
}

fn find_banned_words(texts: Texts, settings: Settings) -> List(Finding) {
  let words = get_texts(settings, words_setting())
  flat_map(get_text_files(texts), find_in_file(_, words))
}

fn find_in_file(file: TextFile, words: List(String)) -> List(Finding) {
  get_text(file)
  |> split("\n")
  |> find_in_lines(file:, words:, number: 1)
}

fn find_in_lines(
  lines: List(String),
  file file: TextFile,
  words words: List(String),
  number number: Int,
) -> List(Finding) {
  case lines {
    [] -> []
    [line, ..rest] ->
      filter(words, contains(line, _))
      |> map(create_text_finding(file, line: number, message: _))
      |> append(find_in_lines(rest, file:, words:, number: number + 1))
  }
}
```

A setting that holds one choice from a fixed list, such as who calls an item, uses `create_choice_setting`. `validate_rules` refuses a value that is not one of its choices with `SettingValueUnknown`, so the check of the rule reads only known texts.

## Test the package

Test each rule with the test kit of Dream Quality, as [the testing guide](testing-rules.md) shows. The kit also runs a rule of `OnTexts`: give the sample the path of the file, such as `create_sample(path: "LICENCE", source: "MIT License\n")`. Expect a problem about a whole file with `create_expected_file_problem(path:, message:)`.

## Publish the package

Publish the package to Hex with `gleam publish`, once Dream Quality 0.1.0 is on Hex: Hex takes no package with a dependency from GitHub. A team then adds it and starts its standards from it. The team adds Dream Quality too, because the file of its standards imports it.

### Start from the package <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/init_package.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam add --dev dream_quality shop_standards
gleam run -m dream_quality -- init --package=shop_standards
```

[The start guide](getting-started.md#a-start-from-a-rule-package) shows the output.
