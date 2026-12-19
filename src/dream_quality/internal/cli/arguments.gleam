//// The arguments of the command line: the word, the flags and the paths.
//// A flag that the tool does not know is an error, never a path, and a
//// value flag keeps each value that it gets, so a second value is an error
//// and not a silent choice.

import dream_quality/internal/fix/runner.{parse_choice}
import gleam/int.{to_string}
import gleam/list.{append, contains, flatten, length, reverse}
import gleam/option.{type Option, None, Some}
import gleam/result.{try}
import gleam/string.{starts_with}

/// The parsed command line: the word `explain` with its rule names, the
/// switches, the values of `--only` and `--reporter`, and the paths. A
/// value flag keeps each value that it got, so a second one is an error
/// and not a silent choice.
/// A command of the baseline: the words after `baseline`.
pub type BaselineCommand {
  /// The command line has no word `baseline`.
  NoBaselineCommand
  /// `baseline record <rule>`: the baseline accepts the new and worse
  /// problems of the rule.
  RecordCommand(rule: String)
  /// `baseline rename <old> <new>`: the lines of a file, a definition or
  /// a rule go to its new name.
  RenameCommand(old: String, new: String)
}

pub type Parsed {
  Parsed(
    explain: Bool,
    names: List(String),
    help: Bool,
    quiet: Bool,
    exceptions: Bool,
    times: Bool,
    /// `--all`: the output also shows the problems that the baseline
    /// records.
    all: Bool,
    /// `--config`: the reporters show the final settings of each rule.
    config: Bool,
    numbers: Bool,
    only: List(String),
    reporters: List(String),
    paths: List(String),
    fix: Bool,
    unsafe: Bool,
    show: Bool,
    allow_uncommitted: Bool,
    rules: List(String),
    /// The values of `--choose`: the place of one suggestion of `fix`.
    chooses: List(String),
    /// `--recorded`: `fix` also fixes the problems that the baseline
    /// records.
    recorded: Bool,
    /// The run may write the files of the standards. The command line
    /// sets it. `run_standards` does not, so it writes nothing.
    writes: Bool,
    baseline: BaselineCommand,
    /// The word `check`: the run for CI, which compares with the commit
    /// where the branch began, and writes nothing.
    check: Bool,
    /// The word `changed`: a run on the files that differ from the commit
    /// where the branch began, which writes nothing.
    changed: Bool,
    /// The values of `--git-dir`: the Git folder, as a Git hook gives it.
    git_folders: List(String),
    /// The values of `--package-path`: the folder of the package in the
    /// repository, or an empty text for the root.
    package_paths: List(String),
    /// The values of `--hook-lines`: the file where a full run or
    /// `check` saves its lines for a Git hook.
    hook_lines_files: List(String),
    /// The values of `--save-result`: the file where the run saves its
    /// SARIF log, for `report`.
    save_results: List(String),
    /// The values of `--commits`: the commits that the rules of messages
    /// read, such as `a1b2c3d..HEAD`.
    commits: List(String),
    /// The values of `--branch`: the name of the branch.
    branches: List(String),
    /// The values of `--base`: the base branch of this run, in place of
    /// the base branch of the standards.
    bases: List(String),
    /// The values of `--head`: the commit that the run judges in place of
    /// `HEAD`, as the `pre-push` hook gives it.
    heads: List(String),
    /// The values of `--tree`: the tree of the staged files, as the
    /// `commit-msg` hook gives it to the word `message`.
    trees: List(String),
    /// The values of `--pull-request`: the JSON file of a pull request.
    pull_requests: List(String),
    /// The file of the word `message`: a commit message that the
    /// `commit-msg` hook checks.
    message: Option(String),
  )
}

/// The word that starts the arguments.
type CommandWord {
  NoCommandWord
  ExplainWord
  FixWord
  CheckWord
  ChangedWord
}

/// Splits the arguments at the first `--`, then parses the word and the
/// flags. A flag that is not the tool's is an error, not a silently ignored
/// argument. With the word `explain`, the plain arguments before the
/// separator are rule names.
pub fn parse_arguments(arguments: List(String)) -> Result(Parsed, String) {
  let #(before, after) = parse_separator(arguments)
  use <- require_no_init(before)
  use #(baseline, before) <- try(parse_baseline_word(before))
  use #(message, before) <- try(parse_message_word(before))
  let #(word, flags) = parse_command_word(before)
  use parsed <- try(parse_flags(
    flags,
    Parsed(
      ..empty_parsed,
      explain: word == ExplainWord,
      fix: word == FixWord,
      check: word == CheckWord,
      changed: word == ChangedWord,
      writes: is_writing_run(baseline:, word:, message:),
      baseline:,
      message:,
    ),
  ))
  validate_parsed(add_after_separator(parsed, after))
}

/// The command line with no word, no flag and no path: a check of the
/// package with the settings of the standards.
pub const empty_parsed =
  Parsed(
    explain: False,
    names: [],
    help: False,
    quiet: False,
    exceptions: False,
    times: False,
    all: False,
    config: False,
    numbers: False,
    only: [],
    reporters: [],
    paths: [],
    fix: False,
    unsafe: False,
    show: False,
    allow_uncommitted: False,
    rules: [],
    chooses: [],
    recorded: False,
    writes: False,
    baseline: NoBaselineCommand,
    check: False,
    changed: False,
    git_folders: [],
    package_paths: [],
    hook_lines_files: [],
    save_results: [],
    commits: [],
    branches: [],
    bases: [],
    heads: [],
    trees: [],
    pull_requests: [],
    message: None,
  )

/// The arguments before the first `--`, and after it.
pub fn parse_separator(
  arguments: List(String),
) -> #(List(String), List(String)) {
  case arguments {
    [] -> #([], [])
    ["--", ..rest] -> #([], rest)
    [first, ..rest] -> add_before_separator(first, parse_separator(rest))
  }
}

/// The command of the baseline, and the arguments after it.
fn parse_baseline_word(
  before: List(String),
) -> Result(#(BaselineCommand, List(String)), String) {
  case before {
    ["baseline", "record", rule, ..rest] -> Ok(#(RecordCommand(rule), rest))
    ["baseline", "rename", old, new, ..rest] ->
      Ok(#(RenameCommand(old:, new:), rest))
    ["baseline", ..] ->
      Error(
        "baseline takes record <rule>, or rename <old> <new>. The name of a file is its path, such as src/shop/cart.gleam, and the name of a definition adds it after a colon, such as src/shop/cart.gleam:fn load_cart",
      )
    _ -> Ok(#(NoBaselineCommand, before))
  }
}

/// The word `message` and its file, and the arguments after them.
fn parse_message_word(
  before: List(String),
) -> Result(#(Option(String), List(String)), String) {
  case before {
    ["message", file, ..rest] -> Ok(#(Some(file), rest))
    ["message"] ->
      Error(
        "message needs the file of a commit message, such as message .git/COMMIT_EDITMSG",
      )
    _ -> Ok(#(None, before))
  }
}

/// The word that the arguments start with, and the arguments after it.
fn parse_command_word(before: List(String)) -> #(CommandWord, List(String)) {
  case before {
    ["explain", ..rest] -> #(ExplainWord, rest)
    ["fix", ..rest] -> #(FixWord, rest)
    ["check", ..rest] -> #(CheckWord, rest)
    ["changed", ..rest] -> #(ChangedWord, rest)
    _ -> #(NoCommandWord, before)
  }
}

/// The arguments after `--`: the rule names of `explain`, else more paths.
fn add_after_separator(parsed: Parsed, after: List(String)) -> Parsed {
  case parsed.explain {
    True -> Parsed(..parsed, names: parsed.paths, paths: after)
    False -> Parsed(..parsed, paths: append(parsed.paths, after))
  }
}

fn add_before_separator(
  first: String,
  parts: #(List(String), List(String)),
) -> #(List(String), List(String)) {
  #([first, ..parts.0], parts.1)
}

/// `init` belongs to `gleam run -m dream_quality`, which has no standards
/// yet. The module of a package already has its standards.
fn require_no_init(
  before: List(String),
  next: fn() -> Result(Parsed, String),
) -> Result(Parsed, String) {
  case before {
    ["init", ..] ->
      Error(
        "init writes the first standards of a package, and starts with gleam run -m dream_quality -- init",
      )
    _ -> next()
  }
}

/// The flags. The switches set their field, `--only=` and `--reporter=`
/// keep their value, a bare argument is a path, and anything else starting
/// with a dash is an unknown option: an option is never a path. The lists
/// gather in reverse and turn around at the end.
fn parse_flags(
  arguments: List(String),
  parsed: Parsed,
) -> Result(Parsed, String) {
  case arguments {
    [] ->
      Ok(
        Parsed(
          ..parsed,
          paths: reverse(parsed.paths),
          only: reverse(parsed.only),
          reporters: reverse(parsed.reporters),
          rules: reverse(parsed.rules),
        ),
      )
    ["--exceptions", ..rest] ->
      parse_flags(rest, Parsed(..parsed, exceptions: True))
    ["--quiet", ..rest] -> parse_flags(rest, Parsed(..parsed, quiet: True))
    ["--times", ..rest] -> parse_flags(rest, Parsed(..parsed, times: True))
    ["--all", ..rest] -> parse_flags(rest, Parsed(..parsed, all: True))
    ["--config", ..rest] -> parse_flags(rest, Parsed(..parsed, config: True))
    ["--numbers", ..rest] -> parse_flags(rest, Parsed(..parsed, numbers: True))
    ["--unsafe", ..rest] -> parse_flags(rest, Parsed(..parsed, unsafe: True))
    ["--recorded", ..rest] ->
      parse_flags(rest, Parsed(..parsed, recorded: True))
    ["--choose=" <> place, ..rest] ->
      parse_flags(rest, Parsed(..parsed, chooses: [place, ..parsed.chooses]))
    ["--choose", ..] -> Error(choose_needs_place)
    ["--show", ..rest] -> parse_flags(rest, Parsed(..parsed, show: True))
    ["--allow-uncommitted", ..rest] ->
      parse_flags(rest, Parsed(..parsed, allow_uncommitted: True))
    ["--rule=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, rules: [name, ..parsed.rules]))
    ["--rule", ..] -> Error(rule_needs_name)
    ["--help", ..rest] | ["-h", ..rest] ->
      parse_flags(rest, Parsed(..parsed, help: True))
    ["--only=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, only: [name, ..parsed.only]))
    ["--reporter=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, reporters: [name, ..parsed.reporters]))
    ["--git-dir=" <> path, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, git_folders: [path, ..parsed.git_folders]),
      )
    ["--package-path=" <> path, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, package_paths: [path, ..parsed.package_paths]),
      )
    ["--hook-lines=" <> path, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, hook_lines_files: [path, ..parsed.hook_lines_files]),
      )
    ["--hook-lines", ..] -> Error(hook_lines_needs_path)
    ["--save-result=" <> path, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, save_results: [path, ..parsed.save_results]),
      )
    ["--save-result", ..] -> Error(save_result_needs_path)
    ["--commits=" <> range, ..rest] ->
      parse_flags(rest, Parsed(..parsed, commits: [range, ..parsed.commits]))
    ["--branch=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, branches: [name, ..parsed.branches]))
    ["--base=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, bases: [name, ..parsed.bases]))
    ["--tree=" <> tree, ..rest] ->
      parse_flags(rest, Parsed(..parsed, trees: [tree, ..parsed.trees]))
    ["--head=" <> commit, ..rest] ->
      parse_flags(rest, Parsed(..parsed, heads: [commit, ..parsed.heads]))
    ["--pull-request=" <> file, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, pull_requests: [file, ..parsed.pull_requests]),
      )
    ["--only", ..] -> Error(only_needs_name)
    ["--reporter", ..] -> Error(reporter_needs_name)
    [first, ..rest] -> parse_plain_argument(first, rest, parsed)
  }
}

const only_needs_name =
  "--only needs a rule name after =, such as --only=Lint.NoNestedCase"

const hook_lines_needs_path =
  "--hook-lines needs a file after =, such as --hook-lines=build/lines.txt"

const save_result_needs_path =
  "--save-result needs a file after =, such as --save-result=build/standards.sarif"

const choose_needs_place =
  "--choose needs the place of a suggestion after =, as fix lists it, such as --choose=src/shop.gleam:12:1"

const rule_needs_name =
  "--rule needs a rule name after =, such as --rule=Modules.PartOrder"

const reporter_needs_name =
  "--reporter needs a name after =, such as --reporter=agent"

/// One argument that is not a flag: an option is an error, anything else is
/// a path.
fn parse_plain_argument(
  first first: String,
  rest rest: List(String),
  parsed parsed: Parsed,
) -> Result(Parsed, String) {
  case starts_with(first, "-") {
    True -> Error("unknown option: " <> first)
    False -> parse_flags(rest, Parsed(..parsed, paths: [first, ..parsed.paths]))
  }
}

/// The flags must make sense together. `--help` answers with the usage
/// text whatever else is there.
fn validate_parsed(parsed: Parsed) -> Result(Parsed, String) {
  case parsed.help {
    True -> Ok(parsed)
    False -> {
      use _ <- try(validate_explain(parsed))
      use _ <- try(validate_fix(parsed))
      use _ <- try(validate_baseline(parsed))
      use _ <- try(validate_check_paths(parsed))
      use _ <- try(validate_changed(parsed))
      use _ <- try(validate_git_flags(parsed))
      use _ <- try(validate_hook_lines(parsed))
      use _ <- try(validate_save_result(parsed))
      use _ <- try(validate_all_flag(parsed))
      use _ <- try(validate_message_flags(parsed))
      use _ <- try(validate_base(parsed))
      use _ <- try(validate_message_paths(parsed))
      use _ <- try(validate_tree(parsed))
      use _ <- try(validate_values(
        parsed.only,
        flag: "--only can name one rule",
        empty: only_needs_name,
      ))
      use _ <- try(validate_values(
        parsed.reporters,
        flag: "--reporter can name one reporter",
        empty: reporter_needs_name,
      ))
      Ok(parsed)
    }
  }
}

/// The commands of the baseline work on the whole package.
fn validate_baseline(parsed: Parsed) -> Result(Nil, String) {
  case parsed.baseline, is_whole_package(parsed) {
    NoBaselineCommand, _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "baseline record and baseline rename work on the whole package, so they take no path and no --only",
      )
  }
}

/// `check` compares the whole package with the start of the branch.
fn validate_check_paths(parsed: Parsed) -> Result(Nil, String) {
  case parsed.check, parsed.paths {
    True, [_, ..] ->
      Error(
        "check compares the whole package with the start of the branch, so it takes no path",
      )
    _, _ -> Ok(Nil)
  }
}

/// `changed` asks Git for its files, so it takes no path. It is a quick
/// run for a person, so it takes no flag of the Git hooks or of CI.
fn validate_changed(parsed: Parsed) -> Result(Nil, String) {
  case parsed.changed, parsed.paths, has_run_flag(parsed) {
    True, [_, ..], _ ->
      Error(
        "changed asks Git which files differ from the base branch, so it takes no path. To check some files, give their paths with no word",
      )
    True, _, True ->
      Error(
        "changed takes no --git-dir, --package-path, --save-result, --commits, --branch, --head or --pull-request. They go with a full run or check",
      )
    _, _, _ -> Ok(Nil)
  }
}

/// `--git-dir` and `--package-path` go together, once each, and only with
/// a full run or `check` of the whole package, as the Git hooks run it.
fn validate_git_flags(parsed: Parsed) -> Result(Nil, String) {
  case parsed.git_folders, parsed.package_paths {
    [], [] -> Ok(Nil)
    [""], [_] -> Error(git_flags_need_values)
    [_], [_] -> validate_git_run(parsed)
    _, _ -> Error(git_flags_need_values)
  }
}

/// `--hook-lines` names one file, and goes only with a full run or
/// `check` of the whole package, as the Git hooks run it.
fn validate_hook_lines(parsed: Parsed) -> Result(Nil, String) {
  use _ <- try(validate_values(
    parsed.hook_lines_files,
    flag: "--hook-lines can name one file",
    empty: hook_lines_needs_path,
  ))
  case parsed.hook_lines_files, is_saved_run(parsed) {
    [], _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "--hook-lines goes only with a full run, check or message of the whole package, with no word such as fix, explain or baseline, no path and no --only",
      )
  }
}

/// `--save-result` names one file, and goes with a run that has a
/// result: a full run, `check` or `message`.
fn validate_save_result(parsed: Parsed) -> Result(Nil, String) {
  use _ <- try(validate_values(
    parsed.save_results,
    flag: "--save-result can name one file",
    empty: save_result_needs_path,
  ))
  case parsed.save_results, is_run_word(parsed) {
    [], _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "--save-result goes only with a full run, check or message, with no word such as fix, explain or baseline",
      )
  }
}

/// `--all` shows more problems of a run, so it goes with a run that
/// lists problems: a full run, `check` or `changed`.
/// Whether the arguments give a flag of a full run that `changed` does not
/// take.
fn has_run_flag(parsed: Parsed) -> Bool {
  flatten([
    parsed.git_folders,
    parsed.package_paths,
    parsed.save_results,
    parsed.commits,
    parsed.branches,
    parsed.heads,
    parsed.pull_requests,
  ])
  != []
}

fn validate_all_flag(parsed: Parsed) -> Result(Nil, String) {
  case parsed.all, is_problem_list(parsed) {
    False, _ | _, True -> Ok(Nil)
    True, False ->
      Error(
        "--all goes only with a full run, check or changed, with no word such as fix, explain, baseline or message",
      )
  }
}

/// `--commits`, `--branch`, `--head` and `--pull-request` name one value
/// each, and go only with a full run or `check`.
fn validate_message_flags(parsed: Parsed) -> Result(Nil, String) {
  use _ <- try(validate_values(
    parsed.commits,
    flag: "--commits can name one range",
    empty: "--commits needs a range after =, such as --commits=a1b2c3d..HEAD",
  ))
  use _ <- try(validate_values(
    parsed.branches,
    flag: "--branch can name one branch",
    empty: "--branch needs a name after =, such as --branch=feature/cart",
  ))
  use _ <- try(validate_values(
    parsed.heads,
    flag: "--head can name one commit",
    empty: "--head needs a commit after =, such as --head=a1b2c3d",
  ))
  use _ <- try(validate_values(
    parsed.pull_requests,
    flag: "--pull-request can name one file",
    empty: "--pull-request needs a file after =, such as --pull-request=pull_request.json",
  ))
  validate_message_run(parsed)
}

fn validate_message_run(parsed: Parsed) -> Result(Nil, String) {
  let given =
    flatten([
      parsed.commits,
      parsed.branches,
      parsed.heads,
      parsed.pull_requests,
    ])
  case given, is_full_run(parsed) {
    [], _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "--commits, --branch, --head and --pull-request go only with a full run or check, with no word such as fix, explain, baseline or message",
      )
  }
}

/// `--base` names one branch, and goes only with a run that compares
/// with the base branch: a full run, `check` or `changed`.
/// Whether the run lists problems: it has no word such as baseline,
/// explain, fix or message.
fn is_problem_list(parsed: Parsed) -> Bool {
  parsed.baseline == NoBaselineCommand && is_without_word(parsed)
}

fn is_without_word(parsed: Parsed) -> Bool {
  !parsed.explain && is_without_fix_or_message(parsed)
}

fn is_without_fix_or_message(parsed: Parsed) -> Bool {
  !parsed.fix && parsed.message == None
}

fn validate_base(parsed: Parsed) -> Result(Nil, String) {
  use _ <- try(validate_values(
    parsed.bases,
    flag: "--base can name one branch",
    empty: "--base needs a branch after =, such as --base=release/1.0.0",
  ))
  case parsed.bases, is_base_run(parsed) {
    [], _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "--base goes only with a full run, check or changed, with no word such as fix, explain, baseline or message",
      )
  }
}

/// The word `message` checks one message, and reads no file of the
/// package.
fn validate_message_paths(parsed: Parsed) -> Result(Nil, String) {
  case parsed.message, parsed.paths {
    Some(_file), [_, ..] ->
      Error("message checks one commit message, so it takes no path")
    _, _ -> Ok(Nil)
  }
}

/// `--tree` names one tree, and goes only with the word `message`.
fn validate_tree(parsed: Parsed) -> Result(Nil, String) {
  use _ <- try(validate_values(
    parsed.trees,
    flag: "--tree can name one tree",
    empty: "--tree needs a tree after =, such as --tree=a1b2c3d",
  ))
  case parsed.trees, parsed.message {
    [], _ | _, Some(_file) -> Ok(Nil)
    _, None -> Error("--tree goes only with the word message")
  }
}

const git_flags_need_values =
  "--git-dir=<Git folder> and --package-path=<folder of the package in the repository> go together, once each. The Git hooks give them. --package-path= is empty for a package at the root of the repository"

fn validate_git_run(parsed: Parsed) -> Result(Nil, String) {
  case is_hook_run(parsed) {
    True -> Ok(Nil)
    False ->
      Error(
        "--git-dir and --package-path go only with a full run or check of the whole package, with no word such as fix, explain or baseline, no path and no --only",
      )
  }
}

fn is_hook_run(parsed: Parsed) -> Bool {
  is_whole_package(parsed) && is_run_word(parsed)
}

/// A full run, `check` or `message` of the whole package saves a result.
fn is_saved_run(parsed: Parsed) -> Bool {
  is_whole_package(parsed) && is_run_word(parsed)
}

/// A full run or `check`: no word, or the word `check`.
fn is_full_run(parsed: Parsed) -> Bool {
  is_run_word(parsed) && parsed.message == None
}

/// No word, or the word `check`.
fn is_run_word(parsed: Parsed) -> Bool {
  parsed.baseline == NoBaselineCommand && !is_other_word(parsed)
}

/// Whether the run is one that takes --base: a full run, check or
/// changed.
fn is_base_run(parsed: Parsed) -> Bool {
  is_full_run(parsed) || parsed.changed
}

fn is_other_word(parsed: Parsed) -> Bool {
  parsed.explain || is_fix_or_changed(parsed)
}

fn is_fix_or_changed(parsed: Parsed) -> Bool {
  parsed.fix || parsed.changed
}

fn is_whole_package(parsed: Parsed) -> Bool {
  parsed.paths == [] && parsed.only == []
}

/// `explain` prints one rule, so it takes one name, and no flag or path.
fn validate_explain(parsed: Parsed) -> Result(Nil, String) {
  let has_flag =
    contains(
      [
        parsed.quiet,
        parsed.exceptions,
        parsed.times,
        parsed.all,
        parsed.config,
        parsed.numbers,
        parsed.only != [],
        parsed.reporters != [],
        parsed.paths != [],
      ],
      True,
    )
  validate_explain_parts(parsed.explain, names: parsed.names, has_flag:)
}

fn validate_explain_parts(
  explain: Bool,
  names names: List(String),
  has_flag has_flag: Bool,
) -> Result(Nil, String) {
  case explain, names, has_flag {
    False, _, _ -> Ok(Nil)
    True, _, True -> Error("explain takes one rule name, and no flag or path")
    True, [], False ->
      Error("explain needs a rule name, such as explain Lint.NoNestedCase")
    True, [_], False -> Ok(Nil)
    True, _, False -> Error("explain takes one rule name")
  }
}

/// The flags of `fix` go only with `fix`. A rule name is not empty, and
/// `fix` takes `--rule` in place of `--only`. `--choose` names one place,
/// and makes that one fix, so it takes no `--unsafe` and no `--rule`.
fn validate_fix(parsed: Parsed) -> Result(Nil, String) {
  let has_fix_flag =
    contains(
      [
        parsed.unsafe,
        parsed.show,
        parsed.allow_uncommitted,
        parsed.rules != [],
        parsed.chooses != [],
        parsed.recorded,
      ],
      True,
    )
  use Nil <- try(validate_fix_parts(
    parsed.fix,
    has_fix_flag:,
    only: parsed.only,
    empty_rule: contains(parsed.rules, ""),
  ))
  validate_choose(parsed)
}

/// Whether the run gives --unsafe or --rule, which --choose does not
/// take.
fn is_choice_limited(parsed: Parsed) -> Bool {
  parsed.unsafe || parsed.rules != []
}

fn validate_choose(parsed: Parsed) -> Result(Nil, String) {
  case parsed.chooses, is_choice_limited(parsed) {
    [], _ -> Ok(Nil)
    [_], True ->
      Error(
        "--choose makes the one suggestion at its place, so it takes no --unsafe and no --rule",
      )
    [place], False -> validate_place(place)
    _, _ ->
      Error(
        "--choose names one suggestion, and it is given "
        <> to_string(length(parsed.chooses))
        <> " times. Run fix again for the next one, because the places can change",
      )
  }
}

fn validate_place(place: String) -> Result(Nil, String) {
  case parse_choice(place) {
    Ok(_choice) -> Ok(Nil)
    Error(Nil) -> Error(choose_needs_place)
  }
}

fn validate_fix_parts(
  fix: Bool,
  has_fix_flag has_fix_flag: Bool,
  only only: List(String),
  empty_rule empty_rule: Bool,
) -> Result(Nil, String) {
  case fix, has_fix_flag, only, empty_rule {
    False, True, _, _ ->
      Error(
        "--unsafe, --show, --allow-uncommitted, --rule, --choose and --recorded go only with the word fix",
      )
    True, _, [_, ..], _ -> Error("fix takes --rule=<name> in place of --only")
    _, _, _, True -> Error(rule_needs_name)
    _, _, _, False -> Ok(Nil)
  }
}

/// A value flag names one thing, and the value is not empty.
fn validate_values(
  values values: List(String),
  flag flag: String,
  empty empty: String,
) -> Result(Nil, String) {
  case values {
    [] -> Ok(Nil)
    [""] -> Error(empty)
    [_] -> Ok(Nil)
    _ ->
      Error(
        flag <> ", and it is given " <> to_string(length(values)) <> " times",
      )
  }
}

/// A full run writes the files of the standards. A baseline command, a
/// check, a run of the changed files and a check of one commit message
/// write none.
fn is_writing_run(
  baseline baseline: BaselineCommand,
  word word: CommandWord,
  message message: Option(String),
) -> Bool {
  !contains(
    [
      baseline != NoBaselineCommand,
      word == CheckWord,
      word == ChangedWord,
      message != None,
    ],
    True,
  )
}
