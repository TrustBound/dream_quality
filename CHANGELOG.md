# Changelog

This file records each notable change to Dream Quality.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.1] - Unreleased

### Changed

- Run the release checks on main in a separate verification job. The publishing job checks the tag and commit again and records the checksum returned by Hex.
- Align dependency ranges with [Rangefinder](COMPATIBILITY.md). The minimums rise for `gleam_json` and `glexer`. The package accepts earlier versions of `glance`, `tom` and the development dependency `gleam_regexp`.

### Fixed

- Allow Git dependencies pinned to a full commit ID on release branches. For pull requests, `Imports.NoGitDependency` uses the target branch. Main still requires Hex, including for development.
- Report an unreadable pull request file even when Git also fails to find the repository. The commit checklist uses the same message the command checked.
- Keep the original filesystem failure when an unreadable target has no enclosing package. In a package the file walk still retries the target and reports its path and reason.
- Verify the empty output of the lines reporter and include the Erlang entry point in the coverage gate.

## [1.0.0] - 2026-12-20

### Changed
- The doc of Naming.ListedVerb says that the rule does not check the
  words in front of the last word of the type, and that a team can
  report such a verb with Naming.BannedFirstWords.
- Docs.ConstantDoc, ConstructorDoc, FunctionDoc, FunctionExample and
  TypeDoc, Tests.TestFileForModule, Modules.NoModuleAndFolder and
  Modules.InternalFolders read which modules are hidden from the line
  `internal_modules` of the `gleam.toml` of each module's package, as
  Gleam does. Before, they took each module under `<package>/internal/`
  as hidden and each other module as public, whatever `gleam.toml` said.
  Modules.InternalFolders takes its folders from the patterns, and its
  message names the folder of the pattern. A package whose
  `internal_modules` differs from the default can get other reports.
  When `gleam.toml` cannot say whether a module is hidden, because it
  is missing or does not parse, or because a pattern has `?`, `[`, `{`,
  `\` or `!`, or a `**` that may or may not match, each of these rules
  gives one problem on `gleam.toml` that names the modules and the
  patterns, and reports nothing else for those modules.
- A check on a branch says so when the copy of the start of the branch
  cannot copy a downloaded package, and does not compare the rules that
  read types with that commit. Before, the copy could lack a file, and
  the comparison ran on it.
- `fix` stops when its first check cannot read or parse a file: it
  writes nothing, lists each such file with the words of a plain check,
  and exits with code 2. Before, it dropped those failures, and could say
  "No fix to make." for a package that it had not read.
- `fix` stops with the path and the cause when its copy cannot read or
  write a file inside a folder of the package or of `build/packages`.
  Before, the copy left such a file out without a word, and the proofs
  ran on a copy that lacked it.
- `validate_rules` and `validate_standards` refuse a whole-number setting
  whose default is below its minimum, with the new `RuleProblem`
  `SettingDefaultBelowMinimum(rule:, setting:, default:, minimum:)`, and
  the command line stops with exit code 2. They check each setting that
  a rule sets with `set_int`; a setting that the rule never sets is not
  checked.
- Breaking: `create_comments(lines, removed:)` is two makers with no Bool:
  `create_removed_comments(lines)` for comments that Git removes, and
  `create_kept_comments(lines)` for comments that Git can keep.
  `create_checked_comments` still finds the fact out when a rule asks.
- Breaking: `add_exception(standards, rule, file:, reason:)` takes the
  rule value, the same value that `add_rule` takes, in place of its name
  as text. A misspelt rule no longer compiles. `validate_standards` still
  refuses, with `ExceptionForUnknownRule`, a rule that the standards do
  not have. Its message now says to add the rule with `add_rule`, or to
  remove the exception.
- Breaking: 11 rule functions are named after their rule, and 7 rules
  have a name that stands alone. The functions: `function_lines` is
  `max_function_lines`, `file_lines` is `max_file_lines`, `bool_fields`
  is `max_bool_fields`, `readme_sections` is `readme_missing_section`,
  `readme_extra_sections` is `readme_extra_section`,
  `release_note_sections` is `release_note_missing_section`,
  `required_footers` is `required_footer`, `empty_commit_sections` is
  `empty_commit_section`, `branch_prefixes` is `branch_prefix`,
  `order_in_file` is `part_order` and `name_words` is `max_name_words`.
  The rules: `Functions.MaxLines` is `Functions.MaxFunctionLines`,
  `Files.MaxLines` is `Files.MaxFileLines`, `Git.BranchName` is
  `Git.BranchPrefix`, `Modules.Order` is `Modules.PartOrder`,
  `Imports.Forbidden` is `Imports.ForbiddenImports`, `Files.Necessary` is
  `Files.NecessaryFiles` and `Naming.MaxWords` is `Naming.MaxNameWords`.
  Move the lines of a baseline with `baseline rename OLD NEW`, and change
  each nolint line that names an old rule by hand:
  `Exceptions.UnknownRule` reports it.
- A failure to read a file, to run a program or to parse a text no longer
  becomes a default answer. The run names the path or the command and the
  cause, as a diagnostic, an error of the command, or an exit code of 2.
  This covers `fix`, the reader of public types and the test kit, the
  baseline and the comparison with the base branch, `hook install` and
  `hook remove`, `init`, `numbers`, the documents, the walk of texts, the
  checklist, `changed`, and the reader of commit messages. A value that
  is not there (a file, a setting of Git, a commit) is still a stated
  case, such as "no `MERGE_HEAD`" or "no `core.hooksPath`".
- `TypesError` has six new constructors: `PackageFileUnreadable`,
  `ConfigUnparseable`, `TargetNotText`, `DependenciesNotTable`,
  `SampleUnwritten` and `ManifestLeft`.
- `ExampleUnparseable` has a third field, `cause: glance.Error`, and its
  message names the error of the parser.
- `SampleError` has a new constructor, `EditOutsideText`: a fix with an
  edit whose span is not in the text of its file. `get_fixed_source`
  returns it, and `fix` writes nothing and names the file, where before
  both stopped with a crash.
- A full run in a branch that cannot read a file of the package to tell
  whether the branch changed the rules stops with the cause and exit
  code 2, as `check` does.
- A run in a branch whose start has a module of the rules that does not
  parse goes on: it counts the rules of the branch as changed and prints
  one line with the words of the parser. A module of the rules of the
  branch that does not parse still stops the run with exit code 2.
- `fix` looks at each step of the path of a fix once. An edit under a
  folder that it cannot read stops the run with the cause.
- `hook remove` ends with the exit code 2 when it could not read or
  delete a file.
- `fix` names the `manifest.toml` of the package when it does not parse,
  or when its `packages` is not a list, and stops with exit code 2. Before,
  it said that the package does not build.
- `fix` resolves a path dependency whose key is dotted, such as
  `money.path = "../money"`.
- The fix of `Lint.NoEcho` finds the comments of the code with the lexer,
  so the text `//` in a string or a label no longer stops the fix.
- `Modules.HiddenOutsideInternal` and the rules of dependencies report a
  `gleam.toml` with no `name`, or with a value of another type in
  `internal_modules`, `dependencies`, `dev-dependencies` or
  `dev_dependencies`: "the rule cannot read gleam.toml, so it cannot
  check it", with the key. Before, each rule passed the file.
- `validate_rules` and `standards.validate_standards` return `ValidRules`
  when the rules can run, in place of `Nil`. Each function that runs rules
  takes `ValidRules` in place of `List(Rule)`: `run_rules_on_file`,
  `run_rules_on_file_at`, `run_rules_on_package`, `run_rules_on_sources`,
  `run_typed_rules_on_package`, `run_typed_rules_on_sources`,
  `run_rules_on_messages` and `run_rules_on_repository`. Only
  `validate_rules` makes the value, so no run starts with a rule that has a
  problem. Before, these functions ran rules that were never checked.
- `standards.validate_standards` checks every rule that the run gets, the
  two rules of the checklist boxes too. Before, it checked only the rules
  that `add_rule` gave, and the run used the rules of the boxes unchecked.
- `modules.get_internal_allowance` and `modules.get_internal_callers`
  return `Result(_, RuleProblem)`: the `SettingValueUnknown` of a value
  that is not a choice, or of a rule without the setting. Before, they
  gave `OpaqueTypeAccess` and `AnyPackage` for any other text.
- `Api.NoInternalAttribute` holds its settings `allow` and `callers` as
  settings of choices, and `validate_rules` refuses any other value, also
  one that a team set by the name of the setting with `set_texts`. Before,
  the rule ran with the default for a misspelled value.
- `set_texts` keeps the kind of the setting that the rule holds under the
  name, so a value set by the name is checked as the rule declared it.
- The Git rules hold their settings of one choice as settings of choices,
  and `validate_rules` refuses any other value, also one that a team set
  by the name of the setting: `type_case`, `scope`, `breaking_mark` and
  `first_letter` of `Git.CommitTitle`, `token_case` of `Git.RequiredFooter`,
  `footer` of `Git.BreakingChangeFooter`, `free_type_case` of the rules of
  the commit template, and `path_case` of `Git.ForbiddenFiles` and
  `Git.ForbiddenFilesIgnored`. Before, a misspelled value ran as the
  default. `required_footer` declares `token_case` with the default `any`.
- The setting `places` of `Functions.ClientPlace` is now `place`, one
  choice of `first`, `last` or `both` (the default). By the name, write
  `place` as `["both"]` for `["first", "last"]`, `["first"]` for
  `["first"]` and `["last"]` for `["last"]`. `set_client_place` writes the
  new form, and `code.get_client_place` returns
  `Result(ClientPlace, RuleProblem)`. Before, any other list ran as both.
- `tests.get_optional_sections` and `tests.get_joined_sections` give the
  sections that a team set by the name of the setting, the sections that
  the check reads. Before, they gave none.

### Added
- `format_input`, `format_message_kind` and `format_reported_place`: the
  words of the tool for an input, a kind of message and a reported place,
  as `format_setting_value` gives them for a setting. A team that reads a
  `ValueChange` or writes its own message for `PlaceOutsideFile` gets the
  same words as the reports of the tool, which use these functions too.
- `Naming.ListedVerb`, from `listed_verb(verbs:, named_types:)`: each
  function of `src`, public or private, starts with a verb of the table
  of the standards, or is named as the value that it gives. The verbs are patterns from the
  standards, such as `create_*` and `*_to_*`; the tool has none of its
  own. A name with no listed verb is reported when the tool is sure that
  the function gives a `Result`, an `Option`, a `List`, a tuple or a
  function, that its name does not end with the last word of its type
  (and the type is not on `named_types`), or that another function of the
  package gives the same type with a verb. The general maker of the type,
  a verb with the name of the type as its noun such as `create_rule`, does
  not count, and neither does a function whose first parameter has the
  type that it gives, such as `set_why`. Type aliases, types of other
  packages, renamed imports and type variables are left to a reader.
- `ValidRules`, with `get_valid_rules` to read the rules of a run and
  `set_rules_off` to turn rules off and keep the value valid.
- `create_choice_setting`, a setting that holds one text of a fixed list,
  and the `RuleProblem` `SettingValueUnknown` for a value that is not one
  of its choices.
- The code of Dream Quality follows the Dream rule set of
  `dream_standards`. The public functions of the API for rules of messages
  and of the Git rules have a doc example each, from a tested snippet.
  `AGENTS.md` and the checklist of a pull request hold every rule and
  every item of that rule set.
- `Tests.NoHiddenCode`, from `no_hidden_code()`: a test uses only the
  public API. It reports a test that imports or uses an item with
  `@internal`, by name or by the alias of its module, a constructor of a
  type with `@internal` in an expression, a record update or a pattern,
  and `@external(erlang, ..)` into a module or an Erlang file of `src`
  that Gleam hides.
- `Api.NoInternalAttribute`, from `no_internal_attribute(allow:)`:
  `@internal` is only for an item that must stay in the module of an
  opaque type. It reports `@internal` in a hidden module, where it does
  nothing, and with `NoInternal` each other `@internal`. With
  `set_internal_callers(OwnPackageOnly)`, it also reports an item that can
  move to a hidden module with no import cycle, and a function or a
  constant that only tests use.
- Both rules take the hidden modules from the line `internal_modules` of
  `gleam.toml`, or `<package>/internal` and the modules under it without
  the line. A pattern that they cannot read leaves a module in doubt, and
  a doubt is no report.
- The check `OnModulesAndTexts(paths:, find:)`: a rule reads all modules
  with their syntax and the texts that `paths` names, such as
  `gleam.toml`, in one call. Its findings are about modules, and its input
  is always all files.
- Each program that the tool starts, such as Git or `gleam`, runs with
  no variable of Git that points at a repository, such as `GIT_DIR` from
  a hook. The tool asks Git for the list of those variables one time for
  each run, and not one time for each program. A check of a small
  package asked 6 times before.
- `Tests.ArrangeActAssert` reports a test with a section line, such as
  `// Act`, missing, two times, out of order, or with no statement under
  it. `set_optional_sections` makes a section optional, and
  `set_joined_sections` lets neighbouring sections share one line, as
  `// Act and Assert`. The tests of Dream Quality follow the rule.
- `Lint.NoAnonymousLogic` passes a body only when it is one call of a
  named function on plain values: names, literals, fields, constructors,
  record updates, lists, tuples and function values. It now reports a
  call in an argument, as `fn(x) { f(g(x)) }`, a call before a pipe, as
  `fn(x) { g(x) |> f }`, and a pipe of two steps. Its message says to
  move the body into a named function that takes each value that it
  needs as a parameter.
- The run flag `--base=BRANCH`: a full run, `check` and `changed` compare
  with this base branch, in place of the base branch of the standards,
  such as the base of a pull request. It wins over `set_base_branch` for
  that run. An empty value, a second `--base`, or `--base` with `fix`,
  `explain`, `baseline` or `message` stops the run with exit code 2. A
  base that is not a branch and not a branch of `origin` stops `check`
  with exit code 2, and the message names `--base`. The workflow
  `standards.yml` gives the base of the pull request with it.
- `set_message_kinds` sets the kinds of message that a rule of messages
  reads, such as a title rule of a team that squashes, which reads the
  title of the pull request too. An empty list stops the run with exit
  code 2 (`NoMessageKinds`). A change of the kinds of a rule of a package
  shows as `kinds: a -> b`, and `--config` lists the kinds of each rule
  of messages.
- The reporters print the better text of a problem of messages, such as
  a title with each certain repair, on a line `Better:` below the problem.
- `Functions.BoolPrefix` (`bool_prefix(prefixes: ["is_"])`): a function
  whose name starts with a listed prefix writes its return type, and the
  type is `Bool`. It reads the written type, so an alias of `Bool` gets a
  report.
- `Functions.WrittenReturnType` (`written_return_type()`): each public
  function writes its return type.
- `Functions.ClientPlace` has the setting `places`, with
  `set_client_place` and `get_client_place`: `FirstOrLast` (the default),
  `FirstOnly` or `LastOnly`.
- The run flag `--all`: a full run, `check` and `changed` also list each
  problem that the baseline records, below the line `Baseline:`. It sets
  the shown problems of the result to `AllProblems`, the value of
  `set_shown_problems`, which the terminal and the agent output now read
  too. It changes no exit code and writes nothing; `fix`, `explain`,
  `baseline` and `message` refuse it.
- Checks of the repository: the check `OnRepository(ignore_paths, find)`
  gets the files that Git tracks in the package, the files that the
  commits of the branch added, and which of some paths Git ignores, in
  `RepositoryFiles`. The run reads Git only when such a rule is on, and
  outside Git it runs none of them and says why. `create_repository_files`
  makes the files for a test, and `run_rules_on_repository` runs the rules
  on them.
- The rules `Git.ForbiddenFiles` and `Git.ForbiddenFilesIgnored`, in
  `dream_quality/rules/git`: a secret file in Git, such as `.env` or a key,
  a secret file that the branch added and deleted, since it stays in the
  history, and a pattern of secret files that Git does not ignore. Both
  take the same `ForbiddenPaths`, from `create_forbidden_paths`, with
  allowed patterns and a choice of case.
- `Lint.NoCopiedFunction` has the setting `min_body_nodes`
  (`no_copied_function(min_body_nodes: 12)`): it compares two functions
  only when each body has at least that many nodes of the syntax tree.
  Its message gives the count and states only that the two functions are
  the same. docs/rules.md shows six pairs with their counts, and a pair
  that the rule reports though it is two facts.
- The run flag `--config`: the terminal and agent reporters show the final
  settings of each rule that ran (severity, include, exclude and each
  setting), the package of a rule that the team changed with the value in
  the package of each changed part, and the rules that are off.
  `report FILE --config` shows them for a saved result.
  `result.set_settings_listed` and `result.is_settings_listed` carry the
  flag to a reporter of the team.
- Rules that read types: the check `OnTypes(find)` gets the types of the
  public API from `gleam export package-interface`, in the module
  `dream_quality/types`. The run asks the compiler only when such a rule
  is on, and stops with exit code 2 and the error of the compiler when the
  package does not compile. `check` asks it for the commit where the
  branch began only when a problem must be judged. When the code of that
  commit does not compile, each problem of these rules that has its line
  counts as old, the other rules compare as before, and the state
  `DocumentTypesNotCompared` says why; a problem with no line still stops
  the run with exit code 2. The test kit compiles the sample of such a
  rule. `is_types_check` says whether a rule reads types.
- The rules `Api.NoFunctionResult`, `Api.NoTextError`, `Api.NoNilError`,
  `Api.NoHiddenType` and `Api.SharedError`, in `dream_quality/rules/api`.
- The rules `Lint.NoDroppedError` and `Lint.NoInspectedError`, in
  `dream_quality/rules/errors`: a function of `gleam/result` or
  `gleam/option` that drops an error of a known type, and
  `string.inspect` of such an error, after a direct call to a public
  function of the package.
- The SARIF log lists the fixes of each result, with their safety and
  their edits, and `report` shows them again.
- The version of the property bags of the SARIF log is 4. Each result
  keeps its `suggestion` and its `part`, each rule keeps its `guidance`,
  its `partGuidances` and the `package` that it comes from, and the run
  keeps its `shownProblems`. So `report FILE` shows the same text as the
  run. `report FILE` stops with exit code 2 for a log of another version:
  save the log again with the new version.
- The package of a rule: `result.set_fact_package` and
  `result.get_fact_package`. The SARIF log keeps it, so `report FILE
  --config` names it as the run does.
- `--save-result=<file>` writes the SARIF log of a full run, `check` or
  `message`. `report <file>` shows that log again with any reporter, and
  runs no rule and reads no source file. So a later CI job, which must not
  run the code of a pull request, can show the result.
- The reporter `github` gives the requests of a check run of the Checks
  API, with at most 50 annotations in each. A workflow sends them. The
  summary lists each problem as escaped text, and says how many it left
  out at the limit of 65,535 characters.
- `numbers <folder>` adds the numbers of the commit to `history.jsonl`
  and writes the page `README.md`, for the branch `standards-reports`. A
  commit that already has a line changes nothing, and a run that stops
  gives a line "Not measured".
- Three workflows: `Standards` checks each pull request and saves the
  result, `Standards report` shows it as a check run, and `Standards
  numbers` saves the numbers of each merge to `main`. The guide "CI and
  pull requests" shows them.
- `report` refuses a log with an absolute path, or a path that leaves the
  repository.
- `--numbers` shows the problems of each rule, the files with none and
  their percentage. `check` on a branch also gives the numbers of the
  commit where the branch began, such as `27 -> 24 problems`, and says why
  when it cannot know them. The SARIF log keeps both, and so does the
  summary of the `github` reporter.
- The `sarif` and `github` reporters give paths from the root of the Git
  repository, also for a package in a folder of it. The SARIF log keeps
  the folder in its properties, so `report` shows the paths of the run.
- The baseline: `standards.set_baseline` names a folder that holds the
  problems that a team accepts. A run fails only when a file, place and
  rule have more problems than lines. A full run writes the folder when
  each problem is recorded. `baseline record <rule>` accepts the problems
  of one rule, and `baseline rename <old> <new>` carries the lines of a
  file, a definition or a rule to its new name. The run names each place
  of the baseline that is gone. `result.get_recorded_problems` and
  `result.get_gone_places` give them, and `DocumentKept` says that the
  run did not change the baseline. See the guide "The baseline".
- `check`, the run for CI: it writes nothing, and compares with the commit
  where the branch began on the base branch. A problem that the branch
  added fails, and so do lines of the baseline that the branch made old.
  A problem or a line from before the branch is told, and does not fail.
  A branch that changes the rules gets a strict check, in which each
  problem and each line must match, and `STANDARDS.md` and `rules.jsonl`
  must be up to date. With no base commit, `check` stops with exit code 2.
  `standards.set_base_branch` names the base branch, `main` by default.
  `result.get_old_problems`, `result.get_stale_lines` and
  `result.is_strict` give what the check found.
- `check` fails for a problem whose line the branch removed: the commit
  where the branch began has the line, and the branch does not. A move
  that Git proves carries its line, so it still passes. `check` also fails
  for a small file of the baseline with the conflict signs of Git, with
  the new state `DocumentConflicted`. In a branch, signs that the file had
  where the branch began are told, and do not fail.
- The tool runs Git and Gleam without the variables that tell Git which
  repository to use, such as `GIT_DIR`. So `check` in a Git hook of a
  linked worktree gives the same result as by hand.
- A file of the standards or of the baseline whose only difference is its
  line ends, such as `\r\n` from Git on Windows, is up to date. A full
  run does not write it, and `check` does not fail for it.
- With the root `.`, no message prints `./` before a path.
- A full run in a branch judges each problem as `check` does, and writes
  no line for a problem from before the branch. A problem that the branch
  added, or whose line it removed, fails, and the baseline stays as it is.
  With no Git, or no commit where the branch began, each problem with no
  line fails, and the state `DocumentNotCompared` says why.
- `--git-dir=<folder>` and `--package-path=<path>`, for Git hooks: a full
  run or `check` of a copy of the package outside the repository compares
  with the branch of that Git folder. During a merge that is not committed
  yet, the commit where the branch began counts each branch that comes in.
- `hook install` writes Git hooks that check each commit with the staged
  files and the staged rules. A new problem stops the commit, and a repair
  puts the new baseline in the same commit. The `pre-push` hook says when
  CI will fail. A hook that is there already, and the folder of
  `core.hooksPath`, stay as they are: the output shows the line to add.
  `--module=<name>` names another module of the standards. `hook remove`
  deletes only the files that `hook install` wrote. See the guide
  "Git hooks".
- Each package of a repository keeps its own hooks: a commit checks the
  packages that have a staged file, and the rules of messages of each
  package. With more than one package, each report starts with the name
  of its package. The checklists show together, with one question. `pre-push`
  checks each pushed branch with its name on the remote, from the start of
  the branch. `hook remove` removes only its package, and the last one
  removes the hooks and the private folders.
- When the run of the pre-commit hook stops with exit code 2, for example
  for a wrong setting or a missing path, the hook shows the report, says
  that the commit is not checked, and lets the commit go on at once.
- When the private copy of the staged files does not build, the
  pre-commit hook says so, says that the code or the copy is wrong, and
  shows the first error of Gleam. The commit goes on, and CI checks it.
- `--head=<commit>` judges another commit than `HEAD`, and `message
  --tree=<id>` reads the staged files from a tree.
- A later commit can cover a problem of an earlier commit with
  `Nolint: Rule <commit> -- reason`.
- A full run and the hooks in a repository with no base branch judge as
  on the base branch, and say why; only `check` stops with exit code 2.
  A full run then reads no commit, and a note says so.
- The first commit of a repository is checked as a run with no base
  commit. With no branch checked out, a full run leaves out the rules of
  the branch name, and a note says so: `result.get_notes`.
- `--hook-lines=<file>`, only for the hooks, writes the files of the standards that a complete
  run wrote, so that a hook knows that the run gave an answer.
- Rules of messages: `OnMessages(kinds, find)` checks commits, merge
  commits, fixup commits, the name of the branch and pull requests, with
  the types `MessageKind`, `Message` and `MessageFinding`. A full run and
  `check` read the commits that the branch adds and the branch name from
  Git. `--commits=<range>`, `--branch=<name>` and `--pull-request=<file>`
  give them in CI. A line `Nolint: Rule -- reason` in a message is an
  exception. The baseline keeps no problem of a message.
  `run_rules_on_messages`, `get_message_kinds` and
  `create_message_finding` give the same in the library. See the guide
  "Writing rules".
- `message <file>` checks one commit message, cleaned as Git cleans it.
  `hook install` also writes the `commit-msg` hook, which runs it.
- The checklist: `ByReader(steps, good, fix)` makes a rule that a person or
  an agent checks. `standards.set_checklist_moment` puts the checklist in
  the pull request, the default, or at each commit. In the pull request, a
  full run writes it into the template of `set_checklist_template`, and
  the rules `Checklist.MissingBox` and `Checklist.OpenBox` fail a box that
  is missing or open. At each commit, the `commit-msg` hook shows the items
  that fit the staged files, and asks for the line `Checklist: done`.
  `explain`, SARIF and `STANDARDS.md` show the steps. See the guide
  "Writing rules".
- A baseline that the run cannot read shows the diagnostic, and the number
  of problems that the run did not compare, in place of each problem. The
  state `DocumentUnread` gives that number.
- `result.get_rule_numbers` gives the count of problems of each rule, and
  the files that it looked at with the files that have none.
  `result.get_percent` gives the percentage, rounded down, so `100` means
  no problem. A file with an exception counts as a file with a problem.
  A rule that reads only the paths of the package gets no percentage,
  because the run does not know the paths that it names.
- A check of texts counts each file that it reported and that does not
  exist as a file that it looked at.
- The lines of the baseline follow a moved function when Git proves the
  move: the old place is gone, and exactly one definition now has the
  same code as the old one in Git, except for its own name. The code is
  compared as tokens, with no white space and no comments. Each use of
  the own name, also a call of itself, counts as one sign on both sides.
- The files of the standards: `standards.set_document` names a Markdown
  file that each full run writes from the rules, between
  `<!-- dream_quality:start -->` and `<!-- dream_quality:end -->`.
  `standards.set_agent_document` names a file, such as `AGENTS.md`, where
  each full run keeps the section for agents of the package, between
  `<!-- dream_quality:agents:start NAME -->` and
  `<!-- dream_quality:agents:end NAME -->`: what to do, the command that
  checks, one line for each rule that the tool checks, and each rule that
  no tool checks with its steps. A setting longer than 120 characters goes
  below its rule as a list; `set_ordered` marks a setting of texts whose
  order is its meaning, and its list is numbered: the levels of
  `Imports.DependencyLevels`, the parts of `Modules.PartOrder` and the sections
  of the rules of the README and of the notes of a release. Packages can share one file, such as
  `../AGENTS.md`, and a run changes only the section of its package. The
  text of the team around the markers stays. A file with no markers stops
  the run with exit code 2. `check` tells when a file is out of date, and
  fails for it only in a branch that changes the rules.
  A run with `--only`, `fix` or a diagnostic writes nothing, and
  `run_standards` writes nothing. `init` writes a `STANDARDS.md` and an
  `AGENTS.md` with their markers, and the lines `set_document` and
  `set_agent_document`; it does not change an `AGENTS.md` that is there.
  `result.get_document_states` says what the run
  wrote, and the terminal and agent reporters say it: "was written" for a
  file or a folder of the baseline that was not there (`DocumentCreated`),
  and "was updated" for one whose text changed. The command in the section quotes a folder
  that has a character a shell reads, such as `cd 'two dir' && ...`.
- `get_examples` reads the examples of a rule. `Example` is now a record
  with `path`, `bad` and `good`.
- The engine: the opaque `Rule`, made by `create_rule(name:, description:,
  check:)`. `set_severity`, `set_input`, `set_allowed_inputs`, `set_include`,
  `set_exclude` and `set_name` change it. `set_name` gives a copy of a rule
  a name of its own, so a package can run one rule more than once with
  different settings, severities and files.
- The check of a rule: `OnModules(find)`, where `find` gets `Files` and the
  `Settings` of the rule and returns findings. `get_files` gives each
  `File`, and `get_path`, `get_module_name`, `get_kind`, `get_source` and
  `get_syntax` read it. The kind is `Source`, `Test` or `Dev`, from the
  first `src`, `test` or `dev` folder of the path.
- The opaque `Finding`, made by `create_finding` at a span or by
  `create_line_finding` on a line. A finding at a place that is not in its
  file is the error `PlaceOutsideFile`.
- Fixes: `add_fix` gives a finding a `Fix(title:, safety:, edits:)`, where
  each `Edit(path:, span:, text:)` puts a text in place of the bytes of a
  span. The safety is `Safe` or `Unsafe(because:)`. A `LintReport` holds
  the fixes of its problems as `ProblemFix` values. A problem that a
  `nolint` comment covers has no fix.
- The word `fix`: it makes the safe fixes in a copy of the package, in
  rounds, until a run finds no fix. It writes the changed files only when
  the copy compiles with no new warning, has the same compiled code and the
  same public interface, has no rule with more problems in a file, and has
  the same comment lines, and when the tests of the copy pass. `--show`
  writes nothing, `--rule=RULE` makes the fixes of one rule, `--unsafe`
  also makes the unsafe fixes, and `--allow-uncommitted` writes to files
  that Git has not committed. An edit goes to the file that it names, and
  a fix writes all its edits or none. In the copy, each path dependency
  names its real folder. The proofs build for Erlang, so `fix` holds a file
  with code that the Erlang build leaves out, and needs the Erlang target.
  It writes nothing when a file changed after the copy.
- The fixes of `Modules.PartOrder` and `Imports.NoNeedlessQualification`.
- `fix` keeps each fix that passes when another fails: it tries the groups
  of files in halves, writes the groups that pass, and lists each group
  that fails with its reason, its rules, places and titles. When a fix
  fails a proof of the compiler, it says that the fault is in its rule.
  When the tests fail with a group of fixes, it runs them again with no
  fix, says which of the two it found, and prints the output of
  `gleam test` with no terminal codes. When the tests fail with no fix
  too, it stops after the first try. Then it exits with code 1.
- `fix --rule=RULE` refuses, with exit code 2, a name that no rule of the
  standards has, a rule that is off, and a rule whose problems have no
  fix. A run that makes no fix says nothing about the proofs.
- `Suggestion`, a fix that a person picks: `fix` lists the suggestions,
  and `fix --choose=PATH:LINE:NUMBER` makes one. `fix --recorded` also
  fixes the problems that the baseline records.
- A fix can change a text file. A safe fix of Markdown changes only the
  text outside its code, and a fix of `gleam.toml` must be unsafe. A fix
  of a finding at a line or on a whole file, such as a finding of a text
  rule, is kept.
- `RunResult` carries the fixes of its problems: `result.get_fixes`. A run
  says how many problems have a fix and which command makes it, and the
  agent reporter shows each fix.
- The word `changed` checks only the files that differ from the commit
  where the branch began, inside the paths of the standards.
- The guide "Editors", for the quickfix list of Neovim.
- A safe fix of `Docs.GuideContents`: a list of contents with a link to
  each `##` section, with the anchors that GitHub makes. `dream_snippets`
  is now a dependency, for those anchors. The list of all rules has the
  column Fix.
- An unsafe fix of `Lint.NoEcho`: `echo` goes, and its value stays.
- When two fixes change one place, `fix` makes the first, and the next
  round takes the other. It holds the file only when the same two fixes
  meet again.
- When `fix` stops after 20 rounds, it names the rules of the last two
  rounds.
- A safe fix of `Docs.ReadmeSectionOrder`. The proof of a Markdown fix
  lets a fence, code, HTML or a comment move, and each stays byte for byte.
- `get_fixes` and `get_fixed_source` in the test kit, and the sample errors
  `NoSuchFile` and `EditsOverlap`.
- A link, a why and examples on a rule: `set_link`, `set_why` and
  `set_examples` with `create_example(path:, bad:, good:)`. `get_link` and
  `get_why` read them back.
- Rule settings in Gleam: a setting is a labelled argument of the function
  that makes the rule, such as `no_nested_case(max_depth: 2)`. The rule
  stores it with `set_int`, and the check reads it with `get_int`, so
  `explain` and SARIF show the value that the check uses.
  `create_int_setting` describes a setting: its name, description, default
  and least value.
- Rule input: `EachFile` or `AllFiles`. `run_rules_on_package` reads and
  parses every file first, then runs the rules. It returns a
  `PackageOutcome`: the `FileOutcome` of each file, and a `RuleRun` for
  each rule that is on, with the files that its check looked at and its
  time. A file that cannot be read
  or parsed stops the `AllFiles` rules. The command reads the whole package
  when an `AllFiles` rule is on, so the paths of a run choose only where
  the run reports problems. The `exclude` of the run takes files out of the
  package. The `exclude` of a rule only stops the rule reporting in those
  files.
- `run_rules_on_file` and `run_rules_on_file_at` run rules on one file.
- `run_rules_on_sources` runs rules on code in memory, with a `SourceFile`
  for each file, through the same steps as `run_rules_on_package` after the
  files are read.
- The test kit, `dream_quality/sample`: `create_sample` and `add_file` make
  sample code, `run_rule` runs one rule on it the same way as the command
  with `--only`, and `validate_problems` compares the problems with the
  problems that a test expects, made by `create_expected_problem` and `set_path`.
  A test states a place by the code where the problem starts. A rule that
  did not run is a `SampleError`, never an empty list. `format_mismatch`
  and `format_problems` give the text for a test report. The tests compare
  the kit with the command on the same files.
- `dream_quality/standards`: the settings of a whole run as a Gleam value,
  `Standards`. `create_standards()` starts with the four rules of the
  exceptions, and no rule that checks the code. `add_rule`,
  `set_rule`, `set_paths`, `set_exclude` and `set_warn_fails` change it.
- `dream_quality/command`: `run_command_line(standards)` is the whole command
  for the module of a package in `dev/`. `run_standards(standards)` runs
  the same check in a program and gives the `RunResult`. It prints nothing
  and does not end the program.
- `validate_rules`: two rules with the same name, a name that does not
  have the form `Department.Name`, a setting below its least value, a
  input that the rule does not allow, a link that is not a URI of RFC
  3986, and an example that the rule gets wrong, checked before the run reads a file. The command reports each
  one, and a pattern that matches no file of the package, with exit code 2.
- A run that checks nothing does not look clean. No Gleam file to check,
  and a rule that is on but covers no file of the package, are diagnostics
  with exit code 2. On a part of the package, a rule that covers no file
  of that part is correct.
- A run with no rule that checks the code stops with exit code 2, and says
  how to add the first rule.
- Optional rules, which no run has until a team adds them:
  - `dream_quality/rules/code.no_nested_case`: `Lint.NoNestedCase`, a `case`
    more than `max_depth` levels deep.
  - `dream_quality/rules/code.no_error_discard`: `Lint.NoErrorDiscard`, in a
    `case` directly on a call, a pattern that drops the reason of an
    `Error`: `Error(_)`, `Error(_reason)`, or a `_` next to `Ok(..)` when
    no pattern names `Error`. A `case` on a name, and a module with its own
    `Error` or `Ok` constructor, get no report.
  - `dream_quality/rules/code.few_parameters`: `Functions.FewParameters`, a
    function with more than `max_unlabelled` parameters without a label.
  - `dream_quality/rules/names.no_module_prefix`: `Naming.NoModulePrefix`, a
    public function in `src` whose name starts with the last segment of the
    module path and has no `_to_`.
  - The rules of the code, in `dream_quality/rules/code`: `Lint.NoPanic`,
    `Lint.NoTodo`, `Lint.NoEcho`, `Lint.NoLetAssert`, `Lint.NoAssert`,
    `Lint.NoAnonymousLogic`, `Lint.NoKeptCapture`,
    `Lint.NoHiddenUnusedParameter`, `Functions.FewPaths`,
    `Functions.MaxFunctionLines`, `Files.MaxFileLines`, `Lint.BannedCalls`,
    `Lint.NoCopiedFunction`, `Types.MaxBoolFields`, `Types.NoPairedOptions`,
    `Functions.NoFixedOption`, `Functions.NoFixedText` and
    `Functions.ClientPlace`. A limit or a list is a setting with no default.
  - The rules of names, in `dream_quality/rules/names`:
    `Naming.NoPropertyWithoutGet`, `Naming.BannedWords`,
    `Naming.BannedFirstWords`, `Naming.NoGetFromStorage` and
    `Naming.MaxNameWords`.
  - The rules of doc comments, in `dream_quality/rules/docs`:
    `Docs.ModuleDoc`, `Docs.FunctionDoc`, `Docs.TypeDoc`,
    `Docs.ConstructorDoc`, `Docs.ConstantDoc` and `Docs.FunctionExample`.
  - The rules of modules and imports, in `dream_quality/rules/modules`:
    `Modules.PartOrder` with the type `FilePart`, `Modules.NoModuleAndFolder`,
    `Modules.InternalFolders`, `Imports.NoNeedlessQualification` and
    `Imports.ForbiddenImports`.
  - The rules of tests, in `dream_quality/rules/tests`:
    `Tests.NoLostAssertion`, `Tests.NoComparedBool`,
    `Tests.OneMatcherPerFile` and `Tests.TestFileForModule`. The functions
    and the types of the test package are settings.
- `nolint` comments: a comment on its own line covers the next line of
  code, and a comment after code covers its own line. An unused, unknown,
  reasonless or duplicate exception is a problem of one of four rules:
  `Exceptions.Unused`, `Exceptions.UnknownRule`, `Exceptions.NoReason` and
  `Exceptions.Repeated`. A known name is the name of a rule of the run.
- Exceptions at three levels: `nolint:` covers one line,
  `nolint-definition:` covers one function, type or constant, and
  `nolint-file:` covers the whole file. A definition exception that is
  not before a definition covers nothing, and `Exceptions.Unused` reports
  it. A second exception for a rule that covers a line of the first is a
  problem of `Exceptions.Repeated`.
- `standards.add_exception(rule, file:, reason:)`, with the rule value,
  gives a whole file an exception in the standards, for a file that cannot hold a comment.
  `get_file_exceptions` reads them. `validate_standards` refuses an
  unknown rule, an empty reason, a path outside the root and a repeat.
  `Exceptions.Unused` reports an exception for a file that the package
  does not have, when the run covers its path.
- `set_exceptions_allowed(rule, False)`: the rule allows no exception. A
  comment for it is a problem of the rule itself, and it hides nothing.
  The rule reports each such comment, and `Exceptions.Repeated` none.
  `is_exceptions_allowed` reads the choice.
- `dream_quality/rules/exceptions`: the four rules of the exceptions,
  `no_reason`, `unknown_rule`, `repeated` and `unused`, as rules like all
  others. They are on in each new standards, and `set_rule` with
  `set_severity` changes or turns off one. Each message says what to do.
- Exceptions: a problem that a `nolint` comment covers is an `Exception`
  with its reason, in `LintReport` and in `RunResult`. Each run counts
  them, and `--exceptions` lists them with their reasons.
- `dream_quality/result`: the result of a run as one typed value,
  `RunResult`, with each `RuleResult` (the facts of the rule, files and
  time), each `Problem`
  (rule, severity, place, message and line of code), each `Diagnostic`,
  each `Exception` with its reason, the rules that are off and the rules
  that did not run. `get_exit_code`
  gives the exit code of the run. `RuleFacts` is what a run keeps of a
  rule: its name, texts, severity, `RuleInput`, files and settings, with
  no check. `get_rule_facts` makes it from a rule, `create_rule_facts`
  and the `set_fact_` steps build it, and the `get_fact_` functions read
  it. A run that `report` reads back gives the same facts.
- `dream_quality/reporter`: a reporter is a name and a function of the
  `RunResult`, made by `create_reporter`. `standards.add_reporter` adds a
  reporter of the team. A name holds only letters, digits, `_` and `-`.
  A name that a reporter of the run already has, such as `terminal`,
  `agent` or `sarif`, stops the run with exit code 2 and one message.
  `create_terminal_reporter`, `create_agent_reporter` and
  `create_sarif_reporter` give the three reporters of the tool, so that a
  program can give the result of `run_standards` to `format_result` and get
  the text that the command prints.
- The command line: three reporters. The `terminal`
  reporter puts the problems in groups by rule, with the why of each rule
  one time. The `agent` reporter is short, with the line of code of each
  problem and the exit code. Neither writes color codes. `--reporter=NAME`
  chooses a reporter, `--only=RULE` runs one rule with the rules of the
  exceptions and names the rules that did not run, `--quiet` leaves out the why, and `--times` shows the time
  and the files of each rule. The `sarif` reporter prints one SARIF 2.1.0
  log, the OASIS standard: each rule with its description, why, link,
  severity and settings, each problem with its place, level and message,
  and each diagnostic as a tool notification. A run that did not finish
  has `executionSuccessful: false`. A run that stopped before it checked
  a file shows only its diagnostics, with no count, in each reporter, and
  its SARIF log has no `results`. A run that stopped after it checked a
  part gives the count for that part. Columns count UTF-16 code units, and
  a path is a URI. The tests check each log against the schema of OASIS.
  `--exceptions` lists the exceptions. `explain RULE` prints a rule as the run has it. `--help`
  prints the usage. Exit code 0 means that each rule of the run ran and
  found nothing new, 1 a problem, and 2 that something did not run.
  Diagnostics carry the line and the column where the parser stopped. In
  the text form each problem, each diagnostic and each part of `explain`
  is one line: a line break shows as a space.
- With `--only`, a `nolint` comment for a rule that the run left out is
  neither unknown nor unused.
- `QualityError`, with `FileUnreadable`, `SourceUnparseable` and
  `PlaceOutsideFile`, mapped to `dream_errors.Error` of Dream Errors 2.0.0
  by `quality_error_to_dream_error`. Each error of the engine has its cause,
  which `get_cause` gives, and `get_message` gives its message.
- Rule packages: `create_package(name:, rules:)` makes a `RulePackage`,
  and `add_package` adds all its rules to the standards. A team changes a
  rule of a package with `set_rule`, or turns it off. Nothing is locked.
  Each run shows what the team changed on the `Changed:` line, such as
  `Changed: Lint.NoNestedCase (severity: error -> warn)`, in the terminal
  and agent output, and as `ruleChanges` in the SARIF run.
  `get_setting_changes(rule, from:)` gives each changed part, and
  `result.get_rule_changes` gives the changes of a run.
- An `include` or `exclude` pattern of a rule package that matches no file
  gives no diagnostic. A pattern that the team wrote still does, and so
  only for a rule that is on.
- The check `OnTexts(paths:, find:)`: a rule reads files that are not
  Gleam, such as `gleam.toml`, as a `TextFile` with `get_text_path` and
  `get_text`, and reports a line with `create_text_finding`. A path can be
  a pattern with `*` and `**`. The rule gets a `Texts`: `get_text_files`
  gives the files, and `get_paths` gives the path of each file of the
  package. A rule with no path gets only the paths. `create_file_finding`
  reports a whole file, also one that is not there, at line 0.
  `is_text_check` says if a rule reads texts. A missing exact path, and a
  text that is not UTF-8, has a zero
  byte or has more than 1,000,000 bytes stop the run with exit code 2.
  `get_text_paths` gives the paths of a rule.
- Rules for Markdown: `Docs.FenceLanguage`, `Docs.ReadmeMissingSection`,
  `Docs.ReadmeExtraSection`, `Docs.ReadmeSectionOrder`,
  `Docs.ReleaseNoteMissingSection`, `Docs.LinkText`, `Docs.LinkTarget`,
  `Docs.GuideExample` and `Docs.GuideContents`,
  in `dream_quality/rules/docs`. `Files.NecessaryFiles`
  (`necessary_files(paths)`), in `dream_quality/rules/modules`, reports a
  file, a folder or a pattern that the package does not have.
- `dream_quality/markdown` follows the block rules of CommonMark:
  `parse_markdown` reads quotes, list items, underlined headings, the seven
  kinds of HTML block and link reference definitions, and gives each
  `Heading`, `Fence`, `Comment`, `Paragraph`, `Definition` and
  `OtherBlock`. `get_block_links` gives the links of the headings and
  paragraphs with their lines, also reference links, links over two lines
  and HTML links. `parse_links` reads the inline links of a text, and
  skips links in code and in HTML comments. `get_plain_text` gives the text
  that a reader sees.
- A `Heading` says with `in_container` whether it is inside a list item or
  a quote. The README and release note section rules read only the
  headings at the top level of the document. `Docs.GuideExample` reads the
  language before a comma, so `gleam,ignore` is a Gleam block.
- In TOML, a `#` line inside a multi-line string is not an exception, and
  the dependency rules never take a line inside such a string as a key or
  a header.
- With no paths, a report names a text file with no `./` before its path.
  A named file that a rule of texts reads is checked; any other file that
  is not a Gleam module gets a diagnostic that says so.
- `Imports.NoPathDependency` (`no_path_dependencies()`),
  `Imports.NoGitDependency` (`no_git_dependencies()`) and
  `Imports.AllowedDependencies` (`allowed_dependencies(names)`): a
  dependency in `gleam.toml`, also for development, with a `path`, with a
  `git` address, or not on the list of the team.
- Exceptions in text files: `<!-- nolint: -->`, `<!-- nolint-section: -->`
  and `<!-- nolint-file: -->` in Markdown, and `# nolint:` and
  `# nolint-file:` in TOML, YAML, shell, a `Makefile` and a `Dockerfile`.
  A comment inside a Markdown fence, and a `#` that does not start the
  line, is not an exception. A file exception also covers a problem
  about the whole file.
- `dream_quality/markdown`: `parse_markdown` gives the headings, code
  fences, HTML comments and other lines of a Markdown text, each with its
  line. It knows a fence inside a longer fence, tildes, an indent and
  Windows line ends.
- The test kit compares a problem about a whole file with
  `create_expected_file_problem(path:, message:)`.
- `TextsSetting`, with `create_texts_setting`, `set_texts` and
  `get_texts`: a setting that is a list of texts.
- `Imports.DependencyLevels` (`dependency_levels(from_lowest:)`) and
  `Imports.ForbiddenDevelopmentDependencies`
  (`forbidden_development_dependencies(for_packages:)`), in
  `dream_quality/rules/imports`. They read `gleam.toml`. The levels and
  lists come from the team.
- `set_root` and `get_root`: the standards of a project of their own check
  a package in another folder. Each path of the run is from that root.
- `gleam run -m dream_quality -- init` writes the first
  `dev/our_standards.gleam` of a package: blank, with all rules of a rule
  package (`--package=NAME`), or for the package in another folder
  (`--root=FOLDER`). The file turns the baseline on with
  `set_baseline("standards_baseline")`, and init says when a run writes
  that folder, how to record the problems of a rule, and how to have no
  baseline. It never changes a file, and the file that it writes is
  formatted and runs at once. The file has a function
  `create_<package>_standards`, named after the package in `gleam.toml`,
  and a `main` that gives it to `run_command_line`. A name that is not a
  Gleam name stops init with exit code 2. When the rule package has a
  function of the same name, the file calls that one through its module.
- `Erlang.NoAnonymousFun` reports an anonymous function in an Erlang
  file, outside comments, strings, characters and attributes.
- `Modules.HiddenOutsideInternal` reports a module in `src` that a
  pattern of `internal_modules` hides outside `<package>/internal/`.
- `Git.CommitTitle`, `Git.CommitSections`, `Git.BranchPrefix` and
  `Git.PullRequestLabel` check the title and the headings of a commit,
  the prefix of a branch and the labels of a pull request. `Message` has
  the new field `labels`, which the file of `--pull-request` fills.
- Each search for files, of Gleam files, Erlang files and texts, skips
  the same folders of outputs and dependencies: `build`, `_build`,
  `ebin`, `gen`, `deps`, `node_modules` and `.git`, at any depth, except
  under `src`, `test` and `dev` beside a `gleam.toml`. No walk follows a
  link to a folder.
- `create_text_span_finding` reports bytes of a text file, so the report
  shows the column. `Erlang.NoAnonymousFun` reports at the column of
  `fun`, and says when the function has a name.
- `PlaceOutsideFile` has the field `place`, a `ReportedPlace`: the bytes
  or the line that the rule reported. A span that starts or ends inside
  a UTF-8 character is such a place, and no longer stops the run.
- A pattern of `OnTexts` that names no file no longer stops the run: a
  package with no Erlang file passes the Erlang rules. A path with no `*`
  that names no file still stops it. `--times` shows such a rule with
  0 files.
- `Message` has the field `comments`, of the opaque type `Comments`: the
  lines that Git takes for comments and removes, with `no_comments`,
  `create_removed_comments`, `create_kept_comments`,
  `create_checked_comments`, `get_comment_lines` and
  `is_removed_by_git`. `Git.CommitSections` says when a heading is a line
  that Git removes, and names the repair `commit.cleanup scissors`. It says
  so only when the tool knows it: `core.commentChar auto`, a word that
  starts with `--cl` in the `git commit` above the hook, and settings of
  `git -c` leave it to the check of the log. With `auto`, an amend whose
  headings Git keeps no longer gets a report.
- The body of a commit message keeps the line below the title when that
  line is not empty, as Git does. A heading on that line was reported as
  missing.
- `Message` has the field `below_title`, of the type `LineBelowTitle`:
  an empty line, the first line of the body, or nothing. `get_body_lines`
  gives each line of the body with its line in the message, and
  `create_message` makes a message from its text as Git keeps it.
- `Problem` has the field `suggestion`, and a rule of messages gives one
  with `set_suggestion`: a better text that the person can copy. Read it
  with `get_suggestion`. The tool never changes the message.
- `Git.CommitTitle` takes a `TitleForm`: `create_title_form(types:,
  scope:)`, with the steps `set_type_case`, `set_scopes`,
  `set_scope_patterns`, `set_breaking_mark` and `set_first_letter`, and a
  reader that starts with `get_` for each. `NoScope` forbids a scope. Each
  problem names the one part of the title that is wrong, and the first
  one carries the better title when each repair is certain.
- `feat!(cart): text` no longer passes `Git.CommitTitle`. Conventional
  Commits 1.0.0 puts the mark `!` right before the colon, as
  `feat(cart)!: text`; the earlier rule allowed it before the scope, which
  was wrong.
- `create_pattern_setting` makes a setting of patterns, which a run checks
  before it starts. A pattern that does not parse is the error of the
  standards `InvalidPattern`, with a `PatternFault` and its column.
- `Git.TitleLength` reports a commit title of more characters than
  `max`, counted as a reader sees them. `Git.TitleEnd` reports a title
  that ends with a text of `endings`, and gives the title without it.
  `Git.TitlePattern` reports a title that matches no pattern of
  `patterns`, for a team whose titles are not Conventional Commits.
- `Git.BlankLineAfterTitle`, `Git.BodyLineLength`, `Git.RequiredFooter`
  and `Git.BreakingChangeFooter` check the body and the footers of a
  commit, with footers as Conventional Commits 1.0.0 defines them.
- `Git.CommitSections` takes a `Template`: `create_template(headings:)`,
  with `set_free_types(types:, form:)` for the types that need no
  template, read in the case of the title form. `Git.CommitSectionOrder`,
  `Git.EmptyCommitSection` and `Git.TextBeforeSections` take the same
  template, so the four rules read the same headings.
- `set_guidance` and `get_guidance` hold the guidance of a team for a
  rule: how to do well what the rule asks. `set_part_guidance` and
  `get_part_guidances` hold the guidance for one part, such as a heading
  of the template, and `get_parts` names the parts of a rule, which
  `set_parts` takes from a setting of texts. A guidance that names an
  unknown part, a part two times, or a part of a rule with no parts stops
  the run with exit code 2 (`UnknownPart`, `PartGuidanceTwice`,
  `PartGuidanceWithoutParts`).
- `Problem` has the field `part`, which a rule of messages sets with
  `set_part`, so that a reporter can print the guidance of that part
  below the problem. Read it with `get_part`.
- The terminal and agent reporters print the guidance of a rule one time
  for its group, which `--quiet` hides, and the guidance of a part below
  the problem of that part.
- `Git.RequiredFooter` reads tokens in any case, as Conventional Commits
  1.0.0 says; `set_token_case(ExactCase)` makes the case matter. It says
  when a footer line has no space after the colon, is above the last
  paragraph, or is in a last paragraph that starts with prose.
  `Git.BreakingChangeFooter` gives one problem for a footer in lower case.
- The better title of `Git.CommitTitle` also gives the scope in the case
  of the list, one mark `!` in place of more, and the first letter in the
  case of `set_first_letter` when the rest of the first word is in lower
  case.
- The `message` command and `check` give each rule of messages that is on
  to the reports, so they print its why and the guidance of the team. Before,
  only rules that read files were there.
- The guide "Commit messages" takes a team from no commit rules to its own
  title form, template and guidance, with the real output of each step.
- `LetterCase`, with `ExactCase` and `AnyCase`, says whether the case of
  the letters matters for the types of a title and for footer tokens.
- `fix` prints one line to stderr after each try of its fixes, with the
  number of the try, the number of files and the time. When a build after
  the fixes fails and the package with no fix does not build either, as
  when a path dependency changed during the run, `fix` stops, writes
  nothing and says so, in place of refusing each later set of fixes. It
  removes its copy of the package when the run ends, fails or gets TERM
  or QUIT, and at its start removes the copies of earlier runs whose
  program no longer runs.
