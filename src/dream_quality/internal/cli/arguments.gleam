//// The arguments of the command line: the word, the flags and the paths.
//// A flag that the tool does not know is an error, never a path, and a
//// value flag keeps each value that it gets, so a second value is an error
//// and not a silent choice.

import gleam/int.{to_string}
import gleam/list.{append, contains, length, reverse}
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
    only: List(String),
    reporters: List(String),
    paths: List(String),
    fix: Bool,
    unsafe: Bool,
    show: Bool,
    allow_uncommitted: Bool,
    rules: List(String),
    /// The run may write the files of the standards. The command line
    /// sets it. `run_standards` does not, so it writes nothing.
    writes: Bool,
    baseline: BaselineCommand,
    /// The word `check`: the run for CI, which compares with the commit
    /// where the branch began, and writes nothing.
    check: Bool,
    /// The values of `--git-dir`: the Git folder, as a Git hook gives it.
    git_dirs: List(String),
    /// The values of `--package-path`: the folder of the package in the
    /// repository, or an empty text for the root.
    package_paths: List(String),
    /// The values of `--save-result`: the file where a full run or
    /// `check` saves its result, for a Git hook.
    save_results: List(String),
  )
}

/// The word that starts the arguments.
type CommandWord {
  NoCommandWord
  ExplainWord
  FixWord
  CheckWord
}

/// Splits the arguments at the first `--`, then parses the word and the
/// flags. A flag that is not the tool's is an error, not a silently ignored
/// argument. With the word `explain`, the plain arguments before the
/// separator are rule names.
pub fn parse_arguments(arguments: List(String)) -> Result(Parsed, String) {
  let #(before, after) = parse_separator(arguments)
  use <- refuse_init(before)
  use #(baseline, before) <- try(parse_baseline_word(before))
  let #(word, flags) = parse_command_word(before)
  use parsed <- try(parse_flags(
    flags,
    Parsed(
      ..empty_parsed,
      explain: word == ExplainWord,
      fix: word == FixWord,
      check: word == CheckWord,
      writes: baseline == NoBaselineCommand && word != CheckWord,
      baseline:,
    ),
  ))
  check_parsed(add_after_separator(parsed, after))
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
    only: [],
    reporters: [],
    paths: [],
    fix: False,
    unsafe: False,
    show: False,
    allow_uncommitted: False,
    rules: [],
    writes: False,
    baseline: NoBaselineCommand,
    check: False,
    git_dirs: [],
    package_paths: [],
    save_results: [],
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

/// The word that the arguments start with, and the arguments after it.
fn parse_command_word(before: List(String)) -> #(CommandWord, List(String)) {
  case before {
    ["explain", ..rest] -> #(ExplainWord, rest)
    ["fix", ..rest] -> #(FixWord, rest)
    ["check", ..rest] -> #(CheckWord, rest)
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
fn refuse_init(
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
    ["--unsafe", ..rest] -> parse_flags(rest, Parsed(..parsed, unsafe: True))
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
      parse_flags(rest, Parsed(..parsed, git_dirs: [path, ..parsed.git_dirs]))
    ["--package-path=" <> path, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, package_paths: [path, ..parsed.package_paths]),
      )
    ["--save-result=" <> path, ..rest] ->
      parse_flags(
        rest,
        Parsed(..parsed, save_results: [path, ..parsed.save_results]),
      )
    ["--save-result", ..] -> Error(save_result_needs_path)
    ["--only", ..] -> Error(only_needs_name)
    ["--reporter", ..] -> Error(reporter_needs_name)
    [first, ..rest] -> parse_plain_argument(first, rest, parsed)
  }
}

const only_needs_name =
  "--only needs a rule name after =, such as --only=Lint.NoNestedCase"

const save_result_needs_path =
  "--save-result needs a file after =, such as --save-result=build/result.txt"

const rule_needs_name =
  "--rule needs a rule name after =, such as --rule=Modules.Order"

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
fn check_parsed(parsed: Parsed) -> Result(Parsed, String) {
  case parsed.help {
    True -> Ok(parsed)
    False -> {
      use _ <- try(check_explain(parsed))
      use _ <- try(check_fix(parsed))
      use _ <- try(check_baseline(parsed))
      use _ <- try(check_check_paths(parsed))
      use _ <- try(check_git_flags(parsed))
      use _ <- try(check_save_result(parsed))
      use _ <- try(check_values(
        parsed.only,
        flag: "--only can name one rule",
        empty: only_needs_name,
      ))
      use _ <- try(check_values(
        parsed.reporters,
        flag: "--reporter can name one reporter",
        empty: reporter_needs_name,
      ))
      Ok(parsed)
    }
  }
}

/// The commands of the baseline work on the whole package.
fn check_baseline(parsed: Parsed) -> Result(Nil, String) {
  case parsed.baseline, is_whole_package(parsed) {
    NoBaselineCommand, _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "baseline record and baseline rename work on the whole package, so they take no path and no --only",
      )
  }
}

/// `check` compares the whole package with the start of the branch.
fn check_check_paths(parsed: Parsed) -> Result(Nil, String) {
  case parsed.check, parsed.paths {
    True, [_, ..] ->
      Error(
        "check compares the whole package with the start of the branch, so it takes no path",
      )
    _, _ -> Ok(Nil)
  }
}

/// `--git-dir` and `--package-path` go together, once each, and only with
/// a full run or `check` of the whole package, as the Git hooks run it.
fn check_git_flags(parsed: Parsed) -> Result(Nil, String) {
  case parsed.git_dirs, parsed.package_paths {
    [], [] -> Ok(Nil)
    [""], [_] -> Error(git_flags_need_values)
    [_], [_] -> check_git_run(parsed)
    _, _ -> Error(git_flags_need_values)
  }
}

/// `--save-result` names one file, and goes only with a full run or
/// `check` of the whole package, as the Git hooks run it.
fn check_save_result(parsed: Parsed) -> Result(Nil, String) {
  use _ <- try(check_values(
    parsed.save_results,
    flag: "--save-result can name one file",
    empty: save_result_needs_path,
  ))
  case parsed.save_results, is_hook_run(parsed) {
    [], _ | _, True -> Ok(Nil)
    _, False ->
      Error(
        "--save-result goes only with a full run or check of the whole package, with no word such as fix, explain or baseline, no path and no --only",
      )
  }
}

const git_flags_need_values =
  "--git-dir=<Git folder> and --package-path=<folder of the package in the repository> go together, once each. The Git hooks give them. --package-path= is empty for a package at the root of the repository"

fn check_git_run(parsed: Parsed) -> Result(Nil, String) {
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

/// No word, or the word `check`.
fn is_run_word(parsed: Parsed) -> Bool {
  parsed.baseline == NoBaselineCommand && !is_other_word(parsed)
}

fn is_other_word(parsed: Parsed) -> Bool {
  parsed.explain || parsed.fix
}

fn is_whole_package(parsed: Parsed) -> Bool {
  parsed.paths == [] && parsed.only == []
}

/// `explain` prints one rule, so it takes one name, and no flag or path.
fn check_explain(parsed: Parsed) -> Result(Nil, String) {
  let has_flag =
    contains(
      [
        parsed.quiet,
        parsed.exceptions,
        parsed.times,
        parsed.only != [],
        parsed.reporters != [],
        parsed.paths != [],
      ],
      True,
    )
  judge_explain(parsed.explain, names: parsed.names, has_flag:)
}

fn judge_explain(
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
/// `fix` takes `--rule` in place of `--only`.
fn check_fix(parsed: Parsed) -> Result(Nil, String) {
  let has_fix_flag =
    contains(
      [parsed.unsafe, parsed.show, parsed.allow_uncommitted, parsed.rules != []],
      True,
    )
  judge_fix(
    parsed.fix,
    has_fix_flag:,
    only: parsed.only,
    empty_rule: contains(parsed.rules, ""),
  )
}

fn judge_fix(
  fix: Bool,
  has_fix_flag has_fix_flag: Bool,
  only only: List(String),
  empty_rule empty_rule: Bool,
) -> Result(Nil, String) {
  case fix, has_fix_flag, only, empty_rule {
    False, True, _, _ ->
      Error(
        "--unsafe, --show, --allow-uncommitted and --rule go only with the word fix",
      )
    True, _, [_, ..], _ -> Error("fix takes --rule=<name> in place of --only")
    _, _, _, True -> Error(rule_needs_name)
    _, _, _, False -> Ok(Nil)
  }
}

/// A value flag names one thing, and the value is not empty.
fn check_values(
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
