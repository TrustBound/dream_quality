# Writing rules

Your team has standards that the optional rules do not check. A public function name must be short enough to read at a glance, every module under `src` must have a test module, and a money total must not be a `Float`. This guide writes these three rules, runs them, and adds them to the standards of your package.

## Contents

- [Write a rule with a setting](#write-a-rule-with-a-setting)
- [Write a rule that sees all files](#write-a-rule-that-sees-all-files)
- [Give a rule examples, a why and a link](#give-a-rule-examples-a-why-and-a-link)
- [Give a finding a fix](#give-a-finding-a-fix)
- [Write a rule of messages](#write-a-rule-of-messages)
- [Write an item of the checklist](#write-an-item-of-the-checklist)
- [Write a rule that reads types](#write-a-rule-that-reads-types)
- [Add your rules to your standards](#add-your-rules-to-your-standards)
- [How a rule works](#how-a-rule-works)
- [What an AllFiles rule sees](#what-an-allfiles-rule-sees)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Write a rule with a setting

The first rule reports a public function whose name is longer than `max_length` characters. Each team picks the number, so it is a setting.

A rule reads the syntax tree that the package glance gives, so add it to your package first: `gleam add --dev glance`. Without it, each build warns that glance is not a direct dependency.

1. Put this module in your package, for example as `dev/team/long_function_name.gleam`.

### A rule of your own <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/team/long_function_name.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
  OnModules, create_finding, create_int_setting, create_rule, get_files, get_int,
  get_syntax, set_int, set_severity,
}
import dream_quality/severity.{Warn}
import glance.{type Definition, type Function, Public}
import gleam/list.{filter, flat_map, map}
import gleam/string.{length}

/// A rule with a setting, as a warning: a public function name has at most
/// `max_length` characters. The setting is a labelled argument, and the check reads the
/// same value back.
pub fn long_function_name(max_length max_length: Int) -> Rule {
  create_rule(
    name: "Team.LongFunctionName",
    description: "A public function name is short enough to read at a glance.",
    check: OnModules(find_long_names),
  )
  |> set_int(max_length_setting(), max_length)
  |> set_severity(Warn)
}

fn max_length_setting() -> IntSetting {
  create_int_setting(
    name: "max_length",
    description: "The most characters in a public function name.",
    default: 30,
    minimum: 1,
  )
}

fn find_long_names(files: Files, settings: Settings) -> List(Finding) {
  let max_length = get_int(settings, max_length_setting())
  flat_map(get_files(files), find_long_names_in_file(_, max_length))
}

fn find_long_names_in_file(file: File, max_length: Int) -> List(Finding) {
  get_syntax(file).functions
  |> filter(is_long_public_name(_, max_length))
  |> map(create_long_name_finding(file, _))
}

fn is_long_public_name(
  definition: Definition(Function),
  max_length: Int,
) -> Bool {
  let function = definition.definition
  function.publicity == Public && length(function.name) > max_length
}

fn create_long_name_finding(
  file: File,
  definition: Definition(Function),
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "shorten the function name",
  )
}
```

2. Test it on sample code with the test kit, as [the testing rules guide](testing-rules.md) shows. The rule gives one `Team.LongFunctionName` warning for each public function with a name of more than `max_length` characters.
3. Change the number at the call. The check reads the same value back with `get_int`, so the rule needs no other change.

## Write a rule that sees all files

The second rule reports a module under `src` with no test module under `test`. One file alone cannot answer that, so the rule gets every file of the package in one call.

1. Put this module next to the first one.

### A rule that sees all files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/all_files_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, AllFiles,
  OnModules, Source, Test, create_line_finding, create_rule, get_files, get_kind,
  get_module_name, set_allowed_inputs, set_input, set_severity,
}
import dream_quality/severity.{Warn}
import gleam/list.{contains, filter, map}

/// A rule that sees all files together: every module under `src` has a
/// test module under `test`, so `src/app/user.gleam` needs
/// `test/app/user_test.gleam`. One file alone cannot answer that, so the
/// rule allows only the input `AllFiles`. It is a warning.
pub fn tested_module() -> Rule {
  create_rule(
    name: "Team.TestedModule",
    description: "Every module under src has a test module under test.",
    check: OnModules(find_untested_modules),
  )
  |> set_input(AllFiles)
  |> set_allowed_inputs([AllFiles])
  |> set_severity(Warn)
}

fn find_untested_modules(files: Files, _settings: Settings) -> List(Finding) {
  let modules = get_files(files)
  let test_names =
    modules
    |> filter(is_test_module)
    |> map(get_module_name)
  modules
  |> filter(is_untested(_, test_names))
  |> map(create_untested_finding)
}

fn is_test_module(module: File) -> Bool {
  get_kind(module) == Test
}

fn is_untested(module: File, test_names: List(String)) -> Bool {
  case get_kind(module) {
    Source -> !contains(test_names, get_module_name(module) <> "_test")
    _ -> False
  }
}

fn create_untested_finding(module: File) -> Finding {
  create_line_finding(
    module,
    line: 1,
    message: "no test module for this module",
  )
}
```

2. Note the two input calls. `set_input(AllFiles)` gives the check every file in one call. `set_allowed_inputs([AllFiles])` stops a team that sets the input back to `EachFile`: such a run stops with exit code 2.
3. Test it with a sample of two files, as [the testing rules guide](testing-rules.md#test-a-rule-that-compares-files) shows, and run it from the command line. A rule with the input `AllFiles` needs the whole package, so `run_rules_on_file` gives it only the one file.

## Give a rule examples, a why and a link

The third rule reports a field named `total` with the type `Float`. It also says why it exists, and carries an example of the code that it reports and the code that passes.

1. Put this module next to the others.

### Write a rule of your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/no_float_total.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  create_example, create_finding, create_rule, get_files, get_syntax,
  set_examples, set_why,
}
import glance.{
  type CustomType, type Definition, type Variant, type VariantField,
  LabelledVariantField, NamedType,
}
import gleam/list.{any, filter, flat_map, map}
import gleam/option.{None}

/// No field with the name `total` has the type `Float`.
pub fn no_float_total() -> Rule {
  create_rule(
    name: "Shop.NoFloatTotal",
    description: "A field named `total` is not a `Float`.",
    check: OnModules(find_float_totals),
  )
  |> set_why(
    "A `Float` cannot hold each cent. We lost 3 cents on a real order.",
  )
  |> set_examples([
    create_example(
      path: "src/shop/cart.gleam",
      bad: "pub type Cart { Cart(total: Float) }",
      good: "pub type Cart { Cart(total: Int) }",
    ),
  ])
}

fn find_float_totals(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_in_file)
}

fn find_in_file(file: File) -> List(Finding) {
  get_syntax(file).custom_types
  |> filter(has_float_total)
  |> map(create_total_finding(_, file))
}

fn has_float_total(type_: Definition(CustomType)) -> Bool {
  type_.definition.variants
  |> flat_map(get_fields)
  |> any(is_float_total)
}

fn get_fields(variant: Variant) -> List(VariantField) {
  variant.fields
}

fn is_float_total(field: VariantField) -> Bool {
  case field {
    LabelledVariantField(
      label: "total",
      item: NamedType(name: "Float", module: None, ..),
    ) -> True
    _ -> False
  }
}

fn create_total_finding(type_: Definition(CustomType), file: File) -> Finding {
  create_finding(
    file,
    at: type_.definition.location,
    message: type_.definition.name <> " has a total that is a Float",
  )
}
```

2. Before each run reads a file, the run checks each example. The rule must report the `bad` source and must not report the `good` source. A wrong example stops the run with exit code 2, and the message names the rule and the path of the example.
3. Run `gleam run -m our_standards -- explain Shop.NoFloatTotal`. It shows the description, then the why. A rule with `set_link` also shows its link.

The path of an example decides its module name and its kind, as for a file of the package. So an example for a rule that skips tests uses a path under `src`.

## Give a finding a fix

A finding can carry a fix: a title, a safety, and the edits of the source. Each edit puts a text in place of the bytes of a span of the file at its path. An empty span inserts the text. The command `fix` makes the fix, as [Fix problems](configuration.md#fix-problems) shows.

### A finding with a fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/fix/count_cents.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type File, type Finding, Edit, Fix, Unsafe, add_fix, create_finding, get_path,
}
import glance.{type Span}

/// A finding on a `Float` total, with a fix that makes the type `Int`. The
/// fix changes the API, so it runs only with `fix --unsafe`.
pub fn create_float_finding(file: File, type_: Span) -> Finding {
  create_finding(file, at: type_, message: "this total is a Float")
  |> add_fix(
    Fix(
      title: "Count cents",
      safety: Unsafe(because: "the type of the field changes"),
      edits: [Edit(path: get_path(file), span: type_, text: "Int")],
    ),
  )
}
```

- **`Safe`** says that the fix changes no compiled code and no public interface, as a new place for a definition. `fix` proves this before it writes the fix.
- **`Unsafe(because:)`** says what the fix can change. `fix` makes it only with `--unsafe`. Then it does not prove that the compiled code and the public interface are the same. The other proofs still run.
- **`Suggestion`** is one of the choices that a person decides between, such as two names. A finding can carry more than one. `fix` lists them, and makes one only when a person names its place with `fix --choose`. It does not prove that the compiled code is the same.

A fix must remove the problem of its finding. When a run after the fix still finds that problem, `fix` writes nothing. Two fixes of one rule can share an edit, such as the names that they add to one import, and `fix` makes that edit one time.

An edit can change another file than the file of the finding, such as the module that a function moves to. Its path is the path of a file of the package from the root, as `get_path` gives it, such as `src/shop/price.gleam`. A path to a file that the package does not have, a path with `..`, or a path in the build or the Git folder stops `fix`, and the message names the rule. A safe fix of Markdown can change only its text outside the code, and a fix of `gleam.toml` must be unsafe, as [Fix problems](configuration.md#fix-problems) says. `fix` writes all the edits of one fix, or none. The rule needs no `AllFiles` input to change another file: the check of the path is what keeps an edit inside the package.

## Write a rule of messages

A rule of messages reads the text that Git and the pull request give, not the files. Its check is `OnMessages(kinds, find)`. The function `find` gets one `Message` and the `Settings` of the rule, and returns one `MessageFinding` for each problem.

### A rule of the branch name <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/branch_name_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type Message, type MessageFinding, type MessageKind, type Problem, type Rule,
  type RuleProblem, type Settings, BranchName, Message, NothingBelowTitle,
  OnMessages, SourceMessage, create_message_finding, create_rule,
  get_message_kinds, no_comments, run_rules_on_messages, validate_rules,
}
import gleam/list.{any}
import gleam/option.{None}
import gleam/result.{map}
import gleam/string.{starts_with}

/// Reports a branch whose name does not start with `feature/` or `fix/`.
pub fn branch_name() -> Rule {
  create_rule(
    name: "Git.BranchPrefix",
    description: "A branch starts with feature/ or fix/.",
    check: OnMessages([BranchName], find_wrong_branch),
  )
}

/// The kinds of message that the rule reads: [BranchName].
pub fn get_branch_kinds() -> List(MessageKind) {
  get_message_kinds(branch_name())
}

/// The problems of the rule for the name of a branch.
pub fn check_branch(name: String) -> Result(List(Problem), List(RuleProblem)) {
  let message =
    Message(
      kind: BranchName,
      title: name,
      body: "",
      author: "",
      labels: None,
      comments: no_comments,
      below_title: NothingBelowTitle,
    )
  use rules <- map(validate_rules([branch_name()]))
  run_rules_on_messages(
    [SourceMessage(place: "branch " <> name, message:)],
    rules,
  )
}

fn find_wrong_branch(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  case any(["feature/", "fix/"], starts_with(message.title, _)) {
    True -> []
    False -> [
      create_message_finding(
        line: 1,
        message: "the name does not start with feature/ or fix/",
      ),
    ]
  }
}
```

- **The kinds.** `Commit`, `MergeCommit`, `FixupCommit`, `BranchName` and `PullRequest`. A rule gets only the kinds in its list. A commit with more than one parent is a `MergeCommit`. A commit whose title starts with `fixup!`, `squash!` or `amend!` is a `FixupCommit`.
- **The message.** `title` is the first line, and `body` is the rest, after the empty line. For a branch, the title is the name and the body is empty. `author` is the name and the email of the author of a commit.
- **The line.** `create_message_finding(line:, message:)` names a line of the message. The title is line 1, and the body starts at line 3. A line outside the message names the title.
- **The place.** A problem names its message, not a file: `commit 1a2b3c4`, `branch fix-cart`, `pull request`, or `commit message`. The baseline keeps no problem of a message.
- **Exceptions.** A line `Nolint: Rule -- reason` in the body covers the problems of that rule in that message. A line with no reason, or one that covers no problem, is a problem of the rules of the exceptions.
- **Examples.** The first line of the `bad` and the `good` text of an example is the title, and the rest is the body. The kind is the first kind of the rule.

`run_rules_on_messages(messages, rules)` runs rules of messages in the library. Each `SourceMessage` gives its place and its message.

A [full run](getting-started.md#a-full-run) and `check` read the messages from Git:

- **The commits** that the branch adds to the base branch. On the base branch, there are none. `--base=BRANCH` gives another base branch for the run, and `--commits=RANGE` gives another range.
- **The branch name**, from the branch that Git checked out. `--branch=NAME` gives it when Git checked out no branch, as in many CI jobs. Without it, the run stops with exit code 2.
- **The pull request**, only from `--pull-request=FILE`: a JSON file with a `title` and a `body`.

A history that a shallow clone cut stops the run with exit code 2, because the run cannot read each commit of the branch. Fetch the whole history in CI, such as with `fetch-depth: 0`. The `commit-msg` hook checks one message before Git makes the commit, as [the Git hooks guide](git-hooks.md#the-message-of-a-commit) shows.

## Write an item of the checklist

Some rules of a team need a reader: no tool can prove that a comment is true. Such a rule is an item of the checklist. Its check is `ByReader(steps, good, fix)`: what the reader does, what they find when the code is right, and what to do if not. A person or an agent does the steps, and says that they did them.

### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
  get_reader_steps, is_reader_check, set_include,
}
import dream_quality/standards.{
  type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
  get_checklist_moment, get_checklist_template, set_checklist_moment,
  set_checklist_template,
}

/// An item of the checklist. No tool can prove that a comment is true, so
/// a person or an agent does the steps, and ticks the box.
pub fn comments_are_true() -> Rule {
  create_rule(
    name: "Docs.CommentsAreTrue",
    description: "Comments say what the code does.",
    check: ByReader(
      steps: [
        "Open each function that you changed, and read its comment next to its body.",
        "For each thing that the comment states, find the line that does it.",
      ],
      good: "Each statement has a line that does it.",
      fix: "Correct the comment. If the code is wrong, correct the code.",
    ),
  )
  |> set_include(["src/**"])
}

/// The team asks for the checklist at each commit, and not in the pull
/// request.
pub fn ask_at_each_commit() -> Standards {
  create_standards()
  |> add_rule(comments_are_true())
  |> set_checklist_moment(AtEachCommit)
}

/// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
pub fn get_moment() -> ChecklistMoment {
  get_checklist_moment(ask_at_each_commit())
}

/// The template of a pull request that holds the checklist:
/// docs/pull_request_template.md.
pub fn get_template() -> String {
  create_standards()
  |> set_checklist_template("docs/pull_request_template.md")
  |> get_checklist_template
}

/// True: a reader checks the rule.
pub fn is_checked_by_reader() -> Bool {
  is_reader_check(comments_are_true())
}

/// The two steps of the rule.
pub fn get_steps() -> List(String) {
  get_reader_steps(comments_are_true())
}

/// What a reader finds when the code is right, and what to do when it is
/// not.
pub fn get_answers() -> #(String, String) {
  #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
}
```

- **The moment.** `set_checklist_moment` chooses when the author does the checklist: `InPullRequest`, the default, or `AtEachCommit`.
- **In the pull request.** A full run writes the checklist into the template of a pull request, `.github/pull_request_template.md` unless `set_checklist_template` names another file. It writes only between the markers of the tool, as in `STANDARDS.md`. Each item gets a box, and its steps are in a closed section under it. The standards then have two more rules, `Checklist.MissingBox` and `Checklist.OpenBox`. In CI, `--pull-request=FILE` gives them the text of the pull request, and they fail a box that is missing or that has no tick. A box inside a code block does not count.
- **At each commit.** The `commit-msg` hook shows the items that fit the staged files, as [the Git hooks guide](git-hooks.md#the-checklist-of-a-commit) shows. The message needs the line `Checklist: done`. CI does not check this line.
- **The files.** The include and the exclude of the rule say which changed files an item fits. In the pull request, the template has every item.
- **The rest is the same.** `explain` shows the steps, and `STANDARDS.md` shows them under "How to check". The examples of the rule are for the reader: the run does not check them. A tick is the promise of the author: the tool never says that it checked an item.

The CI job that reads the pull request must also run when somebody edits the text of the pull request. Else a new tick starts no check. On GitHub, that is the event `edited` of `pull_request`.

## Write a rule that reads types

The syntax tree has only the types that the code writes. A rule that must know a type that the compiler infers, or a type of another module, reads the types of the public API. The compiler gives them, so such a rule sees `pub fn get_total() { price.get_price() *. 2.0 }` as a function that returns a `Float`.

1. Put this module next to the others.

### A rule that reads types <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/typed_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnTypes,
  create_finding, create_rule, get_files, get_module_name, get_syntax,
  is_types_check,
}
import dream_quality/types.{
  type PublicFunction, type PublicTypes, get_function, is_prelude_type,
}
import glance.{type Definition, type Function}
import gleam/list.{filter, flat_map, map}
import gleam/option.{None, Some}
import gleam/string.{ends_with}

/// A rule that reads types: a public function whose name ends in `_total`
/// does not return a `Float`. The compiler gives the type that the
/// function returns also when the code does not write it.
pub fn no_float_total_result() -> Rule {
  create_rule(
    name: "Shop.NoFloatTotalResult",
    description: "A function that gives a total does not return a Float.",
    check: OnTypes(find_float_results),
  )
}

/// True: the command asks the compiler for the types only when such a rule
/// is on.
pub fn is_float_total_types_check() -> Bool {
  is_types_check(no_float_total_result())
}

fn find_float_results(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_in_file(_, types))
}

fn find_in_file(file: File, types: PublicTypes) -> List(Finding) {
  get_syntax(file).functions
  |> filter(returns_float_total(_, file:, types:))
  |> map(create_float_finding(_, file))
}

/// A private function is not in the types, so it is never reported.
fn returns_float_total(
  function: Definition(Function),
  file file: File,
  types types: PublicTypes,
) -> Bool {
  let name = function.definition.name
  case get_function(types, module: get_module_name(file), name:) {
    Some(public) -> is_float_total(name, public)
    None -> False
  }
}

fn create_float_finding(function: Definition(Function), file: File) -> Finding {
  create_finding(
    file,
    at: function.definition.location,
    message: function.definition.name
      <> " returns a Float: give the cents as an Int",
  )
}

fn is_float_total(name: String, public: PublicFunction) -> Bool {
  ends_with(name, "_total") && is_prelude_type(public.return, "Float")
}
```

2. Note the check `OnTypes(find)`. The function `find` gets the `Files`, the `PublicTypes` of the package and the `Settings`. The module `dream_quality/types` reads them: `get_function`, `get_functions`, `get_custom_types`, `get_aliases` and `get_constants` give the items of one module, `has_public_type` says whether the public API has a type, and `walk_named_types` gives each named type inside a type.
3. Find the place of a finding in the syntax tree, as other rules do. `get_module_name` gives the module, and the module is the key of the types.
4. Test it with a sample that compiles, as [the testing rules guide](testing-rules.md#test-a-rule-that-reads-types) shows.

The types are only those of the public API. A private function, a hidden module and an item with `@internal` are not in them, so the rule cannot check them. The types are those of one target, the `target` of `gleam.toml`. The run asks the compiler only when a rule that reads types is on. When the package does not compile, the run stops with exit code 2 and the error of the compiler, and such a rule does not run. `validate_rules` does not run the examples of such a rule, because a lone example is not a package.

## Add your rules to your standards

Give your rules to your standards with `add_rule`, in the file that `init` wrote, `dev/our_standards.gleam`: import the rule, and add one `add_rule` line, as [Choose the rules of your team](choosing-rules.md#try-one-rule) shows for an optional rule. Run it with `gleam run -m our_standards`. Your rules get the same severities, include and exclude patterns, `nolint` comments, `explain`, reporters, SARIF and exit codes as the optional rules.

## How a rule works

`create_rule` makes a rule from its name in the form `Department.Name`, a description, and its check. It starts at error severity, with the input `EachFile`, and covers every file. It has no link, no why and no examples until you set them. The `set_` functions change it, as the [configuration guide](configuration.md#the-rules) shows. The optional rules and your own rules are the same type and run the same way.

A setting is a labelled argument of the function that makes the rule. `create_int_setting` describes a whole-number setting once: its name, a description, its default and its least value. The function gives the argument to `set_int`, and the check reads it back with `get_int`. So `explain` and SARIF show the value that the check uses. A value below the least value stops the run with exit code 2. A check that reads a setting that the rule never set gets the default of the setting, and `explain` does not list that setting.

The check is `OnModules(find)`. The function `find` gets `Files` and the `Settings` of the rule, and returns one `Finding` for each problem. `get_files` gives the files of the call. For one file:

- `get_path` gives the path.
- `get_module_name` gives the module name as an `import` writes it (`src/shop/cart.gleam` is `shop/cart`).
- `get_kind` gives `Source`, `Test` or `Dev`, from the first `src`, `test` or `dev` folder of the path.
- `get_source` gives the text.
- `get_syntax` gives the glance syntax tree, where each node has its span.

A check makes a finding in one of two ways:

- `create_finding(file, at: span, message: text)` reports bytes of the file, such as the span of a node.
- `create_line_finding(file, line: number, message: text)` reports a whole line. The first line is line 1.

A check always reads a list of files, so it never expects exactly one file. The input says which files one call of the check gets:

- **`EachFile`**: one call for each file, with that one file. The optional rules use it.
- **`AllFiles`**: one call, with every file of the package. Use it for a check that needs them all, such as public code that nothing uses, or a module with no test.

Each `Finding` names the `File` that it belongs to. So the line, the column, the severity, the excludes and the `nolint` comments work the same for both inputs. Only a run makes `Files` or a `File`, so a finding can only name a file that the check got. A finding at a place that is not in its file is an error, `PlaceOutsideFile`, and the command reports it with exit code 2: a line that the file does not have, or bytes past the end, an end before the start, or a start or an end inside a UTF-8 character. The error names the rule, the file and the place, and the run checks the other files. So a rule with a wrong place cannot hide a problem.

## What an AllFiles rule sees

- **The whole package, whatever the paths of the run.** When such a rule is on, the command reads every Gleam file under the package root. So a rule such as "nothing uses this" never answers from a part of the package. The paths of the run, from the command line or the standards, choose only which files report problems.
- **Not the files that the `exclude` of the run covers.** The `exclude` of the run takes a file out of the package. Use it for files that are not part of the package, such as fixtures that do not parse. The rule does not see those files, so a function that only an excluded file uses can look unused.
- **The files that the `exclude` of the rule covers.** The `exclude` of a rule only stops the rule from reporting in those files. The rule still sees them.
- **Nothing, when a file does not parse.** If a file of the package cannot be read or parsed, the run reports it and exits with code 2, and no `AllFiles` rule runs. The `EachFile` rules still run on the other files.

With no `AllFiles` rule on, the command reads only the files that it reports on.

`run_rules_on_package(files, rules)` is the same run in the library. It returns a `PackageOutcome`: the `FileOutcome` of each file, and a `RuleRun` for each rule that is on, with the files that its check looked at and the time that it took. Each file is a `CheckedFile`, which reports problems and can name rules that it skips, or a `UncheckedFile`, which `AllFiles` rules see and which reports nothing. A file that cannot be read or parsed gives an error in its `FileOutcome`. `run_rules_on_file` gives every check only the one file.

`run_rules_on_sources(files, rules)` is the same run on code in memory, with a `SourceFile` for each file. The test kit of [the testing rules guide](testing-rules.md) runs on it.

## Common pitfalls

- **A bad name stops the run.** The name must have the form `Department.Name`: two parts or more, split by dots, each made of letters, digits and `_`. A `nolint` comment must be able to name the rule. A name that breaks these rules stops the run with exit code 2.
- **A run takes `ValidRules`.** Every function that runs rules takes the value that `validate_rules` gives, so a rule with a problem cannot run. Check the rules one time, and pass the value to each run.
- **`run_rules_on_file` and your standards.** It runs only the rules that you give it, with their settings. It does not read your standards module, and it does not add the four rules of the exceptions. The command line reads your standards.
- **A check that expects one file.** A check gets a list, also for `EachFile`. Read the list with `get_files`.
- **A forgotten `set_allowed_inputs`.** Without it, a team can run an `AllFiles` rule with `EachFile`. The check then sees one file at a time and gives wrong answers.
- **A setting that the rule never set.** The check gets the default, and `explain` does not show the setting. Call `set_int` in the function that makes the rule.
- **A line number that starts at 0.** The first line is line 1. Line 0 is outside the file, and the run stops for that file.
- **An example with the wrong path.** The path decides the kind. A rule that skips tests finds nothing in an example under `test/`, so the bad source looks unreported.
- **An unused function that is used only in an excluded file.** An `AllFiles` rule does not see the files under the `exclude` of the run. Use the `exclude` of the rule to stop reports and keep the files in view.
- **A file that does not parse.** No `AllFiles` rule runs until the file parses.

## Where to go next

- [Testing rules](testing-rules.md): test your rules on sample code.
- [Configuration and the command line](configuration.md): add your rules to the standards of your package and run them in CI.
- [Exceptions](exceptions.md): turn off your rule on one line, with a reason.
- [All rules](../rules.md): more examples of real checks.
