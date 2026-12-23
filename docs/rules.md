# All rules

This page lists every rule that comes with Dream Quality. Four of them check the `nolint` comments, and they are on in each new standards. The others check the code. They are all optional, and they are all off until your team adds them. Use one, some or none of them. Your team can also [write its own rules](guides/writing-rules.md).

A rule on this page is not advice. Teams can disagree about each of them, so each rule says when a team wants it and when a team does not. To try a rule on your code before you decide, read [Choose the rules of your team](guides/choosing-rules.md).

The Fix column says whether the word `fix` repairs a problem of the rule by itself: None, Safe or Unsafe. A heading such as "A nested case and its fix" shows a repair by hand.

| Rule | What it reports | Settings | Fix |
| --- | --- | --- | --- |
| [`Lint.NoNestedCase`](#lintnonestedcase) | A `case` more than `max_depth` levels deep | `max_depth`, 1 or more | None |
| [`Lint.NoErrorDiscard`](#lintnoerrordiscard) | A `case` directly on a call that drops the reason of an `Error` | None | None |
| [`Functions.FewParameters`](#functionsfewparameters) | A function with more than `max_unlabelled` parameters without a label | `max_unlabelled`, 0 or more | None |
| [`Naming.NoModulePrefix`](#namingnomoduleprefix) | A public function whose name starts with the name of its module | None | None |
| [`Imports.DependencyLevels`](#importsdependencylevels) | A dependency in `gleam.toml` at the same level or higher | `levels`, the packages of each level | None |
| [`Imports.ForbiddenDevelopmentDependencies`](#importsforbiddendevelopmentdependencies) | A development dependency in `gleam.toml` that a package must not have | `forbidden`, the packages and their lists | None |
| [`Imports.NoPathDependency`](#importsnopathdependency) | A dependency in `gleam.toml` with a `path` | None | None |
| [`Imports.NoGitDependency`](#importsnogitdependency) | A dependency in `gleam.toml` with a `git` address | None | None |
| [`Imports.AllowedDependencies`](#importsalloweddependencies) | A dependency in `gleam.toml` that is not on the list `allowed` | `allowed`, the package names | None |
| [`Lint.NoPanic`](#lintnopanic) | A `panic` | None | None |
| [`Lint.NoTodo`](#lintnotodo) | A `todo` | None | None |
| [`Lint.NoEcho`](#lintnoecho) | An `echo` | None | Unsafe |
| [`Lint.NoLetAssert`](#lintnoletassert) | A `let assert` | None | None |
| [`Lint.NoAssert`](#lintnoassert) | An `assert` | None | None |
| [`Lint.NoAnonymousLogic`](#lintnoanonymouslogic) | An anonymous function whose body is not one call | None | None |
| [`Lint.NoKeptCapture`](#lintnokeptcapture) | A capture that a function returns or a `let` keeps | None | None |
| [`Lint.NoHiddenUnusedParameter`](#lintnohiddenunusedparameter) | A `_` parameter of a private function that the module only calls | None | None |
| [`Functions.FewPaths`](#functionsfewpaths) | A function with more than `max_paths` paths that does more than route | `max_paths`, 1 or more | None |
| [`Functions.MaxFunctionLines`](#functionsmaxfunctionlines) | A function with more than `max_lines` lines | `max_lines`, 1 or more | None |
| [`Files.MaxFileLines`](#filesmaxfilelines) | A file with more than `max_lines` lines | `max_lines`, 1 or more | None |
| [`Lint.BannedCalls`](#lintbannedcalls) | A call of a function on the list `calls` | `calls`, the functions and the modules | None |
| [`Lint.NoCopiedFunction`](#lintnocopiedfunction) | A function with the same types and body as an earlier function, with at least `min_body_nodes` nodes | `min_body_nodes`, 1 or more | None |
| [`Types.MaxBoolFields`](#typesmaxboolfields) | A constructor with more than `max_fields` fields of the type `Bool` | `max_fields`, 0 or more | None |
| [`Types.NoPairedOptions`](#typesnopairedoptions) | Two `Option` fields that each place sets together | None | None |
| [`Functions.NoFixedOption`](#functionsnofixedoption) | An `Option` parameter of a private function that each call gives `None`, or each call gives `Some` | None | None |
| [`Functions.NoFixedText`](#functionsnofixedtext) | A parameter of a private function that each call gives as a fixed text, and that only picks a branch of a `case` | None | None |
| [`Functions.ClientPlace`](#functionsclientplace) | A parameter of a listed type that is not in the place that `place` allows: first, or the last without a label | `types`, the type names; `place`, first, last or both | None |
| [`Functions.BoolPrefix`](#functionsboolprefix) | A function whose name starts with one of `prefixes` and that writes no return type, or writes one that is not `Bool` | `prefixes`, the starts of the names | None |
| [`Functions.WrittenReturnType`](#functionswrittenreturntype) | A public function that writes no return type | None | None |
| [`Naming.NoPropertyWithoutGet`](#namingnopropertywithoutget) | A public function named `{type}_{field}` that only reads that field | None | None |
| [`Naming.BannedWords`](#namingbannedwords) | A name with a word on the list `words` | `words`, the words in lower case | None |
| [`Naming.BannedFirstWords`](#namingbannedfirstwords) | A function name that starts with a word on the list `words` | `words`, the words in lower case | None |
| [`Naming.NoGetFromStorage`](#namingnogetfromstorage) | A `get_` function that calls a function on the list `storage` | `storage`, the functions and the modules | None |
| [`Naming.MaxNameWords`](#namingmaxnamewords) | A name with more than `max_words` words | `max_words`, 1 or more | None |
| [`Naming.ListedVerb`](#naminglistedverb) | A function with no verb of the list `verbs` that is not named as the value that it gives | `verbs`, patterns of the whole name; `named_types`, the types whose values hold their own names | None |
| [`Docs.ModuleDoc`](#docsmoduledoc) | A module in `src` with no `////` comment | None | None |
| [`Docs.FunctionDoc`](#docsfunctiondoc) | A public function in `src` with no doc comment | None | None |
| [`Docs.TypeDoc`](#docstypedoc) | A public type or type alias in `src` with no doc comment | None | None |
| [`Docs.ConstructorDoc`](#docsconstructordoc) | A constructor of a public type in `src` with no doc comment | None | None |
| [`Docs.ConstantDoc`](#docsconstantdoc) | A public constant in `src` with no doc comment | None | None |
| [`Docs.FunctionExample`](#docsfunctionexample) | A public function in `src` whose doc comment has no Gleam block | None | None |
| [`Docs.FenceLanguage`](#docsfencelanguage) | A code fence in a Markdown file that names no language | None | None |
| [`Docs.ReadmeMissingSection`](#docsreadmemissingsection) | A section of the list `sections` with no `##` heading in `README.md` | `sections`, the names in order | None |
| [`Docs.ReadmeExtraSection`](#docsreadmeextrasection) | A `##` heading of `README.md` that is not on the list `sections` | `sections`, the names in order | None |
| [`Docs.ReadmeSectionOrder`](#docsreadmesectionorder) | A `##` heading of `README.md` before one that the list puts first | `sections`, the names in order | Safe |
| [`Docs.ReleaseNoteMissingSection`](#docsreleasenotemissingsection) | A section of the list with no `##` heading in a release note in `releases/` | `sections`, the names | None |
| [`Docs.LinkText`](#docslinktext) | A link in a Markdown file whose whole text is on the list `texts` | `texts`, such as `click here` | None |
| [`Docs.LinkTarget`](#docslinktarget) | A relative link or image in a Markdown file to a file that the package does not have | None | None |
| [`Docs.GuideExample`](#docsguideexample) | A guide with no `gleam` code fence | The paths of the guides | None |
| [`Docs.GuideContents`](#docsguidecontents) | A guide with no link to one of its own headings | The paths of the guides | Safe |
| [`Files.NecessaryFiles`](#filesnecessaryfiles) | A path of the list `paths` that the package does not have | `paths`, files, folders and patterns | None |
| [`Modules.PartOrder`](#modulespartorder) | A part of a file that comes after a part that the list `order` puts later | `order`, the parts of a file | Safe |
| [`Modules.NoModuleAndFolder`](#modulesnomoduleandfolder) | A name that is a public module and also a folder of public modules | None | None |
| [`Modules.InternalFolders`](#modulesinternalfolders) | A module directly in `<package>/internal/` | None | None |
| [`Imports.NoNeedlessQualification`](#importsnoneedlessqualification) | A name written with its module, as `list.map`, when no other name clashes | None | Safe |
| [`Imports.ForbiddenImports`](#importsforbiddenimports) | An import of a module that matches a pattern of `modules` | `modules`, patterns of module names | None |
| [`Tests.ArrangeActAssert`](#testsarrangeactassert) | A test with a section line missing, two times, out of order, or with no statement under it | `functions` and `sections`; `optional_sections` and `joined_sections` by setters | None |
| [`Tests.NoLostAssertion`](#testsnolostassertion) | An assertion whose result a test throws away | `assertions`, the functions that end an assertion | None |
| [`Tests.NoComparedBool`](#testsnocomparedbool) | A matcher of `Bool` that gets a comparison, as `a == b` | `matchers` and `steps`, functions | None |
| [`Tests.OneMatcherPerFile`](#testsonematcherperfile) | A second matcher in a file | `type_name`, the result type of a matcher | None |
| [`Tests.TestFileForModule`](#teststestfileformodule) | A public module with a public function and no test file of the same name | None | None |
| [`Tests.NoHiddenCode`](#testsnohiddencode) | A test that uses an item with `@internal`, or calls an Erlang module that Gleam hides | None | None |
| [`Erlang.NoAnonymousFun`](#erlangnoanonymousfun) | An anonymous function in an Erlang file | None | None |
| [`Modules.HiddenOutsideInternal`](#moduleshiddenoutsideinternal) | A module in `src` that `internal_modules` in `gleam.toml` hides outside `<package>/internal/` | None | None |
| [`Git.CommitTitle`](#gitcommittitle) | A part of a commit title that is not the form of Conventional Commits, or not the choice of the team | `types`, `scope`, `type_case`, `scopes`, `scope_patterns`, `breaking_mark`, `first_letter` | None |
| [`Git.TitleLength`](#gittitlelength) | A commit title of more characters than the most | `max`, the most characters | None |
| [`Git.TitleEnd`](#gittitleend) | A commit title that ends with a text of the list, such as a full stop | `endings`, the texts | None |
| [`Git.TitlePattern`](#gittitlepattern) | A commit title that matches no pattern of the list | `patterns`, the patterns | None |
| [`Git.BlankLineAfterTitle`](#gitblanklineaftertitle) | A commit body that starts on the line below the title | none | None |
| [`Git.BodyLineLength`](#gitbodylinelength) | A line of a commit body of more characters than the most | `max`, the most characters | None |
| [`Git.RequiredFooter`](#gitrequiredfooter) | A commit with no footer of a token of the list | `tokens`, the tokens, and `token_case` | None |
| [`Git.BreakingChangeFooter`](#gitbreakingchangefooter) | A breaking-change footer not in capitals, or, when needed, a title with `!` and no such footer | `footer`, needed or optional | None |
| [`Git.CommitSections`](#gitcommitsections) | A heading line of the list that the text of a commit does not have | `headings`, the lines | None |
| [`Git.CommitSectionOrder`](#gitcommitsectionorder) | A heading of the template before one that the template puts first | the template | None |
| [`Git.EmptyCommitSection`](#gitemptycommitsection) | A section of the template with no text | the template | None |
| [`Git.TextBeforeSections`](#gittextbeforesections) | Text in a commit body before the first heading of the template | the template | None |
| [`Git.BranchPrefix`](#gitbranchprefix) | A branch that is no base branch and does not start with a prefix and a name | `prefixes` and `base` | None |
| [`Git.PullRequestLabel`](#gitpullrequestlabel) | A pull request with no label | None | None |
| [`Git.ForbiddenFiles`](#gitforbiddenfiles) | A file in Git that a pattern names, such as `.env`, or one that the branch added and deleted | `patterns`, `allowed` and `path_case` | None |
| [`Git.ForbiddenFilesIgnored`](#gitforbiddenfilesignored) | A pattern of secret files that Git does not ignore | `patterns`, `allowed` and `path_case` | None |
| [`Api.NoFunctionResult`](#apinofunctionresult) | A public function that returns a function | None | None |
| [`Api.NoTextError`](#apinotexterror) | A public function that returns a `Result` with a `String` error | None | None |
| [`Api.NoNilError`](#apinonilerror) | A public function that returns a `Result` with a `Nil` error | None | None |
| [`Api.NoHiddenType`](#apinohiddentype) | A public function, constant, type alias or field that names a type of a hidden module | None | None |
| [`Api.SharedError`](#apisharederror) | An error type of the package that no public function maps to the shared error type | `shared_type` and `packages` | None |
| [`Api.NoInternalAttribute`](#apinointernalattribute) | An item with `@internal` in a hidden module, or one that no opaque type needs | `allow`; `callers` by a setter | None |
| [`Lint.NoDroppedError`](#lintnodroppederror) | A function of `gleam/result` or `gleam/option` that drops an error of a known type, which a call to a public function of the package gives | None | None |
| [`Lint.NoInspectedError`](#lintnoinspectederror) | `string.inspect` of an error of a known type, which a call to a public function of the package gives | None | None |

These four rules are on from the start. Each one reports a `nolint` comment that a reviewer cannot trust:

| Rule | What it reports | Settings | Fix |
| --- | --- | --- | --- |
| [`Exceptions.NoReason`](#exceptionsnoreason) | An exception with no reason after `--` | None | None |
| [`Exceptions.UnknownRule`](#exceptionsunknownrule) | An exception for a rule that is not in the run | None | None |
| [`Exceptions.Repeated`](#exceptionsrepeated) | A second exception for the same rule that covers a line of the first | None | None |
| [`Exceptions.Unused`](#exceptionsunused) | An exception whose rule ran and found nothing on its lines | None | None |

These two rules come with the checklist. The standards have them when a rule is checked by a reader, and the checklist is in the pull request:

| Rule | What it reports | Settings | Fix |
| --- | --- | --- | --- |
| [`Checklist.MissingBox`](#checklistmissingbox) | An item of the checklist with no box in the text of the pull request | `items`, the titles of the items | None |
| [`Checklist.OpenBox`](#checklistopenbox) | A box of an item with no tick in the text of the pull request | `items`, the titles of the items | None |

The column Fix says what `fix` does with a problem of the rule: `Safe`, it makes the fix after it proves that the package is the same; `Unsafe`, it makes the fix only with `fix --unsafe`; `None`, a person fixes it. See [Fix problems](guides/configuration.md#fix-problems).

Each rule reports only what it can know for certain. When correct code could get a report, the rule claims less, and its section says what it skips.

To turn on a rule, import its function and give it to `add_rule` in [the standards of your package](guides/configuration.md). It then reports errors. Make it a warning with `set_severity`.

In each example, "Flagged" marks what the rule reports when it is on. The tests check that it reports that function and nothing else.

## Lint.NoNestedCase

- **Turn it on when** your team wants each choice in a function with a name.
- **Leave it off when** your team finds two small choices easier to read in one place. Or allow more levels with a higher `max_depth`.
- **Add it:** `no_nested_case(max_depth: 1)`, from `dream_quality/rules/code`

### A nested case and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/nested_case.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### The report for the nested case <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/nested_case.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### A dropped reason and its fixes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/error_reason_discard.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### The report for the dropped reason <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/error_reason_discard.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

[`Lint.NoDroppedError`](#lintnodroppederror) is the rule for a function, such as `result.unwrap`, that drops the error.

## Functions.FewParameters

- **Turn it on when** your team mixed up two arguments of the same type before.
- **Leave it off when** your functions take their arguments by position on purpose, or a framework fixes their shape.
- **Add it:** `few_parameters(max_unlabelled: 2)`, from `dream_quality/rules/code`

### Parameters without labels and their fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/few_parameters.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### The report for the parameters <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/few_parameters.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### A name that repeats the module <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/pool.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### The report for the module name <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/pool.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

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

### The levels of a shop <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/levels.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/command.{run_command_line}
import dream_quality/rules/imports.{
  dependency_levels, forbidden_development_dependencies,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

pub fn main() -> Nil {
  run_command_line(get_shop_standards())
}

/// The packages of a shop, from the lowest level. A package depends
/// only on packages at a lower level. The money package must not use the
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

### A package that depends on a package at its own level <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shop_cart.toml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
name = "shop_cart"
version = "1.0.0"

[dependencies]
shop_money = ">= 1.0.0 and < 2.0.0"
shop_tax = ">= 1.0.0 and < 2.0.0"
```

### The report for the level <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/levels.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.DependencyLevels, 1 error
gleam.toml:6:1: [Imports.DependencyLevels] shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level

1 problem.
```

The levels come from your team. The rule has no level of its own. Give the lowest level first. A package depends only on packages at a lower level, so two packages at the same level cannot use each other. When two packages need each other, nobody can release one of them alone.

The rule reads the `gleam.toml` at the root of the package, and only its `[dependencies]` table. A development dependency does not ship, so it has no level. A package on no level gets no report, and neither does a dependency on no level, such as `gleam_stdlib`. When a name is on two levels, the lower one counts.

When the rule cannot read `gleam.toml`, it reports that on line 1, with the reason. Then it checks nothing in the file.

## Imports.ForbiddenDevelopmentDependencies

- **Turn it on when** some of your packages must not use some others for their tests, such as a package that a tool of your team itself uses.
- **Leave it off when** each package can use any package for its tests.
- **Add it:** `forbidden_development_dependencies(for_packages: lists)`, from `dream_quality/rules/imports`

### A package with a development dependency that it must not have <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shop_money.toml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
name = "shop_money"
version = "1.0.0"

[dependencies]
gleam_stdlib = ">= 0.44.0 and < 2.0.0"

[dev_dependencies]
shop_checks = ">= 1.0.0 and < 2.0.0"
```

### The report for the development dependency <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/forbidden.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.ForbiddenDevelopmentDependencies, 1 error
gleam.toml:8:1: [Imports.ForbiddenDevelopmentDependencies] shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own

1 problem.
```

The lists come from your team, as the levels example above shows. Each entry names a package and the development dependencies that it must not have. Two entries for the same package count as one.

The rule reads the `[dev_dependencies]` and `[dev-dependencies]` tables of `gleam.toml`, because Gleam accepts both. It does not read `[dependencies]`: `Imports.DependencyLevels` checks those. A package that is on no list gets no report.

To check a package with a tool that the package itself must not depend on, run the tool from a project of its own. [The start guide](guides/getting-started.md#standards-in-a-project-of-their-own) shows how.

## Imports.NoPathDependency

- **Turn it on when** you publish the package on Hex. Hex has only packages from Hex, so a package with a path dependency cannot build for its users.
- **Leave it off when** the package is an application that you do not publish, such as a web server with its packages in one repository.
- **Add it:** `no_path_dependencies()`, from `dream_quality/rules/imports`

### The rules of a package on Hex <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/dependencies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/imports.{
  allowed_dependencies, no_git_dependencies, no_path_dependencies,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a package that a shop publishes on Hex, with the
/// packages that it can use.
pub fn get_hex_standards() -> Standards {
  create_standards()
  |> add_rule(no_path_dependencies())
  |> add_rule(no_git_dependencies())
  |> add_rule(
    allowed_dependencies(["gleam_stdlib", "shop_money", "dream_test"]),
  )
}
```

### A gleam.toml with a path, a Git address and a package that is not on the list <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shop_web.toml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
name = "shop_web"
version = "1.0.0"

[dependencies]
gleam_stdlib = ">= 0.44.0 and < 2.0.0"
shop_money = { path = "../shop_money" }
shop_tax = { git = "https://example.com/shop_tax.git", ref = "1a2b3c" }

[dev_dependencies]
dream_test = ">= 2.0.0 and < 3.0.0"
```

### The report for the dependencies <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/dependencies.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.AllowedDependencies, 1 error
gleam.toml:7:1: [Imports.AllowedDependencies] shop_tax in [dependencies] is not on the list of allowed dependencies: remove it, or add it to the list of the rule

Imports.NoGitDependency, 1 error
gleam.toml:7:1: [Imports.NoGitDependency] shop_tax in [dependencies] has a Git address: a package on Hex depends only on Hex packages, so depend on a version from Hex

Imports.NoPathDependency, 1 error
gleam.toml:6:1: [Imports.NoPathDependency] shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex

3 problems.
```

The rule reads the `gleam.toml` at the root of the package: the tables `[dependencies]`, `[dev-dependencies]` and `[dev_dependencies]`. A development dependency counts too. A table such as `[tools.shop_money]` with a `path` key is not a dependency, and gets no report. When the rule cannot read `gleam.toml`, it reports that on line 1, with the reason.

## Imports.NoGitDependency

- **Turn it on when** you publish the package on Hex, as for `Imports.NoPathDependency`.
- **Leave it off when** the package is an application that uses a package from a Git repository on purpose.
- **Add it:** `no_git_dependencies()`, from `dream_quality/rules/imports`

The rule reads the same tables as `Imports.NoPathDependency`. On `main`, feature branches and unknown targets, every dependency with a `git` key fails. On a `release/` branch, a Git dependency needs a nonempty address and a `ref` with a full Git commit ID. A branch, tag or abbreviated ID can move or become ambiguous. The check reads the declaration without fetching the repository. Verify that the lock and the downloaded checkout match the declared commit.

For a pull request, pass `--pull-request` with the metadata file and `--base` with the destination branch, such as `origin/release/3.0.0`. A commit ID alone cannot establish a release target. The head name in `--branch` never authorizes a pin for a pull request into `main`. For a direct run the checked out branch applies, or `--branch` for a detached checkout. Replace pins with Hex versions before merging into `main`, including development dependencies.

The example of `Imports.NoPathDependency` shows its report. A dependency with a `path` is not a Git dependency, so each rule reports one thing.

## Imports.AllowedDependencies

- **Turn it on when** your team decides which packages each package can use, such as a package that must stay small.
- **Leave it off when** a package can use any package that the team reviews in a pull request.
- **Add it:** `allowed_dependencies(names)`, from `dream_quality/rules/imports`

The list comes from your team: the rule has no list of its own, and an empty list reports each dependency. It reads the same tables as `Imports.NoPathDependency`, so a development dependency must be on the list too. The example of `Imports.NoPathDependency` shows its report.

## Lint.NoPanic

- **Turn it on when** your code returns each failure as a value, so that the caller can handle it.
- **Leave it off when** a crash is how your program handles a state that cannot happen, and a supervisor starts the process again.
- **Add it:** `no_panic()`, from `dream_quality/rules/code`

### A panic and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_panic.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int

/// Flagged: a text that is not a number stops the program.
pub fn parse_age(text: String) -> Int {
  case int.parse(text) {
    Ok(age) -> age
    Error(Nil) -> panic as "not a number"
  }
}

/// Passes: the caller gets the failure and decides what to do.
pub fn parse_age_or_fail(text: String) -> Result(Int, Nil) {
  int.parse(text)
}
```

### The report for the panic <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_panic.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoPanic, 1 error
src/no_panic.gleam:7:19: [Lint.NoPanic] panic stops the program: return a Result

1 problem.
```

The rule reports each `panic`, with or without a message, at every level of a function. A name or a text with the word panic gets no report. The rule also checks the tests. To check only the package, give it `set_include(["src/**"])`.

## Lint.NoTodo

- **Turn it on when** unfinished code must not reach a release.
- **Leave it off when** your team keeps `todo` in a branch while it works, and checks the branch only before a merge.
- **Add it:** `no_todo()`, from `dream_quality/rules/code`

### A todo and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_todo.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: the function compiles, and it crashes when it runs.
pub fn get_discount(total: Int) -> Int {
  todo as "discounts"
}

/// Passes: the function is written.
pub fn get_tax(total: Int) -> Int {
  total / 5
}
```

### The report for the todo <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_todo.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoTodo, 1 error
src/no_todo.gleam:3:3: [Lint.NoTodo] todo crashes when the code runs: write the code, or leave the function out

1 problem.
```

Gleam gives a warning for each `todo`. The rule makes it a problem of the run, so that it stops the build in CI. The example is in a text file, because the build of this package treats each warning as an error.

## Lint.NoEcho

- **Turn it on when** your program writes its output only where it means to.
- **Leave it off when** never. `echo` is for a quick look while you work, and a release must not keep it.
- **Add it:** `no_echo()`, from `dream_quality/rules/code`

### An echo and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_echo.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/io

/// Flagged: the program prints the file, the line and the value.
pub fn get_total(prices: List(Int)) -> Int {
  echo prices
  0
}

/// Passes: the output is part of what the program does.
pub fn show_total(total: String) -> Nil {
  io.println(total)
}
```

### The report for the echo <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_echo.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoEcho, 1 error
src/no_echo.gleam:5:3: [Lint.NoEcho] echo prints the file and the line into the program: remove it, or use io.println for real output

Fixes: 1 problem with an unsafe fix: run fix --unsafe.
1 problem.
```

The rule reports `echo` alone and as a step of a pipe. Gleam gives a warning for it too, so the example is in a text file.

The rule has an unsafe fix, which `fix --unsafe` makes, because the compiled code changes: `echo x` gives `x`, `x |> echo` gives `x`, and `as "label"` goes with its `echo`. Gleam warns about a value that a statement does not use, so in a statement before the last one of its block, a variable or a literal goes with its statement, a call stays, and another value gets no fix. There is no fix when a comment is in the bytes that would go.

## Lint.NoLetAssert

- **Turn it on when** your code returns each failure as a value.
- **Leave it off when** your team uses `let assert` for a value that cannot have another shape, and accepts the crash if it does.
- **Add it:** `no_let_assert()`, from `dream_quality/rules/code`

### A let assert and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_let_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/string

/// Flagged: an empty name crashes the program.
pub fn get_initial(name: String) -> String {
  let assert Ok(#(initial, _)) = string.pop_grapheme(name)
  initial
}

/// Passes: the caller gets the failure.
pub fn get_initial_or_fail(name: String) -> Result(String, Nil) {
  case string.pop_grapheme(name) {
    Ok(#(initial, _)) -> Ok(initial)
    Error(Nil) -> Error(Nil)
  }
}
```

### The report for the let assert <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_let_assert.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoLetAssert, 1 error
src/no_let_assert.gleam:5:3: [Lint.NoLetAssert] let assert crashes when the value has another shape: use a case, and return a Result

1 problem.
```

A test can use `let assert` to stop early. To check only the package, give the rule `set_include(["src/**"])`. A plain `let` and an `assert` get no report from this rule.

## Lint.NoAssert

- **Turn it on when** your code returns each failure as a value.
- **Leave it off when** your tests use `assert` to check values, and you do not give the rule an include.
- **Add it:** `no_assert()`, from `dream_quality/rules/code`

### An assert and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: a negative amount crashes the program.
pub fn add_stock(stock: Int, amount: Int) -> Int {
  assert amount >= 0
  stock + amount
}

/// Passes: the caller gets the failure.
pub fn add_stock_or_fail(stock: Int, amount: Int) -> Result(Int, Nil) {
  case amount >= 0 {
    True -> Ok(stock + amount)
    False -> Error(Nil)
  }
}
```

### The report for the assert <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_assert.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoAssert, 1 error
src/no_assert.gleam:3:3: [Lint.NoAssert] assert crashes when the condition is false: return a Result

1 problem.
```

The rule reports an `assert` with or without a message. A `let assert` gets no report from this rule.

## Lint.NoAnonymousLogic

- **Turn it on when** your team wants a name and a test for each step of logic.
- **Leave it off when** your team reads short logic in place more easily than a jump to a named function.
- **Add it:** `no_anonymous_logic()`, from `dream_quality/rules/code`

### Logic in an anonymous function and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_anonymous_logic.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int
import gleam/list

/// Flagged: the step has no name, and no test can call it.
pub fn format_ids(ids: List(Int)) -> List(String) {
  list.map(ids, fn(id) { "#" <> int.to_string(id) })
}

/// Flagged: the body makes two calls, one inside the other.
pub fn format_sizes(ids: List(Int)) -> List(String) {
  list.map(ids, fn(id) { format_id(int.absolute_value(id)) })
}

/// Passes: the step has a name.
pub fn format_ids_named(ids: List(Int)) -> List(String) {
  list.map(ids, format_id)
}

/// Passes: the body is one call, as for a process that starts later.
pub fn format_later(id: Int) -> fn() -> String {
  fn() { format_id(id) }
}

fn format_id(id: Int) -> String {
  "#" <> int.to_string(id)
}
```

### The report for the anonymous function <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_anonymous_logic.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoAnonymousLogic, 2 errors
src/no_anonymous_logic.gleam:6:17: [Lint.NoAnonymousLogic] the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function
src/no_anonymous_logic.gleam:11:17: [Lint.NoAnonymousLogic] the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function

2 problems.
```

The body passes when it is exactly one call of a named function on plain values: `f(x)`, `module.f(x)`, or a pipe of a plain value into one function, as `x |> f` or `x |> f(y)`. A plain value runs no call: a name, a literal, a field such as `order.total`, a constructor such as `Ok(x)` or `Count(limit)` that holds plain values, a record update of plain values, a list or a tuple of them, or a function value such as `f(_, x)` or `fn(x) { ... }`, which the rule checks on its own. Any other body gets a report: two lines, a `let` or a `use` before the call, a block, a call in an argument such as `f(g(x))`, a call before a pipe such as `g(x) |> f`, a pipe of two steps, an operator such as `<>`, a `case`, or a value with no call. A `use` line in a function is not an anonymous function, so it gets no report.

The rule does not report a body that uses a name from outside the anonymous function, such as `fn() { send_count(result, limit) }`. The code does not show whether the team allows that closure, such as at the start of a process, so a reader checks it.

## Lint.NoKeptCapture

- **Turn it on when** your team wants each closure to be visible, so that no value hides in a function.
- **Leave it off when** your code builds functions on purpose, as a library of parsers or handlers does.
- **Add it:** `no_kept_capture()`, from `dream_quality/rules/code`

### A kept capture and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_kept_capture.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/list

/// Flagged: the caller gets a closure that holds the percent.
pub fn create_discount(percent: Int) -> fn(Int) -> Int {
  discount(_, percent)
}

/// Passes: the capture goes straight to a function.
pub fn discount_all(prices: List(Int), percent: Int) -> List(Int) {
  list.map(prices, discount(_, percent))
}

fn discount(price: Int, percent: Int) -> Int {
  price - price * percent / 100
}
```

### The report for the capture <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_kept_capture.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoKeptCapture, 1 error
src/no_kept_capture.gleam:5:3: [Lint.NoKeptCapture] this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function

1 problem.
```

A capture such as `discount(_, percent)` is a closure. The rule reports it in two places: at the end of a function, also at the end of a branch, a block or an anonymous function, and as the value of a `let`. A capture that is an argument, or a step of a pipe, gets no report.

## Lint.NoHiddenUnusedParameter

- **Turn it on when** your team removes a value that nothing uses, instead of hiding the warning with `_`.
- **Leave it off when** your team keeps the shape of private functions the same on purpose, for a later change.
- **Add it:** `no_hidden_unused_parameter()`, from `dream_quality/rules/code`

### A hidden parameter and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_hidden_unused_parameter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/list

pub fn get_total(price: Int) -> Int {
  add_tax(price, 20)
}

pub fn count_items(items: List(String)) -> Int {
  list.fold(items, 0, add_one)
}

/// Flagged: each use of add_tax is a call, so no call needs `_rate`.
fn add_tax(price: Int, _rate: Int) -> Int {
  price + price / 5
}

/// Passes: `list.fold` needs a function with two parameters.
fn add_one(count: Int, _item: String) -> Int {
  count + 1
}
```

### The report for the hidden parameter <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_hidden_unused_parameter.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoHiddenUnusedParameter, 1 error
src/no_hidden_unused_parameter.gleam:12:1: [Lint.NoHiddenUnusedParameter] _rate is never used, and each use of add_tax is a call: remove the parameter from add_tax and from each call

1 problem.
```

Gleam warns about an unused parameter, and `_` turns the warning off. That is right when an interface needs the parameter, as for `list.fold`. A private function that the module only calls has no such interface. The rule skips a public function, an external function, and a function that the module uses as a value, also in a capture or a constant. A function with a definition for each `@target` gets no report: the calls are the same for each target, so a parameter that one definition uses must stay in the other.

## Functions.FewPaths

- **Turn it on when** your team wants each function to do one job: choose, or work.
- **Leave it off when** your team reads a function with many paths more easily in one place.
- **Add it:** `few_paths(max_paths: 3)`, from `dream_quality/rules/code`

### Work and a choice in one function, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/few_paths.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged with `few_paths(max_paths: 3)`: it works out the days, then it
/// chooses between four texts.
pub fn format_delivery(hours: Int) -> String {
  let days = hours / 24
  case days {
    0 -> "Today"
    1 -> "Tomorrow"
    2 -> "In two days"
    _ -> "Later"
  }
}

/// Passes: it only routes, so its branches are easy to read.
pub fn format_days(days: Int) -> String {
  case days {
    0 -> "Today"
    1 -> "Tomorrow"
    2 -> "In two days"
    _ -> "Later"
  }
}

/// Passes: the work and the choice are apart.
pub fn format_delivery_in_steps(hours: Int) -> String {
  format_days(hours / 24)
}
```

### The report for the paths <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/few_paths.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.FewPaths, 1 error
src/few_paths.gleam:3:1: [Functions.FewPaths] format_delivery has 4 paths and does more than route, the most is 3: move the case at line 5 into a function of its own

1 problem.
```

A function has one path, and each `case` adds one path less than its branches. Each `&&` and `||` adds one path. The rule counts the anonymous functions inside too. A function that only routes gets no report, however many branches it has. It routes when its whole body is one `case`, its subjects have no `case`, `&&` or `||`, and each branch is one expression with no `case`. The message names the `case` or the condition with the most paths, to move first.

Your team picks the number.

## Functions.MaxFunctionLines

- **Turn it on when** your team wants to see each function on one screen.
- **Leave it off when** your team reads a long, flat list of steps more easily in one place.
- **Add it:** `max_function_lines(max_lines: 5)`, from `dream_quality/rules/code`

### A long function and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/max_function_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged with `max_function_lines(max_lines: 5)`: it has 6 lines.
pub fn get_total(price: Int, count: Int) -> Int {
  let subtotal = price * count
  let tax = subtotal / 5
  let shipping = 4
  subtotal + tax + shipping
}

/// Passes: one step has a function of its own.
pub fn get_total_in_steps(price: Int, count: Int) -> Int {
  let subtotal = price * count
  subtotal + get_extras(subtotal)
}

fn get_extras(subtotal: Int) -> Int {
  subtotal / 5 + 4
}
```

### The report for the long function <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/max_function_lines.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.MaxFunctionLines, 1 error
src/max_function_lines.gleam:2:1: [Functions.MaxFunctionLines] get_total has 6 lines, the most is 5: move a step into a function of its own

1 problem.
```

The count goes from the line of `fn` to the line of the last `}`, with the empty lines. The doc comment does not count.

Your team picks the number.

## Files.MaxFileLines

- **Turn it on when** your team wants each module to have one job that a reader can see at once.
- **Leave it off when** your team keeps all the parts of a subject in one module.
- **Add it:** `max_file_lines(max_lines: 12)`, from `dream_quality/rules/code`

### A long file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/max_file_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged with `max_file_lines(max_lines: 12)`: the file has 20 lines.
pub fn get_price(cents: Int) -> Int {
  cents / 100
}

pub fn get_tax(cents: Int) -> Int {
  cents / 5
}

/// This part has its own job: it could be a module of its own.
pub fn format_receipt(total: Int) -> String {
  "Total: " <> format_cents(total)
}

fn format_cents(cents: Int) -> String {
  case cents {
    0 -> "free"
    _ -> "some"
  }
}
```

### The report for the long file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/max_file_lines.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Files.MaxFileLines, 1 error
src/max_file_lines.gleam:13:1: [Files.MaxFileLines] this file has 20 lines, the most is 12: move a part with its own job into a module of its own

1 problem.
```

The report is on the first line after the most. The empty lines at the end of the file do not count.

Your team picks the number.

## Lint.BannedCalls

- **Turn it on when** your team bans a function, for example because it hides an error or writes output.
- **Leave it off when** your team has no function that it bans in all code.
- **Add it:** `banned_calls(calls: ["gleam/io", "gleam/string.inspect"])`, from `dream_quality/rules/code`

### Banned calls and their fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/banned_calls.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int
import gleam/io
import gleam/string

/// Flagged: both calls are on the list.
pub fn print_total(total: Int) -> Nil {
  io.println(string.inspect(total))
}

/// Passes: the caller gets the text, and decides where it goes.
pub fn format_total(total: Int) -> String {
  int.to_string(total)
}
```

### The report for the banned calls <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/banned_calls.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.BannedCalls, 2 errors
src/banned_calls.gleam:7:3: [Lint.BannedCalls] this code calls gleam/io.println, which your standards ban: remove the call
src/banned_calls.gleam:7:14: [Lint.BannedCalls] this code calls gleam/string.inspect, which your standards ban: remove the call

2 problems.
```

An entry is one function, as `gleam/string.inspect`, or a whole module, as `gleam/io`. The rule finds the call through the module name, an alias, an imported name, and a step of a pipe. For an Erlang or JavaScript function, write the module and the function with a colon, as `persistent_term:put`. Then the rule reports each external function that names it. A local function or a variable with the same name gets no report.

To keep local time in the user interface, list the calls that give local time, give the rule a name of the team, and leave out the folders of the user interface:

### Local time outside the user interface <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rules/local_time.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_exclude, set_name}
import dream_quality/rules/code.{banned_calls}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The calls that give local time.
const local_time_calls = [
  "gleam/time/calendar.local_offset", "calendar:local_time", "erlang:localtime",
]

/// The standards of a team that uses UTC outside the user interface.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    banned_calls(calls: local_time_calls)
    |> set_name("Time.NoLocalTime")
    |> set_exclude(["src/shop/views/**"]),
  )
}
```

## Lint.NoCopiedFunction

- **Turn it on when** your team wants one place for each piece of logic, and accepts that some reports are two facts that are the same today.
- **Leave it off when** your team keeps two copies on purpose, because they will change apart.
- **Add it:** `no_copied_function(min_body_nodes: 12)`, from `dream_quality/rules/code`

Two functions are the same when they have the same parameter types, the same result type and the same body, with the parameters renamed. The rule compares only functions that give a type to each parameter and to the result, and that have a Gleam body. It reports the later function, names the earlier one and gives the count of nodes of the body. A body of only `todo` holds no code yet, so the rule does not compare it. Two definitions of one name, each for its own `@target`, are not compared.

### Pick min_body_nodes

The rule compares two bodies only when each has at least `min_body_nodes` nodes of the syntax tree. A node is each expression, each pattern, each shorthand field such as `total:`, and each `let`, `use` and `assert`, at every level, also inside an anonymous function. A name of a parameter is no node, so other names do not hide a pair. The count is in each report.

Small bodies often state two facts that are the same today: two limits that are both `10`, or the name to show and the key to sort by that are both `user.name`. A larger body is more often one piece of logic. Pick the number below which your team says two bodies can be two facts, and run the rule on your code: each report shows the count, so a report that your team does not accept shows where to move the limit.

No number makes every report one piece of logic. In the example below, `get_shipping_label` and `get_invoice_heading` have 13 nodes and the same body today, but the label of a parcel and the heading of an invoice can change apart. The rule cannot know that, so a report says that two functions are the same, not that one of them is wrong. A person decides.

### Six pairs and the limit 12 <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_copied_function.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int
import gleam/list
import gleam/option.{type Option, None}
import gleam/string

pub type Item {
  Item(price: Int, count: Int)
}

pub type Bill {
  Bill(subtotal: Int, tax: Int, paid: Int)
}

pub type Receipt {
  Receipt(total: Int, paid: Bool)
}

pub type NameError {
  BadName
}

pub type User {
  User(name: String)
}

pub type Cart {
  Cart(items: List(Item), coupon: Option(String))
}

pub type Order {
  Order(name: String, street: String, city: String, zip: String)
}

pub fn get_line_total(item: Item) -> Int {
  item.price * item.count
}

/// Reported: the same sum with tax, in two places.
pub fn get_cart_total(items: List(Item), tax: Int) -> Int {
  let subtotal = int.sum(list.map(items, get_line_total))
  subtotal + subtotal * tax / 100
}

pub fn get_order_total(lines: List(Item), rate: Int) -> Int {
  let subtotal = int.sum(list.map(lines, get_line_total))
  subtotal + subtotal * rate / 100
}

/// Reported: the same check of a name, in two places.
pub fn check_user_name(name: String) -> Result(String, NameError) {
  case string.length(name) > 0 && string.length(name) <= 64 {
    True -> Ok(name)
    False -> Error(BadName)
  }
}

pub fn check_shop_name(title: String) -> Result(String, NameError) {
  case string.length(title) > 0 && string.length(title) <= 64 {
    True -> Ok(title)
    False -> Error(BadName)
  }
}

/// Reported: the same receipt, in two places.
pub fn create_receipt(bill: Bill) -> Receipt {
  let total = bill.subtotal + bill.tax
  Receipt(total:, paid: bill.paid >= total)
}

pub fn create_store_receipt(sale: Bill) -> Receipt {
  let total = sale.subtotal + sale.tax
  Receipt(total:, paid: sale.paid >= total)
}

/// Left: two limits that are 10 today, and can change apart.
pub fn get_default_timeout() -> Int {
  10
}

pub fn get_default_retries() -> Int {
  10
}

/// Left: the name to show and the key to sort by are the same today.
pub fn get_display_name(user: User) -> String {
  user.name
}

pub fn get_sort_key(user: User) -> String {
  user.name
}

/// Left: an empty cart, written in two places.
pub fn create_cart() -> Cart {
  Cart(items: [], coupon: None)
}

pub fn create_empty_cart() -> Cart {
  Cart(items: [], coupon: None)
}

/// Reported, but two facts: the label of a parcel and the heading of an
/// invoice are the same today, and the rule cannot know that they can
/// change apart.
pub fn get_shipping_label(order: Order) -> String {
  string.join([order.name, order.street, order.city, order.zip], ", ")
}

pub fn get_invoice_heading(order: Order) -> String {
  string.join([order.name, order.street, order.city, order.zip], ", ")
}
```

### The report with the limit 12 <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_copied_function.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoCopiedFunction, 4 errors
src/no_copied_function.gleam:44:1: [Lint.NoCopiedFunction] get_order_total has the same parameter types and result type as get_cart_total at line 39, and the same body of 17 nodes when the parameters have the same names
src/no_copied_function.gleam:57:1: [Lint.NoCopiedFunction] check_shop_name has the same parameter types and result type as check_user_name at line 50, and the same body of 22 nodes when the parameters have the same names
src/no_copied_function.gleam:70:1: [Lint.NoCopiedFunction] create_store_receipt has the same parameter types and result type as create_receipt at line 65, and the same body of 14 nodes when the parameters have the same names
src/no_copied_function.gleam:109:1: [Lint.NoCopiedFunction] get_invoice_heading has the same parameter types and result type as get_shipping_label at line 105, and the same body of 13 nodes when the parameters have the same names

4 problems.
```

The pairs of 17, 22 and 14 nodes are each one piece of logic in two places. The pairs of 1, 2 and 4 nodes are left. The pair of 13 nodes is reported, though it is two facts.

## Types.MaxBoolFields

- **Turn it on when** your team wants a type that names each state, so that no wrong mix of flags can exist.
- **Leave it off when** your flags are free of each other, and each mix is right.
- **Add it:** `max_bool_fields(max_fields: 2)`, from `dream_quality/rules/code`

### Many Bool fields and their fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/max_bool_fields.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged with `max_bool_fields(max_fields: 2)`: an order can be sent and not
/// paid.
pub type Order {
  Order(id: Int, is_paid: Bool, is_sent: Bool, is_returned: Bool)
}

/// Passes: each state has a name, and no wrong mix can exist.
pub type Shipment {
  Shipment(id: Int, state: State)
}

pub type State {
  Open
  Paid
  Sent
  Returned
}
```

### The report for the Bool fields <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/max_bool_fields.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Types.MaxBoolFields, 1 error
src/max_bool_fields.gleam:3:1: [Types.MaxBoolFields] Order has 3 Bool fields, the most is 2: make the states a type of their own

1 problem.
```

The rule counts each constructor apart. Only a field of the type `Bool` counts, not `Option(Bool)` or `List(Bool)`.

Your team picks the number.

## Types.NoPairedOptions

- **Turn it on when** your team wants a type that makes a wrong mix of empty fields impossible.
- **Leave it off when** the two fields will be set apart later, and the type is ready for that.
- **Add it:** `no_paired_options()`, from `dream_quality/rules/code`

### Two fields that go together, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_paired_options.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/option.{type Option, None, Some}

/// Flagged: each place sets both fields, or neither.
pub opaque type Order {
  Order(id: Int, paid_on: Option(String), receipt: Option(String))
}

pub fn create_open(id: Int) -> Order {
  Order(id: id, paid_on: None, receipt: None)
}

pub fn create_paid(id: Int, day: String, receipt: String) -> Order {
  Order(id: id, paid_on: Some(day), receipt: Some(receipt))
}

/// Passes: one `Option` holds both values.
pub opaque type Sale {
  Sale(id: Int, payment: Option(Payment))
}

pub type Payment {
  Payment(day: String, receipt: String)
}

pub fn create_sale(id: Int, payment: Option(Payment)) -> Sale {
  Sale(id: id, payment: payment)
}
```

### The report for the paired fields <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_paired_options.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Types.NoPairedOptions, 1 error
src/no_paired_options.gleam:4:1: [Types.NoPairedOptions] each place that builds Order sets both paid_on and receipt, or leaves both empty: put them together in one Option of a type of their own

1 problem.
```

The rule must see each place that builds the type, so it checks only an opaque or a private type. Each place must give `Some(..)` or `None` to both fields. A variable, a record update that sets one of them, or a use of the constructor as a value makes the rule skip the type.

## Functions.NoFixedOption

- **Turn it on when** your team removes a choice that no caller makes.
- **Leave it off when** your team keeps the parameter for a caller that will come soon.
- **Add it:** `no_fixed_option()`, from `dream_quality/rules/code`

### A parameter that no caller fills, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_fixed_option.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/option.{type Option, None}

pub fn send_welcome(to: String) -> String {
  send_mail(to, None)
}

pub fn send_reset(to: String) -> String {
  send_mail(to, None)
}

/// Flagged: each call gives None for copy_to.
fn send_mail(to: String, copy_to: Option(String)) -> String {
  case copy_to {
    option.Some(copy) -> to <> ", " <> copy
    None -> to
  }
}
```

### The report for the parameter <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_fixed_option.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.NoFixedOption, 1 error
src/no_fixed_option.gleam:12:1: [Functions.NoFixedOption] each call of send_mail gives None for copy_to: remove the parameter

1 problem.
```

The rule checks only private functions, because a public function can have callers in other packages. It follows calls with labels and through pipes. A call that gives a variable, a use of the function as a value, or a definition for each `@target`, makes the rule skip the function.

## Functions.NoFixedText

- **Turn it on when** your team wants the compiler to check each value that a `case` chooses between.
- **Leave it off when** the texts come from outside the code, and the fixed calls are only the first ones.
- **Add it:** `no_fixed_text()`, from `dream_quality/rules/code`

### A text that should be a type, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_fixed_text.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub fn log_start() -> Int {
  get_level("info")
}

pub fn log_stop() -> Int {
  get_level("error")
}

/// Flagged: a spelling mistake in a call still compiles.
fn get_level(name: String) -> Int {
  case name {
    "info" -> 1
    _ -> 2
  }
}

/// Passes: the compiler checks each level.
pub type Level {
  Info
  Failure
}

pub fn get_level_number(level: Level) -> Int {
  case level {
    Info -> 1
    Failure -> 2
  }
}
```

### The report for the text <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_fixed_text.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.NoFixedText, 1 error
src/no_fixed_text.gleam:10:1: [Functions.NoFixedText] each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type

1 problem.
```

The rule checks only private functions, so that it sees each call. The function must use the parameter only as the subject of a `case`, and each pattern for it must be a text or `_`. Then the text only picks a branch. A text that the function also writes, such as a label for people in `label <> ": " <> value`, is correct, and gets no report. So does a text that a pattern binds or splits, or that a guard reads. A call that gives a variable, a use of the function as a value, or a definition for each `@target`, makes the rule skip the function.

## Functions.ClientPlace

- **Turn it on when** your team wants the client, such as a connection, in the same place in each function.
- **Leave it off when** your functions follow the order of another library on purpose.
- **Add it:** `client_place(types: ["Connection"])`, from `dream_quality/rules/code`

### A client in the middle, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/client_place.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub type Connection {
  Connection(id: Int)
}

/// Flagged: the connection is between two plain parameters.
pub fn save_order(id: Int, connection: Connection, total: Int) -> Int {
  id + connection.id + total
}

/// Passes: the connection is the subject, so it is first.
pub fn close(connection: Connection) -> Int {
  connection.id
}

/// Passes: the connection is the last parameter without a label.
pub fn save_cart(id: Int, connection: Connection, by user: Int) -> Int {
  id + connection.id + user
}
```

### The report for the client <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/client_place.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.ClientPlace, 1 error
src/client_place.gleam:6:1: [Functions.ClientPlace] connection is neither the first parameter nor the last one without a label: put it after the other parameters without a label

1 problem.
```

The rule checks a function with exactly one parameter of a listed type. That parameter must be first, as the subject of the function, or the last parameter without a label. A parameter with a label gets a report.

By default the client can be first or last. To need one place, set it with `set_client_place`: `LastOnly` for the last parameter without a label, or `FirstOnly` for the first parameter. With `LastOnly`, a client that is the only parameter without a label is both first and last, so it passes.

### Need the client last <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/client_last.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub type Connection {
  Connection(id: Int)
}

/// Flagged with LastOnly: the connection is first, before the id.
pub fn close(connection: Connection, id: Int) -> Int {
  connection.id + id
}

/// Passes: the connection is the last parameter without a label.
pub fn save_cart(id: Int, connection: Connection, by user: Int) -> Int {
  id + connection.id + user
}
```

### The report with LastOnly <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/client_last.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.ClientPlace, 1 error
src/client_last.gleam:6:1: [Functions.ClientPlace] connection is not the last parameter without a label: put it after the other parameters without a label

1 problem.
```

## Functions.BoolPrefix

- **Turn it on when** your team starts the name of a function that gives a `Bool` with a prefix, such as `is_` or `has_`.
- **Leave it off when** your team uses such a prefix for functions that give other types.
- **Add it:** `bool_prefix(prefixes: ["is_", "has_"])`, from `dream_quality/rules/code`

### A function with the prefix and no Bool <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/bool_prefix.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: the name starts with is_, and the type is an Int.
pub fn is_open(hour: Int) -> Int {
  hour
}

/// Flagged: the name starts with has_, and it writes no return type.
pub fn has_items(count: Int) {
  count > 0
}

/// Passes: the name starts with is_, and the type is Bool.
pub fn is_late(hour: Int) -> Bool {
  hour > 22
}
```

### The report for the prefixes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/bool_prefix.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.BoolPrefix, 2 errors
src/bool_prefix.gleam:2:1: [Functions.BoolPrefix] is_open returns Int, not Bool: return a Bool, or give it a name without the prefix
src/bool_prefix.gleam:7:1: [Functions.BoolPrefix] has_items writes no return type: write -> Bool after its parameters

2 problems.
```

The rule checks each function, public and private, also in tests. It reads only the type that is written. A function with the prefix and no return type gets a report: write `-> Bool`. `Bool`, `gleam.Bool` and a name from `import gleam.{type Bool as Flag}` are `Bool`. A name that only contains the prefix, such as `this_is_it`, is not checked. A test whose name starts with the prefix, such as `is_open_test`, gets a report too. To check only the code, add the rule with `set_exclude(["test/**"])` from `dream_quality`.

Because the rule reads the written name, an alias gets a report. With `pub type Flag = Bool`, the function `is_open(cart: Cart) -> Flag` gets "is_open returns Flag, not Bool". Write `Bool` in its place, or give that function an exception with the reason. A module that makes its own type named `Bool`, or imports one from another module, gets a report for each function that returns it, because that type is not the `Bool` of Gleam.

## Functions.WrittenReturnType

- **Turn it on when** your team wants each public function to say what it gives, so that a reader does not need the body.
- **Leave it off when** your team lets the compiler find the types of public functions.
- **Add it:** `written_return_type()`, from `dream_quality/rules/code`

### A public function with no return type <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/written_return_type.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: a public function that writes no return type.
pub fn get_total(price: Int, count: Int) {
  price * count
}

/// Passes: the public function writes its return type.
pub fn get_tax(price: Int) -> Int {
  get_share(price) / 5
}

/// Passes: a private function can leave the type out.
fn get_share(price: Int) {
  price / 2
}
```

### The report for the return type <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/written_return_type.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Functions.WrittenReturnType, 1 error
src/written_return_type.gleam:2:1: [Functions.WrittenReturnType] the public function get_total writes no return type: write -> and the type after its parameters

1 problem.
```

The rule checks only public functions. A private function can leave the type out. To find the type to write, run `gleam build` and read the type in the editor, or write a type that is wrong and read the compiler error, which names the correct type.

## Naming.NoPropertyWithoutGet

- **Turn it on when** your team starts the name of each function that reads a value with `get_`.
- **Leave it off when** your team names a field reader after the field alone.
- **Add it:** `no_property_without_get()`, from `dream_quality/rules/names`

### A field reader and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_property_without_get.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub type Cookie {
  Cookie(name: String, value: String)
}

/// Flagged: the name has no verb.
pub fn cookie_name(cookie: Cookie) -> String {
  cookie.name
}

/// Passes: the name starts with get_.
pub fn get_cookie_value(cookie: Cookie) -> String {
  cookie.value
}
```

### The report for the field reader <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_property_without_get.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.NoPropertyWithoutGet, 1 error
src/no_property_without_get.gleam:6:1: [Naming.NoPropertyWithoutGet] cookie_name only reads the field name of a Cookie: name it get_cookie_name

1 problem.
```

The rule checks public functions in `src`. The function must have one parameter of a type `T`, and its whole body must read one field `f` of it. The name must be `t_f`, with the words of `T` in snake case. Any other name is a question for the review, not for this rule.

## Naming.BannedWords

- **Turn it on when** your team agrees on full words, and bans the short forms.
- **Leave it off when** the short forms are the words of your field, as `id`.
- **Add it:** `banned_words(words: ["ctx", "req"])`, from `dream_quality/rules/names`

### A short word and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/banned_words.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: `req` is a short form.
pub fn read_req(body: String) -> String {
  body
}

/// Passes: the word is written in full.
pub fn read_request(body: String) -> String {
  body
}
```

### The report for the short word <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/banned_words.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.BannedWords, 1 error
src/banned_words.gleam:2:1: [Naming.BannedWords] the name read_req has the word req, which your standards ban: rename it

1 problem.
```

The rule splits each name into words at `_` and at each capital letter, so `req_body` and `ReqBody` both have the word `req`. The capitals of an acronym are one word. It checks each name that the code gives: functions, parameters, labels, variables, constants, types, constructors, fields, type parameters and import aliases. A name that the code only uses, from another module, gets no report.

## Naming.BannedFirstWords

- **Turn it on when** your team bans a verb that says nothing about the job, as `process_`.
- **Leave it off when** the word names a real job in your field, as `process` for an operating system.
- **Add it:** `banned_first_words(words: ["handle", "process"])`, from `dream_quality/rules/names`

### A vague first word and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/banned_first_words.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: process says nothing about the job.
pub fn process_order(id: Int) -> Int {
  id
}

/// Passes: the verb names the job.
pub fn cancel_order(id: Int) -> Int {
  id
}
```

### The report for the first word <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/banned_first_words.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.BannedFirstWords, 1 error
src/banned_first_words.gleam:2:1: [Naming.BannedFirstWords] process_order starts with process, which your standards ban as a first word: start it with a verb that names the job

1 problem.
```

A name of one word, as `process`, gets no report, because it can be a noun. Only the first word counts, and only the whole word.

## Naming.NoGetFromStorage

- **Turn it on when** your team keeps `get_` for a value in memory, and uses another verb for storage.
- **Leave it off when** your team uses `get_` for all reads.
- **Add it:** `no_get_from_storage(storage: ["simplifile"])`, from `dream_quality/rules/names`

### A get_ function that reads a file, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_get_from_storage.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import simplifile

/// Flagged: the name hides that it reads a file.
pub fn get_config(path: String) -> Result(String, simplifile.FileError) {
  simplifile.read(path)
}

/// Passes: the verb says that it reads storage.
pub fn load_config(path: String) -> Result(String, simplifile.FileError) {
  simplifile.read(path)
}
```

### The report for the read <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_get_from_storage.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.NoGetFromStorage, 1 error
src/no_get_from_storage.gleam:4:1: [Naming.NoGetFromStorage] get_config calls simplifile.read, which is on your list of storage: start the name with the verb that your standards give for storage

1 problem.
```

An entry is one function, as `simplifile.read`, or a whole module, as `simplifile`. The rule looks at the calls in the body of the function itself, not in the functions that it calls.

## Naming.MaxNameWords

- **Turn it on when** your team wants short names, and lets the module and the type say the rest.
- **Leave it off when** your field needs long names to be exact.
- **Add it:** `max_name_words(max_words: 3)`, from `dream_quality/rules/names`

### A long name and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/max_name_words.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged with `max_name_words(max_words: 3)`: the name has 4 words.
pub fn get_order_total_price(price: Int) -> Int {
  price
}

/// Passes: the module already says order.
pub fn get_total(price: Int) -> Int {
  price
}
```

### The report for the long name <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/max_name_words.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.MaxNameWords, 1 error
src/max_name_words.gleam:2:1: [Naming.MaxNameWords] get_order_total_price has 4 words, the most is 3: leave out what the context already says

1 problem.
```

The rule splits names into words as `Naming.BannedWords` does, and checks the same names.

Your team picks the number.

## Naming.ListedVerb

- **Turn it on when** your team has a table of verbs, and each function starts with one of them or is named as the value that it gives.
- **Leave it off when** your team has no fixed list of verbs.
- **Add it:** `listed_verb(verbs: ["create_*", "get_*", "set_*", "*_to_*"], named_types: ["Rule"])`, from `dream_quality/rules/names`

### A name with no verb <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/listed_verb.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub type IntSetting {
  IntSetting(value: Int)
}

/// Flagged: no verb, and it can fail.
pub fn user_decoder(id: Int) -> Result(Int, Nil) {
  Ok(id)
}

/// Flagged: no verb, and the name does not say which thing it gives.
pub fn strict_depth(value: Int) -> IntSetting {
  IntSetting(value:)
}

/// Passes: the name ends with the last word of its type.
pub fn max_depth_setting(value: Int) -> IntSetting {
  IntSetting(value:)
}

/// Passes: the verb names the job.
pub fn get_depth(setting: IntSetting) -> Int {
  setting.value
}
```

### The report for the names <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/listed_verb.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Naming.ListedVerb, 2 errors
src/listed_verb.gleam:6:1: [Naming.ListedVerb] user_decoder has no verb of your table, and it gives a Result, not one value: start the name with the verb of its job
src/listed_verb.gleam:11:1: [Naming.ListedVerb] strict_depth has no verb of your table, and does not end with the last word of its type IntSetting: start the name with the verb of its job, or end it with that word

2 problems.
```

Each entry of `verbs` is a pattern of the whole name: `*` stands for any text, so `create_*` matches `create_user` and `*_to_*` matches `status_to_code`. The tool has no verbs of its own. A function with no listed verb is named as its value when it gives one type that is not a `Result`, an `Option` or a `List`, its name ends with the last word of that type (`max_depth_setting` for `IntSetting`), and no function of the package gives the same type with a verb. The one exception is the general maker of the type: a verb of `verbs` that ends with `*`, followed by the name of the type in snake case, such as `create_rule` for `Rule`. A function whose first parameter has the type that it gives, such as `set_why(rule, text)`, gives a value back changed and makes none, so it does not count either. A type on `named_types` holds its own name, as a rule `NoNestedCase` made by `no_nested_case`, so its functions need not end with its last word.

The rule reports a name only when it is sure. It leaves to a reader `main`, a name of one word, a function with no parameter, a function with no written return type, and a type alias, a type of another package, a type imported under another name or a type variable. It checks each function of the modules under `src`, public and private, and reads no test, so its input is always `AllFiles`.

## Docs.ModuleDoc

- **Turn it on when** each module of your package is for other people to read.
- **Leave it off when** the package is an app that nobody imports.
- **Add it:** `module_doc()`, from `dream_quality/rules/docs`

### A module with no module comment <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/module_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Gets the total of a cart.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}
```

### The report for the module <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/module_doc.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.ModuleDoc, 1 error
src/module_doc.gleam:1:1: [Docs.ModuleDoc] this module has no //// comment: add one that says what the module is for

1 problem.
```

The report is on line 1. Add a `////` comment that says what the module is for. The rule checks each module in `src`, also a hidden one under `internal/`.

## Docs.FunctionDoc

- **Turn it on when** other people use your functions from the docs.
- **Leave it off when** the package is an app that nobody imports.
- **Add it:** `function_doc()`, from `dream_quality/rules/docs`

### A function with no doc comment <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/function_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The prices of a cart.

/// Gets the total of a cart.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}

// Flagged: a plain comment is not a doc comment.
pub fn get_count(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [_, ..rest] -> 1 + get_count(rest)
  }
}
```

### The report for the function <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/function_doc.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.FunctionDoc, 1 error
src/function_doc.gleam:12:1: [Docs.FunctionDoc] the public function get_count has no doc comment: add one that says what it does and what it returns

1 problem.
```

A doc comment is the `///` lines before the function, after the definition before it. A `//` comment does not count. The rule skips private functions, functions with `@internal`, and the modules under `<package>/internal/`, which Gleam hides from users. A function with a definition for each `@target` has one place in the docs, so one doc comment for its name is enough. With none, the rule reports the first definition.

## Docs.TypeDoc

- **Turn it on when** other people use your types from the docs.
- **Leave it off when** the package is an app that nobody imports.
- **Add it:** `type_doc()`, from `dream_quality/rules/docs`

### A type with no doc comment <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/type_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The carts of a shop.

/// A cart and its prices.
pub type Cart {
  /// A cart that is not paid yet.
  Cart(prices: List(Int))
}

pub type Price =
  Int
```

### The report for the type <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/type_doc.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.TypeDoc, 1 error
src/type_doc.gleam:9:1: [Docs.TypeDoc] the public type Price has no doc comment: add one that says what it holds

1 problem.
```

The rule checks custom types, opaque types and type aliases. It skips private types, types with `@internal`, and the modules under `<package>/internal/`.

## Docs.ConstructorDoc

- **Turn it on when** your users build and match your types, and need to know when each constructor applies.
- **Leave it off when** the names of the constructors say all that a user needs.
- **Add it:** `constructor_doc()`, from `dream_quality/rules/docs`

### A constructor with no doc comment <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/constructor_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The states of an order.

/// Where an order is.
pub type State {
  /// The shop has the order, and nobody paid yet.
  Open
  Paid(on: String)
}
```

### The report for the constructor <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/constructor_doc.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.ConstructorDoc, 1 error
src/constructor_doc.gleam:4:1: [Docs.ConstructorDoc] the constructor Paid has no doc comment: add one that says when it is used

1 problem.
```

A doc comment on a field is inside the constructor, so it does not count for the constructor. The rule skips an opaque type, because nobody outside the module sees its constructors. It also skips a type with `@internal`, which is not in the docs.

## Docs.ConstantDoc

- **Turn it on when** other people use your constants from the docs.
- **Leave it off when** the package is an app that nobody imports.
- **Add it:** `constant_doc()`, from `dream_quality/rules/docs`

### A constant with no doc comment <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/constant_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The taxes of a shop.

/// The tax on food, in percent.
pub const food_tax = 7

pub const book_tax = 5
```

### The report for the constant <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/constant_doc.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.ConstantDoc, 1 error
src/constant_doc.gleam:6:1: [Docs.ConstantDoc] the public constant book_tax has no doc comment: add one that says what it is

1 problem.
```

The rule skips private constants, constants with `@internal`, and the modules under `<package>/internal/`. One doc comment for the name of a constant with a definition for each `@target` is enough.

## Docs.FunctionExample

- **Turn it on when** your team shows each function at work in its docs, with a block of Gleam code.
- **Leave it off when** your docs explain the functions in words, and the tests show the use.
- **Add it:** `function_example()`, from `dream_quality/rules/docs`

### A doc comment with no example <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/function_example.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The prices of a cart.

/// Gets the total of a cart. The comment has no Gleam block.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}
```

### The report for the example <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/function_example.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.FunctionExample, 1 error
src/function_example.gleam:4:1: [Docs.FunctionExample] the doc comment of get_total has no Gleam example: add one with its imports

1 problem.
```

The doc comment passes when it holds a line that starts a Gleam block, with three backticks and the word `gleam`. A function with no doc comment also has no example, so this rule reports it too. A block of another language does not count. The rule skips functions with `@internal`, which are not in the docs. One example for the name of a function with a definition for each `@target` is enough.

## Docs.FenceLanguage

- **Turn it on when** your docs must say what each code block is, so that a reader and a highlighter know it.
- **Leave it off when** your docs have blocks of plain text with no language on purpose.
- **Add it:** `fence_language()`, from `dream_quality/rules/docs`

### The rules of the docs of a shop <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/docs.{
  fence_language, guide_contents, guide_example, link_target, link_text,
  readme_extra_section, readme_missing_section, readme_section_order,
  release_note_missing_section,
}
import dream_quality/rules/modules.{necessary_files}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The sections of the README of each package of the shop, in order.
const readme = ["What is *?", "Features", "Installation", "License"]

/// The standards of the docs of a shop.
pub fn get_docs_standards() -> Standards {
  create_standards()
  |> add_rule(
    necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
  )
  |> add_rule(readme_missing_section(readme))
  |> add_rule(readme_extra_section(readme))
  |> add_rule(readme_section_order(readme))
  |> add_rule(
    release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
  )
  |> add_rule(fence_language())
  |> add_rule(link_text(["click here", "here", "read more"]))
  |> add_rule(link_target())
  |> add_rule(guide_example(["docs/guides/*.md"]))
  |> add_rule(guide_contents(["docs/guides/*.md"]))
}
```

### A README with five problems <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shop_readme.md"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```markdown
# Shop

## What is Shop?

Shop keeps the cart of a web store. For the cart, [click here](docs/guides/cart.md).

## Installation

Run `gleam add shop` in your project.

## Features

## Roadmap
```

### The report for the docs <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/docs.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Docs.GuideContents, 1 error
docs/guides/checkout.md: [Docs.GuideContents] this guide has no link to one of its own headings: add a list of contents with links to its sections

Docs.GuideExample, 1 error
docs/guides/returns.md: [Docs.GuideExample] this guide has no gleam code fence: show the code of the task in a gleam block

Docs.LinkTarget, 1 error
README.md:5:1: [Docs.LinkTarget] docs/guides/cart.md is not a file of the package: correct the link, or add the file

Docs.LinkText, 1 error
README.md:5:1: [Docs.LinkText] the text of this link is "click here", which does not name its target: write words that describe the target

Docs.ReadmeExtraSection, 1 error
README.md:13:1: [Docs.ReadmeExtraSection] ## Roadmap is not a section of the list: make it a ### group of a section of the list, or remove it

Docs.ReadmeMissingSection, 1 error
README.md: [Docs.ReadmeMissingSection] no ## heading is "License": add the section

Docs.ReadmeSectionOrder, 1 error
README.md:7:1: [Docs.ReadmeSectionOrder] ## Installation comes before ## Features, which the list puts first: move it after ## Features

Docs.ReleaseNoteMissingSection, 1 error
releases/release-1.0.0.md: [Docs.ReleaseNoteMissingSection] no ## heading is "Upgrading": add the section

Files.NecessaryFiles, 2 errors
CHANGELOG.md: [Files.NecessaryFiles] CHANGELOG.md is not in the package: add it
LICENSE: [Files.NecessaryFiles] LICENSE is not in the package: add it

Fixes: 1 problem with a safe fix: run fix.
10 problems.
```

The package of the example also has `releases/release-1.0.0.md` with the sections Key Highlights and What's New, a guide `docs/guides/checkout.md` with one `gleam` block and no list of contents, a guide `docs/guides/returns.md` with a list of contents and no `gleam` block, and no `LICENSE` or `CHANGELOG.md`.

The README of the example has no code fence, so this rule gives it no report. In a fence that starts with three backticks and nothing after them, the rule reports the line of the fence. The rule reads each Markdown file of the package, with the paths `**/*.md`. A fence inside a longer fence is code of the outer fence, so it needs no language. The rule also reads a fence inside a list item or a quote, as CommonMark does. Leave out a file with `set_exclude`.

## Docs.ReadmeMissingSection

- **Turn it on when** each README of your team has the same sections, so that a reader finds the same thing in the same place.
- **Leave it off when** your READMEs have the sections that each package needs.
- **Add it:** `readme_missing_section(sections)`, from `dream_quality/rules/docs`

The rule reads `README.md` at the root. It looks only at headings of level 2, with `##` or underlined with `---`, so a `###` group with the same name is not the section. A section is a heading at the top level of the document: a heading inside a list item or a quote belongs to that item, so it does not make a missing section present. The four section rules all read sections in this way. It compares the text that a reader sees: a badge, an HTML tag, emphasis, backticks and the target of a link do not count. A `*` in a name stands for any text: `What is *?` matches `## What is Shop?`. A missing section has no line, so the report names the file only. The example of `Docs.FenceLanguage` shows the report.

## Docs.ReadmeExtraSection

- **Turn it on when** each README has only the sections of your list.
- **Leave it off when** a package can add a section of its own.
- **Add it:** `readme_extra_section(sections)`, from `dream_quality/rules/docs`

The rule reports each `##` heading of `README.md` that matches no name of the list. A `###` heading is not a section, so a group under Features gets no report. A heading inside a list item or a quote is not a section, so it gets no report. The example of `Docs.FenceLanguage` shows the report.

## Docs.ReadmeSectionOrder

- **Turn it on when** the sections of each README must come in the order of your list.
- **Leave it off when** only the names of the sections matter.
- **Add it:** `readme_section_order(sections)`, from `dream_quality/rules/docs`

The rule looks only at the `##` headings that are on the list. It reports a heading when a heading after it comes first in the list, once for each heading. A section that is missing, or that is not on the list, is the job of the two rules before. The example of `Docs.FenceLanguage` shows the report.

The rule has a safe fix. `fix` puts the listed sections in the order of the list. A section is its `##` heading and each line up to the next `##` heading at the top of the document, so its code and its `###` groups move with it. One blank line goes between two sections. A section that the list does not name stays in its place, and the listed sections take the places that listed sections had. Two sections that one name matches keep their order.

## Docs.ReleaseNoteMissingSection

- **Turn it on when** each release note of your team has the same sections.
- **Leave it off when** your release notes have no fixed shape.
- **Add it:** `release_note_missing_section(sections)`, from `dream_quality/rules/docs`

The rule reads each Markdown file in `releases/`. Give only the sections that each note must have: a section that a note can leave out, such as Bug Fixes, is not on the list. When `releases/` holds no Markdown file, the run stops with exit code 2 and says so. The example of `Docs.FenceLanguage` shows the report.

## Docs.LinkText

- **Turn it on when** each link of your docs must say where it goes, for a reader who scans the links or uses a screen reader.
- **Leave it off when** your docs have no list of such texts.
- **Add it:** `link_text(texts)`, from `dream_quality/rules/docs`

The rule reports a link whose whole text is on the list, in any case. A text that only holds a word of the list, such as `click here for the guide`, gets no report. The text of an image is not a link text. The example of `Docs.FenceLanguage` shows the report.

## Docs.LinkTarget

- **Turn it on when** your docs link to files of the package, such as guides and images.
- **Leave it off when** a tool makes the files of your links after the run.
- **Add it:** `link_target()`, from `dream_quality/rules/docs`

The rule reads each relative link and image of each Markdown file, from the folder of the file. A link to a folder needs a file in the folder. The part after `#` or `?` does not count. These targets get no report, because the rule cannot know if they exist: a web address, a `mailto:` address, a heading of the same file, an `.html` page that HexDocs makes, a target with `%`, a target that starts with `/`, and a target above the root. The rule reads the links of paragraphs and headings, also in list items and quotes, with reference links and links over two lines. It reads no link in code, in indented code, in an HTML block or in an HTML comment, and it does not check the target of an HTML link. The example of `Docs.FenceLanguage` shows the report.

## Docs.GuideExample

- **Turn it on when** each guide of your docs shows how to do a task in code.
- **Leave it off when** some guides explain ideas and have no code.
- **Add it:** `guide_example(paths)`, from `dream_quality/rules/docs`

Give the paths of the guides, such as `docs/guides/*.md`. The rule reports a guide with no code fence whose language is `gleam`, in any case. Options after a comma do not count, so `gleam,ignore` is a Gleam block. A fence in a list item or a quote counts. A `gleam` fence inside a longer fence is code of the outer fence, so it does not count. The example of `Docs.FenceLanguage` has a guide with a `gleam` block, so this rule gives it no report.

## Docs.GuideContents

- **Turn it on when** each guide must let a reader go to its sections, with a list of contents.
- **Leave it off when** your guides are short.
- **Add it:** `guide_contents(paths)`, from `dream_quality/rules/docs`

Give the paths of the guides. The rule reports a guide with no link that starts with `#`. A reference link, a link over two lines and an HTML link such as `<a href="#install">` count. It does not check that the link names a heading that exists, because the rules that make the name of a heading differ between hosts. A link to a heading of another file does not count. The example of `Docs.FenceLanguage` shows the report.

The rule has a safe fix. `fix` writes `## Contents` before the first `##` section, with a link to each `##` section. The links use the anchors that GitHub makes, so on a host that makes other anchors, such as HexDocs for `What's New`, a link can miss its heading. When the guide has a `## Contents` heading with no link under it, the list takes the place of the text under it. There is no fix when the guide has no `##` section, or when the text under its `## Contents` heading holds code, HTML, a comment or a link definition.

## Files.NecessaryFiles

- **Turn it on when** each package of your team must have some files, such as a `LICENSE` and a `CHANGELOG.md`.
- **Leave it off when** your packages have no fixed files.
- **Add it:** `necessary_files(paths)`, from `dream_quality/rules/modules`

A path that ends with `/` is a folder, which must hold a file. A path with `*` is a pattern, which must match a file. The rule reads no file: it gets the paths of the package. A missing file has no line, so the report names its path only. The run reports it only when the run covers that path, so a run on `src` alone does not report a missing `LICENSE`. To allow a missing file, give an exception in the standards with `add_exception`. The example of `Docs.FenceLanguage` shows the report.

## Modules.PartOrder

- **Turn it on when** your team wants each file in the same order, so that a reader finds the public functions in one place.
- **Leave it off when** your team keeps each private function next to the public function that uses it.
- **Add it:** `part_order(order: [Imports, Types, PublicFunctions, PrivateFunctions])`, from `dream_quality/rules/modules`

### A part out of order, and the fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/part_order.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int

/// Flagged: a type after a function.
pub fn format_total(cart: Cart) -> String {
  int.to_string(cart.total)
}

pub type Cart {
  Cart(total: Int)
}
```

### The report for the order <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/part_order.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Modules.PartOrder, 1 error
src/part_order.gleam:8:1: [Modules.PartOrder] this is a type, and it comes after a public function at line 4: move it up, to the other parts of its kind

Fixes: 1 problem with a safe fix: run fix.
1 problem.
```

The parts are `Imports`, `Types` (custom types and type aliases), `Constants`, `PublicFunctions` and `PrivateFunctions`. A part that is not on the list can be anywhere, and so can a function with `@internal`: it is public, but not in the docs, and the order does not say where it goes. The rule reports each definition that comes after a part that the list puts later.

**The fix.** The command `fix` moves each definition to the place of its part, with the comments and the attributes right above it. Definitions of one part keep their order. A function with `@internal` goes with the definition after it. The rule gives no fix when other text is between two definitions, such as a section line or a comment with a blank line under it, because that text belongs to no single definition. It also gives no fix when two definitions share a line. See [Fix problems](guides/configuration.md#fix-problems).

## Modules.NoModuleAndFolder

- **Turn it on when** your team wants one place for each subject, so that a reader knows where to look.
- **Leave it off when** your package splits a big module into a module and a folder on purpose.
- **Add it:** `no_module_and_folder()`, from `dream_quality/rules/modules`

### A module and a folder with the same name: `src/shop/http.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_module_and_folder.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: there is also a folder shop/http/.
pub fn send(body: String) -> String {
  body
}
```

### A module and a folder with the same name: `src/shop/http/client.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_module_and_folder_client.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// The client of shop/http.
pub fn create(host: String) -> String {
  host
}
```

### The report for the module and the folder <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_module_and_folder.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Modules.NoModuleAndFolder, 1 error
src/shop/http.gleam:1:1: [Modules.NoModuleAndFolder] shop/http is a public module, and shop/http/ is a folder of public modules: give the module or the folder another name

1 problem.
```

The rule reads all modules of `src` at one time, so its input is always all files. The main module of the package, as `shop` with the folder `shop/`, gets no report. A folder that holds only modules under `internal/` gets no report.

## Modules.InternalFolders

- **Turn it on when** your team splits hidden code by its job, as `internal/codec/`.
- **Leave it off when** your package has a few hidden modules, and a folder for each adds nothing.
- **Add it:** `internal_folders()`, from `dream_quality/rules/modules`

### A hidden module with no folder of its job <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/internal_folders.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: move it to shop/internal/<job>/codec.
pub fn encode(price: Int) -> Int {
  price
}
```

### The report for the hidden module <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/internal_folders.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Modules.InternalFolders, 1 error
src/shop/internal/codec.gleam:1:1: [Modules.InternalFolders] shop/internal/codec is directly in internal/: move it into the folder of its job, as shop/internal/<job>/codec

1 problem.
```

Only the `internal` folder of the package counts, as in `shop/internal/codec`. A folder named `internal` deeper in the package gets no report.

## Imports.NoNeedlessQualification

- **Turn it on when** your team imports names unqualified, and qualifies a name only on a clash.
- **Leave it off when** your team writes the module name on purpose, so that each call says where it comes from.
- **Add it:** `no_needless_qualification()`, from `dream_quality/rules/modules`

### A needless module name and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_needless_qualification.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/dict.{type Dict}
import gleam/list

/// Flagged: nothing else in the file is named map.
pub fn double(items: List(Int)) -> List(Int) {
  list.map(items, twice)
}

/// Passes: dict.filter and list.filter clash, so both keep the module name.
pub fn keep_big(
  items: List(Int),
  table: Dict(Int, Int),
) -> #(List(Int), Dict(Int, Int)) {
  #(list.filter(items, is_big), dict.filter(table, is_big_entry))
}

fn twice(item: Int) -> Int {
  item * 2
}

fn is_big(item: Int) -> Bool {
  item > 10
}

fn is_big_entry(key: Int, value: Int) -> Bool {
  key + value > 10
}
```

### The report for the module name <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_needless_qualification.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.NoNeedlessQualification, 1 error
src/no_needless_qualification.gleam:6:3: [Imports.NoNeedlessQualification] list.map clashes with no other name: add map to the import of gleam/list, and write map

Fixes: 1 problem with a safe fix: run fix.
1 problem.
```

These names clash: each name that the file gives anywhere (a function, a constant, a type, a constructor, a field, a label, a parameter, a variable), each name that an import gives, each module name, the names that Gleam always has, as `Ok` and `Int`, and the same name through another module. The rule takes no risk: a field with the same name also counts as a clash. When a name of the file, such as a variable `list`, hides a module name, `list.size` can be a field of the variable, so the rule skips that module.

**The fix.** The command `fix` writes the name without its module, and adds the name to the import: `type Option` for a type, and `Some` or `map` for a value. When the fixes remove each use of a name that the import gives with `as`, the fix also removes the `as` part, because Gleam warns about a name that is not used. When another import ends with the same name, as `gleam/list` and `shop/list` do, it writes `as _` in its place. It gives no fix when the import already holds the name under another name, as in `{length as count}`, or when the text of the import holds a comment, because a fix could move the comment. See [Fix problems](guides/configuration.md#fix-problems).

## Imports.ForbiddenImports

- **Turn it on when** your team keeps some modules away from some code, as hidden modules away from the tests.
- **Leave it off when** each module can use each other module.
- **Add it:** `forbidden_imports(modules: ["*/internal/**"]) |> set_include(["test/**"])`, from `dream_quality/rules/modules`

### A test that imports hidden code <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/forbidden_imports.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import shop/cart
import shop/internal/codec/price

/// Flagged: the test reaches past the public API.
pub fn adds_tax_test() -> Bool {
  cart.get_total([price.decode(100)]) == 120
}
```

### The report for the import <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/forbidden_imports.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Imports.ForbiddenImports, 1 error
test/shop/cart_test.gleam:2:1: [Imports.ForbiddenImports] this file imports shop/internal/codec/price, which your standards forbid here: use a module that it may import

1 problem.
```

In a pattern, `*` stands for one part of the name and `**` for any number of parts, also none. So `*/internal/**` matches `shop/internal` and `shop/internal/codec/price`. Give the rule an include to say which files it checks. The example is in a text file, because its modules do not exist.

## Tests.ArrangeActAssert

- **Turn it on when** your team writes each test as sections, such as Arrange, Act and Assert, and wants a reader to see at once what a test sets up, what it runs and what it checks.
- **Leave it off when** your team does not mark the sections of a test.
- **Add it:** `arrange_act_assert(functions: ["dream_test/unit.it"], sections: ["Arrange", "Act", "Assert"]) |> set_optional_sections(["Arrange"])`, from `dream_quality/rules/tests`

### A test in one pipe and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/arrange_act_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/unit.{it}
import gleam/list

/// Flagged: the sum and its assertion are one pipe, under no line.
pub fn adds_in_one_pipe() {
  it("adds the prices", fn() {
    list.fold([1, 2], 0, add)
    |> should
    |> be_equal(3)
    |> or_fail_with("Expected 3")
  })
}

/// Passes: the sum has a name, and each line has a statement under it.
pub fn adds_with_a_name() {
  it("adds the prices", fn() {
    // Arrange
    let prices = [1, 2]

    // Act
    let total = list.fold(prices, 0, add)

    // Assert
    total
    |> should
    |> be_equal(3)
    |> or_fail_with("Expected 3")
  })
}

fn add(total: Int, price: Int) -> Int {
  total + price
}
```

### The report for the test in one pipe <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/arrange_act_assert.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Tests.ArrangeActAssert, 1 error
test/arrange_act_assert_test.gleam:7:25: [Tests.ArrangeActAssert] this test has no lines `// Act` and `// Assert`: put `// Arrange` (when the test has it), `// Act` and `// Assert` each on a line of its own between the statements of the test, in that order; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name

1 problem.
```

`functions` are the functions that make a test. The rule reads the function that a call of one gets as `run:`, or as its second argument: an anonymous function, or a function of the same module by its name. A function of another module is not read. `sections` are the words of the lines, in order. A line is a comment of its own, `// Act`, directly between the statements of the test: a line inside a block, a pipe or a text does not count. Text may follow the word after a space or a colon, as `// Arrange: a full cart`. The words are compared exactly, so `// act` and `// Arrange, Act` do not count.

The rule reports the first of these problems: a line two times, a required line missing, the lines out of order, and a line with no statement under it. `set_optional_sections` makes a word optional, as `Arrange` for a test with nothing to set up.

The call that a test checks and its assertion are not one pipe. The assertion checks a value, so a reader must see where the value came from and what is tested: `let total = list.fold(prices, 0, add)` under `// Act` names the value, and `// Assert` checks that name. When a team wants one pipe, `set_joined_sections(["Act", "Assert"])` lets the neighbouring sections share the line `// Act and Assert`, or `// Arrange, Act and Assert` for three words. A test has either the joined line or the lines apart, never both. The Dream standards leave `joined_sections` empty.

## Tests.NoLostAssertion

- **Turn it on when** your test package gives the result of an assertion as a value, so that a lost result can never fail.
- **Leave it off when** your assertions crash on failure, so a result is never lost.
- **Add it:** `no_lost_assertion(assertions: ["dream_test/matchers.or_fail_with"])`, from `dream_quality/rules/tests`

### A lost assertion <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_lost_assertion.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/types.{type AssertionResult}

/// Flagged: the first result is thrown away, so it can never fail.
pub fn adds() -> Result(AssertionResult, String) {
  1 + 1
  |> should
  |> be_equal(2)
  |> or_fail_with("Expected 2")
  2 + 2
  |> should
  |> be_equal(4)
  |> or_fail_with("Expected 4")
}
```

### The report for the lost assertion <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_lost_assertion.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Tests.NoLostAssertion, 1 error
test/no_lost_assertion_test.gleam:6:3: [Tests.NoLostAssertion] the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own

1 problem.
```

An assertion is lost when a line follows it in the same block, or when `let _` takes it. Gleam warns about the first form when the result is a `Result`, so the example is in a text file. It does not warn about `let _`, or when a team does not read the warnings. The rule finds the function of the list through the module name, an alias, an imported name, and a step of a pipe. An assertion that a `let` keeps with a name gets no report.

## Tests.NoComparedBool

- **Turn it on when** your team wants a failed test to show both values.
- **Leave it off when** your test package has no matchers that compare values.
- **Add it:** `no_compared_bool(matchers: ["dream_test/matchers.be_true"], steps: ["dream_test/matchers.should"])`, from `dream_quality/rules/tests`

### A compared Bool and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_compared_bool.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_test/matchers.{be_equal, be_true, or_fail_with, should}
import dream_test/types.{type AssertionResult}

/// Flagged: on failure, the test shows only False.
pub fn adds() -> Result(AssertionResult, String) {
  { 1 + 1 == 2 }
  |> should
  |> be_true
  |> or_fail_with("Expected 2")
}

/// Passes: on failure, the test shows the value.
pub fn adds_with_values() -> Result(AssertionResult, String) {
  1 + 1
  |> should
  |> be_equal(2)
  |> or_fail_with("Expected 2")
}
```

### The report for the compared Bool <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_compared_bool.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Tests.NoComparedBool, 1 error
test/no_compared_bool_test.gleam:6:3: [Tests.NoComparedBool] be_true gets a comparison, so a failure shows only True or False: give the values to a matcher that compares them, and that shows both

1 problem.
```

`matchers` are the matchers of `Bool`. `steps` are the functions that pass the value on to the matcher. The rule follows the pipe back through the steps, and reports a comparison at its start: `==`, `!=`, `<`, `>`, `<=` or `>=`, alone or joined with `&&` or `||`. A function that gives a `Bool` gets no report, because the test has no other values to show.

## Tests.OneMatcherPerFile

- **Turn it on when** your team keeps each custom matcher in a file of its own, so that other tests find it.
- **Leave it off when** your team keeps related matchers together.
- **Add it:** `one_matcher_per_file(type_name: "dream_test/types.MatchResult")`, from `dream_quality/rules/tests`

### Two matchers in one file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/one_matcher_per_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}

/// The first item of a list.
pub fn extract_first(result: MatchResult(List(Int))) -> MatchResult(Int) {
  case result {
    MatchOk([first, ..]) -> MatchOk(first)
    MatchOk([]) -> MatchOk(0)
    MatchFailed(failure) -> MatchFailed(failure)
  }
}

/// Flagged: a second matcher in the file.
pub fn extract_second(result: MatchResult(List(Int))) -> MatchResult(Int) {
  case result {
    MatchOk([_, second, ..]) -> MatchOk(second)
    MatchOk(_) -> MatchOk(0)
    MatchFailed(failure) -> MatchFailed(failure)
  }
}
```

### The report for the second matcher <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/one_matcher_per_file.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Tests.OneMatcherPerFile, 1 error
test/matchers/first.gleam:13:1: [Tests.OneMatcherPerFile] this file has the matcher extract_first at line 4 already: move extract_second into a file of its own

1 problem.
```

A matcher is a public function that takes the type and returns it. The rule finds the type through its module, so a type with the same name from another module does not count. It reports each matcher after the first one.

## Tests.TestFileForModule

- **Turn it on when** your team tests each module in a file of the same name, so that a reader finds the tests.
- **Leave it off when** your team groups tests by behavior, not by module.
- **Add it:** `test_file_for_module()`, from `dream_quality/rules/tests`

### A module with no test file: `src/shop/cart.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/test_file_for_module.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: no file test/shop/cart_test.gleam.
pub fn get_total(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + get_total(rest)
  }
}
```

### A module with no test file: `test/shop/price_test.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/test_file_for_module_price_test.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub fn main() -> Nil {
  Nil
}
```

### The report for the module <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/test_file_for_module.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Tests.TestFileForModule, 1 error
src/shop/cart.gleam:1:1: [Tests.TestFileForModule] this module has a public function, and no test file test/shop/cart_test.gleam: add the tests of the module there

1 problem.
```

The rule reads all files at one time, so its input is always all files, and the paths of the run must hold the tests. A module under `<package>/internal/` is hidden, and a module with only types or constants has nothing to call, so they need no test file. A Gleam file in no `src` folder, as a file kept out of the build on purpose, is no module, so it needs no test file. A function with `@internal` is not in the docs, so it does not count as a public function.

## Tests.NoHiddenCode

- **Turn it on when** your tests use only the public API, the way that a user does, so that a test does not break when the inside of the code changes.
- **Leave it off when** your tests reach into the code on purpose.
- **Add it:** `no_hidden_code()`, from `dream_quality/rules/tests`

### A module with a hidden step: `src/shop/cart.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_hidden_code_cart.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// The total of the prices, for the page of the cart.
pub fn get_total(prices: List(Int)) -> Int {
  to_hidden(prices)
}

/// Each step of the total, hidden from the docs.
@internal
pub fn to_hidden(prices: List(Int)) -> Int {
  case prices {
    [] -> 0
    [price, ..rest] -> price + to_hidden(rest)
  }
}
```

### A test of the hidden step: `test/shop/cart_test.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_hidden_code.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import shop/cart

/// Flagged: to_hidden has @internal. Test get_total.
pub fn hidden_total_test() {
  cart.to_hidden([1, 2])
}
```

### The report for the test <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_hidden_code.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Tests.NoHiddenCode, 1 error
test/shop/cart_test.gleam:5:3: [Tests.NoHiddenCode] this test uses shop/cart.to_hidden, which has @internal: test it through the public API

1 problem.
```

The rule reads all modules at one time, `gleam.toml`, and the paths of the Erlang files of `src`, so its input is always all files. Its include is `test/**`. It reports an import of an item with `@internal` by its name, a use by the alias of its module, such as `cart.to_hidden`, and a constructor of a type with `@internal`, such as `cart.Hidden`, in an expression, a record update or a pattern. It also reports `@external(erlang, ..)` into a module of `src` that Gleam hides, and into an Erlang file of `src` in a place that Gleam hides. The modules that Gleam hides come from the line `internal_modules` of `gleam.toml`, or `<package>/internal` and the modules under it without the line. A pattern that the rule does not read, such as one with `?` or `[`, leaves an Erlang module with no report. A field of a value that has the name of an alias, such as `cart.items` after `let cart = ..`, gets no report. A test file that must use hidden code goes in the exclude of the rule.

## Erlang.NoAnonymousFun

- **Turn it on when** your team passes named functions in Erlang code too, as `fun name/1`, or uses a list comprehension.
- **Leave it off when** your team writes small anonymous functions in its Erlang code.
- **Add it:** `no_anonymous_fun()`, from `dream_quality/rules/erlang`

### An anonymous function in Erlang <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_anonymous_fun.erl.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```erlang
-module(shop_ffi).
-export([format_labels/1, format_totals/1]).

%% Passes: a type of a function in a spec is no function.
-spec format_labels([integer()]) -> [binary()].
format_labels(Ids) ->
    %% Passes: a reference to a named function.
    lists:map(fun format_label/1, Ids).

format_totals(Totals) ->
    %% Flagged: an anonymous function.
    lists:map(fun(Total) -> integer_to_binary(Total) end, Totals).

format_label(Id) ->
    <<"#", (integer_to_binary(Id))/binary>>.
```

### The report for the anonymous function <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_anonymous_fun.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Erlang.NoAnonymousFun, 1 error
src/shop_ffi.erl:12:15: [Erlang.NoAnonymousFun] this is an anonymous function: write a named function, and pass it with fun name/arity

1 problem.
```

The rule reads each `.erl` file of the package. It reports `fun` with `(` after it, and `fun` with a variable and `(` after it, as in `fun Loop(N) -> ... end`: a function with a name for itself is anonymous too. The report is at the column of `fun`, and its message says when the function has a name. A reference to a named function, as `fun format_label/1`, `fun lists:map/2` or `fun M:F/A`, is correct. Text in a comment, a string, a quoted atom or a character, as `$(`, is no code. The rule skips each attribute, as `-spec`, `-type` and `-record`, because a type of a function, as `fun((A) -> B)`, is there. So a macro of `-define` that holds an anonymous function gets no report. The rule also stops at the first sigil, as `~"..."`, or triple-quoted string of a file, because their text can hold any character.

## Modules.HiddenOutsideInternal

- **Turn it on when** your team keeps each hidden module under `<package>/internal/`, so that a reader sees from the path that a module is hidden.
- **Leave it off when** your team hides modules in other places with the line `internal_modules`.
- **Add it:** `no_hidden_outside_internal()`, from `dream_quality/rules/hidden_modules`

### A pattern that hides a module outside internal <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shop_hidden.toml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
name = "shop"
version = "1.0.0"

# Flagged: the second pattern hides shop/web, which is not under shop/internal/.
internal_modules = ["$PACKAGE/internal/*", "$PACKAGE/web"]
```

### The report for the pattern <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/hidden_outside_internal.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Modules.HiddenOutsideInternal, 1 error
gleam.toml:5:1: [Modules.HiddenOutsideInternal] the pattern "shop/web" of internal_modules hides shop/web, which is not under shop/internal/: move the module under shop/internal/, and remove the pattern

1 problem.
```

The rule reads `gleam.toml` and the paths of the modules in `src`. It replaces `$PACKAGE` with the name of the package. Without the line, Gleam hides `<package>/internal` and the modules under it, so a package with no line gets no report. A `*` matches only inside one name, and `**` matches any number of folders. A pattern that ends in `/**` does not match the folder itself. Gleam can match more than that, so the rule can miss a module, but each module that it names is hidden. A pattern with `?`, `[`, `{`, `\` or `!` gets no report.

## Git.CommitTitle

- **Turn it on when** your team writes each commit title in one form, so that a reader and a tool can find the kind of each change.
- **Leave it off when** your titles have no fixed form.
- **Add it:** `commit_title(create_title_form(types: ["feat", "fix"], scope: NeedsScope))`, from `dream_quality/rules/git`

### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{
  NeedsScope, branch_prefix, commit_sections, commit_title, create_template,
  create_title_form, pull_request_labels,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of the messages of a shop.
pub fn get_message_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
  |> add_rule(branch_prefix(["feature/", "fix/"], base: ["main"]))
  |> add_rule(pull_request_labels())
}
```

The message `update the cart`, with only the section `## Why`, gets this report:

### The report for a commit message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/git_rules.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.CommitSections, 1 error
commit message:1:1: [Git.CommitSections] the text has no line "## What": add the section with that heading

Git.CommitTitle, 1 error
commit message:1:1: [Git.CommitTitle] the title does not have the form type(scope): text, with a type from feat, fix, docs: write it in that form

2 problems.
```

The rule checks the form of [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/): a type, a scope in parentheses, the mark `!` right before the colon, then `: ` and a text. Each problem names the one part that is wrong. A title whose form it cannot read, as one with no colon, gets the problem of the whole form above. The scope is any text that is not blank, also with a space, a `/`, a parenthesis or `: ` in it. The rule reads commits with one parent. A merge and a fixup are their own kinds, and a title that Git writes for a revert, as `Revert "feat(cart): add it"`, gets no report.

The choices of a team are steps on the form, with the name that commitlint gives each one:

| Step | Default | Problem | commitlint |
|---|---|---|---|
| `create_title_form(types:, scope:)` | | `the type chore is not one of feat, fix` | `type-enum` |
| `scope:` `NeedsScope`, `OptionalScope`, `NoScope` | | `the title has no scope` / `the title has a scope, which your standards do not allow` | `scope-empty` |
| `set_type_case(AnyCase)` | `ExactCase` | the case of the type counts only with `ExactCase` | `type-case` |
| `set_scopes([...])` | any scope | `the scope shop is not one of cart, checkout` | `scope-enum` |
| `set_scope_patterns([...])` | any scope | `the scope DRM- does not match DRM-{digits}` | none built in |
| `set_breaking_mark(MarkForbidden)` | `MarkAllowed` | `the title has the mark !, which your standards do not allow` | `subject-exclamation-mark` |
| `set_first_letter(LowerLetter)` | `AnyLetter` | `the text after the colon starts with "K", and your standards want a lower case letter` | `subject-case`, first letter only |

With a list and patterns, a scope passes when it is on the list or matches a pattern. A pattern is plain text, `*` for any text, `{a,b}` for one of some texts, `{digits}` for one digit or more, and `{word}` for letters, digits and `-`. Write `{*}`, `{{}` and `{}}` for a literal `*`, `{` and `}`. A pattern matches the whole scope, and braces do not nest. A pattern that does not parse stops the run with exit code 2, and names its column. The first letter counts only when it has a case, so `2 totals` passes `LowerLetter`.

The length of a title and its last sign are rules of their own, `Git.TitleLength` and `Git.TitleEnd`, because they hold for each form of title.

When each repair of a title is certain, the first problem ends with the better title on a line of its own, for you to copy. The repairs are:

- the type or the scope in the case of the list, when one name of the list is the same in another case;
- the mark after the scope, and one mark in place of more;
- a space after the colon, and a scope with no spaces around it;
- the first letter in the case that `set_first_letter` asks for, when the rest of the first word is in lower case, so `Keep` becomes `keep` but `API` and `iPhone` stay.

The rule checks the better title again, and gives it only when it has no problem. An unknown type, a missing scope, a scope that only a pattern could take, a first word such as `API`, and a mark or a scope that your standards forbid each need a guess or would lose what the title says, so they get no better title. The tool never changes the message.

## Git.TitleLength

- **Turn it on when** your team keeps titles short, so that a log of one line a commit stays readable.
- **Leave it off when** the length of a title does not matter to you.
- **Add it:** `title_length(max: 50)`, from `dream_quality/rules/git`

### The title rules of a shop <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/title_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{title_end, title_length, title_pattern}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The titles of a shop that writes `[cart] Fix the total`, short, with no
/// full stop at the end.
pub fn get_title_standards() -> Standards {
  create_standards()
  |> add_rule(title_pattern(patterns: ["[{word}] {Add,Fix,Remove} *"]))
  |> add_rule(title_length(max: 50))
  |> add_rule(title_end(endings: ["."]))
}
```

The title `cart: fix the total of the cart when a coupon is gone again.` gets a problem of each of the three rules, here from the hook of a commit:

### The report of a title <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/title_rules.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.TitleEnd, 1 error
commit message:1:1: [Git.TitleEnd] the title ends with ., which your standards do not allow: remove it
  Better: cart: fix the total of the cart when a coupon is gone again

Git.TitleLength, 1 error
commit message:1:1: [Git.TitleLength] the title has 60 characters, and the most is 50: make it shorter

Git.TitlePattern, 1 error
commit message:1:1: [Git.TitlePattern] the title does not match [{word}] {Add,Fix,Remove} *: write it in that form

3 problems.
```

The rule counts characters as a reader sees them, so a letter with an accent, or an emoji of more code points, is one. It reads each form of title. A merge, a fixup and a title that Git writes for a revert get no report.

## Git.TitleEnd

- **Turn it on when** your titles end with no full stop, or with no other sign that your team bans.
- **Leave it off when** a title can end with any sign.
- **Add it:** `title_end(endings: ["."])`, from `dream_quality/rules/git`

The rule reads the title without the spaces at its end, and names the first text of the list that the title ends with, so `keep the total...` gets the problem of `.`. When the title without its endings still has text, and does not end with a colon, the problem carries it as the better title, for you to copy: `fix(cart): keep it?.` with `["?", "."]` gives `fix(cart): keep it`. A title that Git writes for a revert gets no report. The example of `Git.TitleLength` shows the rule.

## Git.TitlePattern

- **Turn it on when** your team writes titles in a form of its own, not the form of Conventional Commits.
- **Leave it off when** you use `Git.CommitTitle`, which checks that form part by part.
- **Add it:** `title_pattern(patterns: ["[{word}] *"])`, from `dream_quality/rules/git`

A title passes when it matches one pattern of the list. A pattern is plain text, `*` for any text, `{a,b}` for one of some texts, `{digits}` for one digit or more, and `{word}` for letters, digits and `-`. Write `{*}`, `{{}` and `{}}` for a literal `*`, `{` and `}`. A pattern matches the whole title, and braces do not nest. A pattern that does not parse stops the run with exit code 2, and names its column. A title that Git writes for a revert gets no report. The example of `Git.TitleLength` shows the rule.

## Git.BlankLineAfterTitle

- **Turn it on when** your commits follow Conventional Commits 1.0.0, which puts one empty line between the title and the body.
- **Leave it off when** the form of the body does not matter to you.
- **Add it:** `blank_line_after_title()`, from `dream_quality/rules/git`

### The body rules of a team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/body_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{
  FooterNeeded, blank_line_after_title, body_line_length, breaking_change_footer,
  required_footer,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// A body that starts after an empty line, with short lines, a footer
/// Refs, and the footer BREAKING CHANGE for each title with the mark !.
pub fn get_body_standards() -> Standards {
  create_standards()
  |> add_rule(blank_line_after_title())
  |> add_rule(body_line_length(max: 72))
  |> add_rule(required_footer(tokens: ["Refs"]))
  |> add_rule(breaking_change_footer(footer: FooterNeeded))
}
```

This message gets a problem of each of the four rules:

```text illustration
feat(api)!: drop the v1 routes
The v1 routes are gone, and each client of them must move to the v2 routes now.
```

### The report of a body <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/body_rules.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.BlankLineAfterTitle, 1 error
commit message:2:1: [Git.BlankLineAfterTitle] the line below the title is not empty: leave it empty

Git.BodyLineLength, 1 error
commit message:2:1: [Git.BodyLineLength] the line has 79 characters, and the most is 72: break it

Git.BreakingChangeFooter, 1 error
commit message:1:1: [Git.BreakingChangeFooter] the title has the mark ! and the message has no footer BREAKING CHANGE: write BREAKING CHANGE: and what breaks

Git.RequiredFooter, 1 error
commit message:1:1: [Git.RequiredFooter] the message has no footer Refs: write Refs: and its value in the last paragraph

4 problems.
```

A message with only a title passes. The problem is on line 2, the first line of the body.

## Git.BodyLineLength

- **Turn it on when** your team reads the log in a terminal, where long lines wrap.
- **Leave it off when** your tools wrap the body for you.
- **Add it:** `body_line_length(max: 72)`, from `dream_quality/rules/git`

The rule counts characters as a reader sees them. A line that has no space after its leading spaces, such as a link, cannot break, so it gets no report. The example of `Git.BlankLineAfterTitle` shows the rule.

## Git.RequiredFooter

- **Turn it on when** each commit names a footer that your team needs, such as `Refs` or `Signed-off-by`.
- **Leave it off when** your commits need no footer.
- **Add it:** `required_footer(tokens: ["Refs"])`, from `dream_quality/rules/git`

A footer is a line of the last paragraph of the body, as Conventional Commits 1.0.0 defines it: a token, then `: ` or ` #`, then a value. The case of the token does not matter, as item 16 of the spec says, so `refs: 12` is the footer `Refs`; `set_token_case(ExactCase)` makes it matter. When the line is there but is no footer, the problem says why, on its line: `Refs:12` has no space after the colon, a `Refs: 12` above the last paragraph is not in it, and a `Refs: 12` in a last paragraph that starts with prose needs an empty line above it. The example of `Git.BlankLineAfterTitle` shows the rule.

## Git.BreakingChangeFooter

- **Turn it on when** your team marks breaking changes, and wants the footer that tools read.
- **Leave it off when** you do not mark breaking changes.
- **Add it:** `breaking_change_footer(footer: FooterNeeded)`, from `dream_quality/rules/git`

Only `BREAKING CHANGE` and `BREAKING-CHANGE` in capitals are the footer of a breaking change, the one exception to item 16 of the spec, so a footer `breaking change: v1 is gone` gets a problem on its line. That is its only problem: the rule does not also say that the footer is missing. With `FooterNeeded`, a title with the mark `!` must also have the footer; with `FooterOptional`, the mark is enough. The example of `Git.BlankLineAfterTitle` shows the rule.

## Git.CommitSections

- **Turn it on when** each commit message of your team has the same sections, as the reason for the change.
- **Leave it off when** your commit messages have no fixed sections.
- **Add it:** `commit_sections(create_template(headings: ["## Why", "## What"]))`, from `dream_quality/rules/git`

The rule reports each line of the list that is not a line of the text of the commit. It compares whole lines, with the spaces at their end removed, so `### Why` and ` ## Why` are other lines. It reads commits with one parent, and skips a revert that Git wrote and a commit of a type that `set_free_types` frees. Whether the text under a heading is good is a question for a reader. The rule reads the text as Git keeps it. The example of `Git.CommitTitle` shows the report.

The rule takes a `Template`, which the rules `Git.CommitSectionOrder`, `Git.EmptyCommitSection` and `Git.TextBeforeSections` take too. Make one `let template` and give it to each, so the four rules read the same headings and the same free types. The example of `Git.CommitSectionOrder` shows it.

The four rules of the template read only the commits that a person writes. A merge commit, with more than one parent, is a `MergeCommit`, and the rules of `Commit` do not read it: Git writes its message, and it holds no change of its own to explain. A commit whose title Git wrote for a revert, `Revert "..."` or `Reapply "..."`, gets no report either: its text says which commit it undoes, and its reasons are in that commit. The footers at the end of a message, such as `Refs: DRM-12` or the `Signed-off-by:` that `git commit --signoff` adds, are not text of the last section, so a section with only footers below its heading is empty, and footers after its text are fine.

### Headings that start with #

The `commit-msg` hook sees the message before Git cleans it. What Git does then:

1. With `strip`, it removes each line that starts with the sign of comments: `#`, unless `core.commentChar` sets another. `strip` is the default when an editor opens, and `git config commit.cleanup strip` uses it also with `-m` and `-F`. So a heading such as `## Why` that you typed in the editor is not in the commit.
2. With `whitespace`, it keeps the headings, but it also puts its whole block of comments in the commit.
3. With `scissors`, it keeps the headings, and cuts its own comments at the scissors line. The lines of a `commit.template` above the scissors line stay in the commit, so give a template no comment lines.
4. With `git config core.commentChar ';'`, it keeps the lines that start with `#`, and removes those that start with `;`.
5. With `core.commentChar auto`, it picks the first sign of `#;@!$%^&|:` that starts no line of the message before the editor opens: `#` for a new commit, and another sign for an amend of a message with `#` headings.

When a heading of the list is a line that Git removes, the rule says so.

#### The report for a removed heading <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/commit_sections_comment.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.CommitSections, 1 error
commit message:1:1: [Git.CommitSections] the message has the line "## Why", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again

1 problem.
```

`git config commit.cleanup scissors` is the repair for each sign. `whitespace` is not, because of point 2. `hooks install` and `init` change no setting of Git: that is yours to do.

The hook knows that Git removes the line when the settings of the repository say so, and the `git commit` above the hook has no word that starts with `--cl`, as `--cleanup=verbatim` or a word in the text of `-m`. In each other case, such as `core.commentChar auto` or a system where the tool cannot read the processes, the hook says nothing about the line, and the check of the commit in the log reports the missing heading.

## Git.CommitSectionOrder

- **Turn it on when** the sections of your commits come in a fixed order.
- **Leave it off when** the order of the sections does not matter to you.
- **Add it:** `commit_section_order(template)`, from `dream_quality/rules/git`

### One template for the four rules <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{
  OptionalScope, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_section, set_free_types,
  text_before_sections,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The commit template of a shop: one list of headings that each rule of
/// the template takes, so the four rules can never disagree.
pub fn get_template_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
  let template =
    create_template(headings: ["## Why", "## What"])
    |> set_free_types(types: ["docs"], form: title)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(commit_sections(template))
  |> add_rule(commit_section_order(template))
  |> add_rule(empty_commit_section(template))
  |> add_rule(text_before_sections(template))
}
```

`fix(cart): keep` with this body gets a problem of three rules:

```text illustration
Words.
## What

## Why
- a
```

```text illustration
4: the heading "## What" comes before "## Why", and the list puts it after: move it
4: the section "## What" has no text: write it
3: the body has text before the heading "## What": move it into a section
```

`docs(readme): fix a link` gets none, because `docs` is free. The rules read the type as `commit_title` reads it with `title`, so with `set_type_case(AnyCase)` on the form, `Docs` is free too. A title that is not of the form has no type, so it needs the template.

A heading that is there two times stands at its first line. A missing heading is the claim of `Git.CommitSections`, so this rule says nothing of it.

## Git.EmptyCommitSection

- **Turn it on when** each section of your template must say something.
- **Leave it off when** a section can stay empty.
- **Add it:** `empty_commit_section(template)`, from `dream_quality/rules/git`

A section runs from its heading to the next heading of the template, so a `###` line inside it is its text. Blank lines are no text, and the footers of the last paragraph are no text, so a last section that only `Refs: 12` follows is empty. The example of `Git.CommitSectionOrder` shows the rule.

## Git.TextBeforeSections

- **Turn it on when** each line of the body belongs in a section of your template.
- **Leave it off when** a body can start with free text.
- **Add it:** `text_before_sections(template)`, from `dream_quality/rules/git`

The rule names the first heading of the template that the body has, and reports the first line with text above it. Blank lines are no text. A body with no heading of the template is the claim of `Git.CommitSections`, so this rule says nothing of it. The example of `Git.CommitSectionOrder` shows the rule.

## Git.BranchPrefix

- **Turn it on when** your team names each branch after its kind, as `feature/cart`.
- **Leave it off when** your branches have no fixed names.
- **Add it:** `branch_prefix(["feature/", "fix/"], base: ["main"])`, from `dream_quality/rules/git`

The rule reports a branch that is not on the list `base`, and whose name does not start with a prefix of the list with more text after it. So `feature/` alone gets a report. A commit on no branch has no name, so it gets no report.

## Git.PullRequestLabel

- **Turn it on when** each pull request of your team has a label, as the kind of the change.
- **Leave it off when** your team does not use labels.
- **Add it:** `pull_request_labels()`, from `dream_quality/rules/git`

The rule reads the `labels` of the file that `--pull-request=FILE` gives, as GitHub writes it. A file with no `labels` gets no report, because nobody knows its labels. Whether a label is the correct one is a question for a reader.

## Git.ForbiddenFiles

- **Turn it on when** your team keeps secrets, such as `.env` files and keys, out of Git.
- **Leave it off when** your package has no secret files.
- **Add it:** `forbidden_files(create_forbidden_paths(patterns: ["**/.env"]))`, from `dream_quality/rules/git`

The rule reports each file that Git tracks in the package and a pattern names, staged files included, whether Git ignores it or not. A pattern is relative to the root of the package: `*` stands for a part of one name, and `**` for any number of folders, none included, so `**/.env` names `.env` and `config/.env`. The case of a path does not matter, so `**/*.pem` names `CERT.PEM`; `set_path_case(ExactCase)` makes it matter. A path that an allowed pattern names gets no report, such as `**/.env.example`, or a key of the tests under `test/**/*.key`. A submodule is not a file, so it gets no report.

The fix is `git rm --cached` on the file: Git no longer tracks it, and the file stays on the disk. In a branch, the rule also reports a file that a commit of the branch added and a later commit deleted, with the commit, because the file stays in the history. A file that a merge brings in counts as added by the merge, and a file that a move gives a secret name counts as added. Outside Git, the rule does not run, and the run says why.

A key that only the tests use protects nothing, so it may be in Git. The rule cannot know what a key protects, so the allowed patterns, and your guidance, say which keys those are.

## Git.ForbiddenFilesIgnored

- **Turn it on when** you turn on `Git.ForbiddenFiles`, so that `git add .` never adds a secret file.
- **Leave it off when** your package has no secret files.
- **Add it:** `forbidden_files_ignored(create_forbidden_paths(patterns: ["**/.env"]))`, from `dream_quality/rules/git`

Git judges paths, not patterns, so the rule asks Git about sample paths of each pattern: each `*` becomes `x`, and each `**` becomes no folder and one folder `x/`, so `**/*.key` gives `x.key` and `x/x.key`. The rule reports the first sample of a pattern that Git does not ignore, and a sample that an allowed pattern names is not asked. Git counts each `.gitignore`, the ones above the package included, `.git/info/exclude` and `core.excludesFile`, with their negations. A tracked file does not change the answer.

Each report is true, but the rule does not prove that Git ignores every name of a pattern: a `.gitignore` that ignores `x.key` and not `secret.key` passes. Write the same patterns in the `.gitignore` as in the rule, and both rules hold.

### The secret files of a team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/secret_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{
  type ForbiddenPaths, create_forbidden_paths, forbidden_files,
  forbidden_files_ignored, set_allowed_paths,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The secret files of a team: environment files and keys. The example of
/// the environment, and the keys of the tests, may be in Git.
pub fn get_secret_paths() -> ForbiddenPaths {
  create_forbidden_paths(patterns: [
    "**/.env", "**/.env.*", "**/*.pem", "**/*.key", "**/*.p12",
  ])
  |> set_allowed_paths(patterns: [
    "**/.env.example", "test/**/*.pem", "test/**/*.key", "test/**/*.p12",
  ])
}

/// The standards of the team: no secret file is in Git, and Git ignores
/// them.
pub fn get_secret_standards() -> Standards {
  create_standards()
  |> add_rule(forbidden_files(get_secret_paths()))
  |> add_rule(forbidden_files_ignored(get_secret_paths()))
}
```

### The report for a package with a .env in Git <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/secret_files.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.ForbiddenFiles, 1 error
.env: [Git.ForbiddenFiles] .env is in Git, and **/.env names files that are never in Git: run git rm --cached .env, which keeps the file on the disk

Git.ForbiddenFilesIgnored, 1 error
.gitignore: [Git.ForbiddenFilesIgnored] Git does not ignore .env, a path that **/.env names: add **/.env to .gitignore

2 problems.
```

## The rules that read types

These rules read the types of the public API. They ask the compiler for them with `gleam export package-interface`, so the package must compile, and the run ends with exit code 2 and the error of the compiler when it does not. The compiler is asked only when such a rule is on.

The compiler gives the public API only: a function, type or constant of a hidden module, or with `@internal`, is not checked. It gives one target, the `target` of `gleam.toml`, which is `erlang` when there is none. A function with `@target` for the other target is not checked. A rule reports at the definition of the item in its module. The rules cover only the modules of `src`, so a rule with an include of only other files checks nothing, and the run says so.

## Api.NoFunctionResult

- **Turn it on when** a user of your package must get values, and pass what a function needs as its parameters.
- **Leave it off when** your package builds functions for its users, such as a parser library that gives parsers.
- **Add it:** `no_function_result()`, from `dream_quality/rules/api`

### A function that returns a function, and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_function_result.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: the caller gets a function, and calls it again for the price.
pub fn add_tax(rate: Int) -> fn(Int) -> Int {
  fn(price) { price + price * rate / 100 }
}

/// Passes: the function takes what it needs, and gives the price.
pub fn get_taxed_price(price: Int, rate rate: Int) -> Int {
  price + price * rate / 100
}
```

### The report for the function <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_function_result.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Api.NoFunctionResult, 1 error
src/no_function_result.gleam:2:1: [Api.NoFunctionResult] add_tax returns a function: return a value, and take what the function needs as parameters

1 problem.
```

The rule reads the type that the compiler gives, so it also sees a function type that nobody wrote and a type alias of a function type. A function inside another type, such as `Result(fn() -> Int, Nil)`, is not reported.

## Api.NoTextError

- **Turn it on when** a user of your package must be able to tell the errors apart and act on each one.
- **Leave it off when** your package only shows errors to a person, such as a script.
- **Add it:** `no_text_error()`, from `dream_quality/rules/api`

### A text error and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_text_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: the caller can show the text, but cannot tell the cases apart.
pub fn parse_amount(text: String) -> Result(Int, String) {
  case text {
    "" -> Error("the amount is empty")
    _ -> Ok(1)
  }
}

/// The cases of an amount that cannot be read.
pub type AmountError {
  EmptyAmount
}

/// Passes: the error has a type with one constructor for each case.
pub fn read_amount(text: String) -> Result(Int, AmountError) {
  case text {
    "" -> Error(EmptyAmount)
    _ -> Ok(1)
  }
}
```

### The report for the text error <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_text_error.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Api.NoTextError, 1 error
src/no_text_error.gleam:2:1: [Api.NoTextError] parse_amount returns a Result with a String error: give the error a type with one constructor for each case

1 problem.
```

Only the `String` of the prelude counts: a type with the name `String` in a module of the package is not reported.

## Api.NoNilError

- **Turn it on when** an error must say what went wrong, and a value that is not there is an `Option`.
- **Leave it off when** your team uses `Result(a, Nil)` for a value that is not there, as `list.key_find` does.
- **Add it:** `no_nil_error()`, from `dream_quality/rules/api`

### A Nil error and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_nil_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/option.{type Option, None, Some}

/// Flagged: `Error(Nil)` does not say what went wrong.
pub fn find_price(name: String) -> Result(Int, Nil) {
  case name {
    "tea" -> Ok(3)
    _ -> Error(Nil)
  }
}

/// Passes: a price that is not there is not an error, so it is an Option.
pub fn get_price(name: String) -> Option(Int) {
  case name {
    "tea" -> Some(3)
    _ -> None
  }
}
```

### The report for the Nil error <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_nil_error.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Api.NoNilError, 1 error
src/no_nil_error.gleam:4:1: [Api.NoNilError] find_price returns a Result with a Nil error: give an Option when nothing is found, or an error type

1 problem.
```

Only the `Nil` of the prelude counts.

## Api.NoHiddenType

- **Turn it on when** your package hides modules under `internal`, and a user must be able to name each type of the public API.
- **Leave it off when** never. A user cannot write the type of a value that the rule reports.
- **Add it:** `no_hidden_type()`, from `dream_quality/rules/api`

### A hidden type in a public function: `src/shop.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_hidden_type.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import shop/internal/money.{type Money, Money}

/// Flagged: a user cannot import `Money`, so cannot name what this gives.
pub fn get_total(cents: Int) -> Money {
  Money(cents:)
}

/// Passes: the function gives a type that each user can name.
pub fn get_total_cents(cents: Int) -> Int {
  cents
}
```

### The hidden module: `src/shop/internal/money.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_hidden_type_money.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// An amount of money. The module is hidden, under `internal`.
pub type Money {
  Money(cents: Int)
}
```

### The report for the hidden type <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_hidden_type.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Api.NoHiddenType, 1 error
src/shop.gleam:4:1: [Api.NoHiddenType] get_total shows the hidden type shop/internal/money.Money: declare the type in a public module, or keep the item out of the public API

1 problem.
```

The rule checks the parameters and the return type of each public function, the type of each public constant, the type of each public type alias, and each field of a public constructor. A type of the package is hidden when the public API does not have it: it is in a hidden module, as the `internal_modules` of `gleam.toml` says, or it has `@internal`. A hidden type of another package is not reported. An opaque type shows no constructors, so its fields are not checked. The example imports a hidden module, so it is in a text file.

## Api.SharedError

- **Turn it on when** the packages of your team share one error type, and each package must give a way to reach it.
- **Leave it off when** each package of your team keeps its own errors.
- **Add it:** `shared_error(module:, name:, packages:)`, from `dream_quality/rules/api`

### An error type that does not reach the shared type: `src/shop.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shared_error.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// The cases of a cart that cannot be paid.
pub type PayError {
  EmptyCart
}

/// Flagged: no public function of the package maps `PayError` to the
/// shared error type.
pub fn pay(items: Int) -> Result(Int, PayError) {
  case items {
    0 -> Error(EmptyCart)
    _ -> Ok(items)
  }
}
```

### The shared error type: `src/errors.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/shared_error_problem.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// The error type that each package of the team shares.
pub type Problem {
  Problem(message: String)
}
```

### The report for the error type <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/shared_error.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Api.SharedError, 1 error
src/shop.gleam:8:1: [Api.SharedError] pay returns the error type shop.PayError, and no public function of the package gives errors.Problem: add a public function that maps the error to it

1 problem.
```

The fix is a public function whose return type has the shared type, such as `pub fn to_problem(error: PayError) -> errors.Problem`. A return type has the shared type when it has it anywhere, as in `fn(PayError) -> Problem` or `Result(Int, Problem)`. Whether each case maps to the right constructor is for a reader. `packages` names the packages that must share the type. When it is not empty, the rule finds nothing in another package, so an app can keep its own errors. The example is run with `shared_error(module: "errors", name: "Problem", packages: [])`, and it is in a text file because it imports the module `errors`.

## Api.NoInternalAttribute

- **Turn it on when** your team hides code in hidden modules, and keeps `@internal` for a function that must stay in the module of an opaque type, because only that module can build or read the type.
- **Leave it off when** your team uses `@internal` to keep items out of the docs for other reasons.
- **Add it:** `no_internal_attribute(allow: OpaqueTypeAccess)`, from `dream_quality/rules/modules`

### The rule for a team whose packages do not call the hidden code of another package <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rules/no_internal_attribute.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/modules.{
  OpaqueTypeAccess, OwnPackageOnly, no_internal_attribute, set_internal_callers,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team that keeps @internal for opaque types, and
/// whose packages never call the @internal code of another package.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    no_internal_attribute(allow: OpaqueTypeAccess)
    |> set_internal_callers(OwnPackageOnly),
  )
}
```

### An item that can move: `src/shop/cart.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_internal_attribute.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int

/// Flagged: it builds and reads no opaque type of shop/cart, and no other
/// code of shop/cart uses it.
@internal
pub fn format_price(cents: Int) -> String {
  int.to_string(cents)
}
```

### A module that uses it: `src/shop/receipt.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_internal_attribute_receipt.gleam.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import shop/cart

/// The line of a receipt.
pub fn get_line(cents: Int) -> String {
  "Total: " <> cart.format_price(cents)
}
```

### A hidden module: `src/shop/internal/codec.gleam` <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_internal_attribute_codec.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
/// Flagged: the module is hidden, so @internal does nothing.
@internal
pub fn decode(text: String) -> String {
  text
}
```

### The report for the items <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_internal_attribute.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Api.NoInternalAttribute, 2 errors
src/shop/cart.gleam:6:1: [Api.NoInternalAttribute] format_price has @internal, but it builds and reads no opaque type of shop/cart, and no other code of shop/cart uses it: move it to a module under shop/internal/
src/shop/internal/codec.gleam:3:1: [Api.NoInternalAttribute] shop/internal/codec is hidden, so @internal does nothing: remove it

2 problems.
```

The rule reads all modules at one time, `gleam.toml`, and the Erlang and JavaScript files of `src`, so its input is always all files. With any setting, it reports `@internal` in a module that Gleam hides, where it does nothing. With `set_internal_allowance(NoInternal)`, it reports each other `@internal` in a module that Gleam surely does not hide.

With `OpaqueTypeAccess` and `set_internal_callers(OwnPackageOnly)`, it reports an item that can move to a hidden module: no part of it builds or reads an opaque type of its module, and no other code of its module uses it. The part of it is the item and each private function, constant and type that it names, again and again. Then the hidden module imports the old module when it needs to, and the old module never imports the hidden one, so no import cycle comes. When other code of the module uses the item, a move can make a cycle, which Gleam forbids, so there is no report. It also reports a function or a constant with `@internal` that no other module of `src` or `dev`, and no Erlang or JavaScript file of `src`, names: only a test uses it. The default, `AnyPackage`, leaves these two reports out, because another package can call an `@internal` item, and a move or a private item breaks it.

The modules that Gleam hides come from the line `internal_modules` of `gleam.toml`, or `<package>/internal` and the modules under it without the line. A module in doubt, because a pattern has `?` or `[` or `gleam.toml` does not parse, gets only the report of an item that only a test uses. The rule reads the names in the text of each definition, so a name in a string or a comment counts as a use. That can hide a report, never make a wrong one.

## Lint.NoDroppedError

- **Turn it on when** an error of your package must reach the code that can act on it.
- **Leave it off when** your package has no public function that returns a `Result` with an error type of its own.
- **Add it:** `no_dropped_error()`, from `dream_quality/rules/errors`

### A dropped error and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_dropped_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/result.{unwrap}

/// The cases of a price that cannot be read.
pub type PriceError {
  EmptyPrice
}

/// Reads a price from its text.
pub fn read_price(text: String) -> Result(Int, PriceError) {
  case text {
    "" -> Error(EmptyPrice)
    _ -> Ok(1)
  }
}

/// Flagged: an empty price and a price of 0 look the same.
pub fn get_price_or_zero(text: String) -> Int {
  read_price(text) |> unwrap(0)
}

/// Passes: the reason goes up to the caller.
pub fn get_price(text: String) -> Result(Int, PriceError) {
  read_price(text)
}
```

### The report for the dropped error <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_dropped_error.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoDroppedError, 1 error
src/no_dropped_error.gleam:18:3: [Lint.NoDroppedError] read_price returns a Result with the error PriceError, and unwrap drops it: handle the reason or pass it up

1 problem.
```

The functions that drop the error are `result.unwrap`, `result.lazy_unwrap`, `result.or`, `result.lazy_or`, `result.replace_error`, `result.is_ok`, `result.is_error` and `option.from_result`. The rule reads the types of the public API, so it knows the error type only of a direct call to a public function of the package: the first argument, or the step before it in a pipe. A `Result` in a variable, a call two pipe steps back, a private function, a function of a dependency, and an error type of `Nil` or a type variable get no report. [`Lint.NoErrorDiscard`](#lintnoerrordiscard) is the rule for a `case` that writes `Error(_)`.

## Lint.NoInspectedError

- **Turn it on when** a person must read each error of your package in words, and not as a Gleam value.
- **Leave it off when** your package shows the values of its users, such as a test library.
- **Add it:** `no_inspected_error()`, from `dream_quality/rules/errors`

### An inspected error and its fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/no_inspected_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import gleam/int.{to_string}
import gleam/string.{inspect}

/// The cases of a price that cannot be read.
pub type PriceError {
  EmptyPrice
  NegativePrice
}

/// Reads a price from its text.
pub fn read_price(text: String) -> Result(Int, PriceError) {
  case text {
    "" -> Error(EmptyPrice)
    "-" <> _ -> Error(NegativePrice)
    _ -> Ok(1)
  }
}

/// Flagged: the user reads the Gleam value EmptyPrice.
pub fn describe_price(text: String) -> String {
  case read_price(text) {
    Ok(price) -> "The price is " <> to_string(price)
    Error(reason) -> "No price: " <> inspect(reason)
  }
}

/// Passes: each case has its own words.
pub fn tell_price(text: String) -> String {
  case read_price(text) {
    Ok(price) -> "The price is " <> to_string(price)
    Error(EmptyPrice) -> "No price: the text is empty"
    Error(NegativePrice) -> "No price: it is below zero"
  }
}
```

### The report for the inspected error <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/no_inspected_error.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoInspectedError, 1 error
src/no_inspected_error.gleam:23:38: [Lint.NoInspectedError] read_price returns a Result with the error PriceError, and inspect turns it into text: handle each case of PriceError, or pass it up

1 problem.
```

The rule reports `string.inspect` of the name that a clause `Error(name) ->` binds, in a `case` on a direct call to a public function of the package. The inspect can be a call, a step of a pipe, or a part of a concatenation. A clause with alternatives, a clause that binds the name again, an inspect inside an anonymous function, and an error type of `Nil` or a type variable get no report. At a boundary, such as `main`, give the line an [exception](guides/exceptions.md) with its reason, or give the rule an `exclude`. [`Lint.NoErrorDiscard`](#lintnoerrordiscard) is the rule for a `case` that writes `Error(_)`.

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

It reports a second comment for the same rule that covers a line of the first, such as `nolint:` inside the function of a `nolint-definition:` for the same rule.

## Exceptions.Unused

- **Keep it on when** your code changes often. When the problem goes away, a comment that stays would hide the next problem on that line.
- **Turn it off when** your team removes old comments in another way.
- **Where:** `unused()`, from `dream_quality/rules/exceptions`

It reports an exception only when the rule of the comment ran on the file and found nothing on the covered lines. So `--only=Exceptions.Unused` cannot run it alone, and the run says so.

It also reports a `nolint-definition:` comment that is not before a function, type or constant, and an `add_exception` of the standards whose rule ran on its file and found nothing.

## The rules of the checklist

These two rules read the text of a pull request, which `--pull-request=FILE` gives to the run. The standards add them when a rule has the check `ByReader` and the checklist moment is `InPullRequest`, as [Write an item of the checklist](guides/writing-rules.md#write-an-item-of-the-checklist) shows. Their setting `items` is the descriptions of the reader rules that are on. A team that does not want them puts the checklist at each commit, or turns the item off.

## Checklist.MissingBox

- **Keep it on when** each pull request must show the whole checklist of the team.
- **Where:** `missing_box(items:)`, from `dream_quality/rules/checklist`

It reports an item whose bold title is in no box of the text, on line 1. A box is a list line such as `- [ ] **Title**`. A box inside a fenced code block does not count.

## Checklist.OpenBox

- **Keep it on when** the author must say that they did each check.
- **Where:** `open_box(items:)`, from `dream_quality/rules/checklist`

It reports the box of an item with no tick, on the line of the box. A box whose title is not an item, such as a step of the author, is not reported. A tick is the promise of the author: the rule does not check the item.
