//// The command `fix`. It makes the fixes in a copy of the package, in
//// rounds, until a run finds no fix. Then it proves the result in the copy,
//// and only then writes the changed files to the package. When a proof
//// fails, it writes nothing and says why.

import dream_quality.{
  type Edit, type FileOutcome, type LintReport, type Problem, type ProblemFix,
  type Safety, Safe, Suggestion, Unsafe,
}
import dream_quality/internal/engine/clock.{get_microseconds}
import dream_quality/internal/files/folder_copy.{
  type FolderCopyError, copy_folder,
}
import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/internal/fix/edits.{apply_edits, has_overlapping_edits}
import dream_quality/internal/fix/halves.{type Search, Search, run_half_search}
import dream_quality/internal/fix/paths.{set_config_paths, set_manifest_paths}
import dream_quality/internal/fix/targets.{has_code_outside_erlang}
import dream_quality/internal/fix/texts.{
  type TextRefusal, format_text_refusal, is_module_path, validate_text,
}
import dream_quality/internal/system/failure.{
  type Failure, ReadFailed, RunFailed, WriteFailed, format_failure,
  get_toml_text, load_file_presence, load_folder_presence, load_text,
  parse_gleam, parse_toml, require_toml_text,
}
import gleam/bool.{guard}
import gleam/dict.{type Dict, get, insert, merge}
import gleam/int.{parse, to_string}
import gleam/io.{println_error}
import gleam/list.{
  all, any, append, contains, filter, filter_map, find, flat_map, flatten, fold,
  group, length, map, partition, reverse, sort, take, try_each, try_map, unique,
}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order}
import gleam/pair
import gleam/result.{try}
import gleam/set.{type Set, from_list, size, union}
import gleam/string.{join, split, starts_with, trim}
import simplifile.{
  type FileError, type FileInfo, type FileType, Directory, Enoent, File, Symlink,
  copy_file, create_directory_all, delete, delete_all, describe_error,
  file_info_type, is_directory, is_file, link_info, read, read_directory, rename,
  write,
}

/// What the command line asks of `fix`.
pub type FixFlags {
  FixFlags(
    /// Also make the unsafe fixes.
    unsafe: Bool,
    /// Make and prove the fixes, and write nothing.
    show: Bool,
    /// Write also to files with changes that Git has not committed.
    allow_uncommitted: Bool,
    /// Make only the fixes of these rules. Empty means all rules.
    rules: List(String),
    /// The suggestion of `--choose`, which is then the only fix to make.
    choose: Option(Choice),
    /// Also make the fixes of the problems that the baseline records.
    recorded: Bool,
  )
}

/// The place of one suggestion, as `fix` lists it: the file and the line of
/// its problem, and its number among the suggestions of that line, from 1.
pub type Choice {
  Choice(path: String, line: Int, number: Int)
}

/// The exit code and the output of the command.
pub type FixOutcome {
  FixOutcome(exit_code: Int, output: String)
}

/// Why the command writes nothing.
type FixError {
  CopyFailed(path: String, cause: FileError)
  NotErlangTarget(target: String)
  BuildFailed(output: String)
  FixedBuildFailed(output: String)
  NewWarnings(before: Int, after: Int)
  CodeChanged(modules: List(String))
  InterfaceChanged
  /// The tests fail after the fixes that the try made. The tool then ran
  /// them once more on the package with no fix, to say which it is.
  TestsFailed(output: String, without: TestsWithoutFixes, made: List(Made))
  SystemFailed(failure: Failure)
  EditsUnfit(path: String)
  BesideFilesLeft(error: FixError, failure: Failure)
  FixKeptProblem(path: String, rule: String)
  ProblemsRose(path: String, rule: String)
  CommentsChanged(path: String)
  /// The rules whose fixes ran in the last two rounds.
  TooManyRounds(rules: List(String))
  NoSuggestion(choice: Choice, suggestions: List(#(Choice, ProblemFix)))
  LinkedFile(path: String)
  NotInGit
  Uncommitted(paths: List(String))
  EditPathRefused(rule: String, path: String)
  ChangedAfterCopy(paths: List(String))
  EachFixFailed(
    bad: List(#(Group, FixError)),
    tries: Int,
    fixes: List(ProblemFix),
  )
  TextRefused(path: String, refusal: TextRefusal)
  /// A build after the fixes failed, and the package with no fix does not
  /// build now either, though it built when the run began. Something
  /// outside the fixes changed during the run, such as a path dependency.
  BuildFailsWithoutFixes(output: String)
}

/// What a try of some groups of files needs besides the groups.
type TryContext {
  TryContext(run: FixRun, baseline: Baseline, outcomes: List(FileOutcome))
}

/// What `gleam test` does on the package with no fix.
type TestsWithoutFixes {
  PassWithoutFixes
  /// The tests fail with no fix, with the output of that run.
  FailWithoutFixes(output: String)
}

/// One fix that a round made.
type Made {
  Made(path: String, line: Int, rule: String, title: String, safety: Safety)
}

/// The compiled package before the fixes.
type Baseline {
  Baseline(warnings: Int, code: List(#(String, String)), interface: String)
}

/// The work of the rounds so far.
type Rounds {
  Rounds(
    outcomes: List(FileOutcome),
    made: List(Made),
    changed: Set(String),
    formatted: Set(String),
    held: List(Held),
    /// The text of each changed file as the tool copied it.
    originals: Dict(String, String),
    /// Each fix that waited in the last round, with the fix that it
    /// overlapped. The same pair in the next round holds the file.
    waited: Set(#(String, String)),
    /// The rules whose fixes ran, for the last two rounds.
    recent: List(List(String)),
  )
}

/// A file with fixes that the run does not make, and why.
type Held {
  Held(path: String, reason: HeldReason)
}

type HeldReason {
  NotFormatted
  EditsOverlap
  OutsideErlang
}

/// What the tests of the copy proved.
type TestProof {
  /// `gleam test` exited with 0 after the fixes.
  TestsPassed
  /// The package has no `test/<package>_test.gleam`, so Gleam has no tests
  /// to run.
  NoTestModule
  /// No fix was made, so the code is the same.
  NothingToTest
}

/// The fixes that one file makes in a round.
type Chosen {
  Chosen(path: String, rule: String, fixes: List(ProblemFix))
}

/// The fixes of a file after a round: written, or held because two edits
/// overlap. `originals` holds each file that the edits name, with its text
/// before the round. `waited` pairs each fix that overlapped a written fix
/// with that fix: it waits for the next round, where its place is new.
type Applied {
  Written(
    chosen: Chosen,
    originals: List(#(String, String)),
    waited: List(#(String, String)),
  )
  Overlapping(
    chosen: Chosen,
    originals: List(#(String, String)),
    waited: List(#(String, String)),
  )
}

/// The fixes of one file in one round: those that it writes, those that
/// wait because they overlap a written fix, and those whose own edits
/// overlap.
type Selected {
  Selected(
    taken: List(ProblemFix),
    waited: List(#(String, String)),
    broken: List(ProblemFix),
  )
}

/// What every step of a run shares.
type FixRun {
  FixRun(
    root: String,
    copy: String,
    package: String,
    flags: FixFlags,
    check: fn(String) -> List(FileOutcome),
    /// The files that this try may change, or `None` for each file. A fix
    /// that changes another file waits.
    allowed: Option(Set(String)),
  )
}

/// A try that passed each proof: its rounds, what its tests proved, and
/// the new text of each file that it changed.
type Passed {
  Passed(rounds: Rounds, proof: TestProof, texts: List(#(String, String)))
}

/// The files that fixes change together: a fix that changes two files
/// joins their groups, so a try never makes half of it.
type Group =
  List(String)

const most_rounds = 20

/// Runs `fix` on the package at the absolute path `root`, from the
/// `outcomes` of the first check of the package. `check` runs the rules on
/// the package at a root, and gives the outcome of each file.
pub fn run_fixes(
  root root: String,
  flags flags: FixFlags,
  outcomes outcomes: List(FileOutcome),
  check check: fn(String) -> List(FileOutcome),
) -> FixOutcome {
  run_candidates(outcomes, root:, flags:, check:)
}

/// The place of `--choose`, as `src/shop.gleam:12:1`: a path, then a line
/// and a number from 1. The path can hold a colon, so the two numbers come
/// from the end.
pub fn parse_choice(text: String) -> Result(Choice, Nil) {
  case reverse(split(text, ":")) {
    [number, line, ..path] -> create_choice(reverse(path), line:, number:)
    _ -> Error(Nil)
  }
}

/// The fix of the candidates of the outcomes, or what tells that there is
/// nothing to fix.
fn run_candidates(
  outcomes: List(FileOutcome),
  root root: String,
  flags flags: FixFlags,
  check check: fn(String) -> List(FileOutcome),
) -> FixOutcome {
  case get_candidates(outcomes, flags), flags.choose {
    [], Some(choice) ->
      FixOutcome(
        exit_code: 2,
        output: "fix wrote nothing: "
          <> format_fix_error(NoSuggestion(
          choice:,
          suggestions: find_suggestions(outcomes),
        )),
      )
    [], None -> format_nothing_to_fix(outcomes, flags)
    _, _ -> run_in_copy(root, flags, check, outcomes)
  }
}

/// No fix to make. With `--rule`, a rule that found problems and gave a
/// fix to none of them stops the run: the person asked for fixes that the
/// rule does not give.
fn format_nothing_to_fix(
  outcomes: List(FileOutcome),
  flags: FixFlags,
) -> FixOutcome {
  let reports = filter_map(outcomes, get_report)
  let problems =
    flat_map(reports, get_report_problems)
    |> filter(is_chosen_problem(_, flags))
  let fixes =
    flat_map(reports, get_report_fixes) |> filter(is_chosen_rule(_, flags))
  case flags.rules, problems, fixes {
    [_, ..], [_, ..], [] ->
      FixOutcome(
        exit_code: 2,
        output: "fix wrote nothing: "
          <> join(flags.rules, ", ")
          <> " found "
          <> format_count(length(problems), "problem", "problems")
          <> ", and none has a fix. Fix them by hand",
      )
    _, _, _ ->
      FixOutcome(
        exit_code: 0,
        output: join(["No fix to make.", ..format_suggestions(outcomes)], "\n"),
      )
  }
}

fn get_report_problems(report: LintReport) -> List(Problem) {
  report.problems
}

fn is_chosen_problem(problem: Problem, flags: FixFlags) -> Bool {
  contains(flags.rules, problem.rule)
}

fn run_in_copy(
  root: String,
  flags flags: FixFlags,
  check check: fn(String) -> List(FileOutcome),
  outcomes outcomes: List(FileOutcome),
) -> FixOutcome {
  remove_stale_copies()
  let copy = get_temporary_folder()
  let candidates = get_candidates(outcomes, flags)
  use <- with_copy(copy)
  let result = {
    use Nil <- try(try_each(candidates, validate_fix_paths(_, root:)))
    use Nil <- try(validate_committed(
      root:,
      flags:,
      paths: get_all_fix_paths(candidates),
    ))
    use Nil <- try(copy_package(root, copy))
    use Nil <- try(validate_target(root))
    use package <- try(load_package_name(root))
    let run = FixRun(root:, copy:, package:, flags:, check:, allowed: None)
    use baseline <- try(get_baseline(run))
    let search = run_fix_search(run, baseline:, outcomes:, candidates:)
    use passed <- try(get_passed(search, fixes: candidates))
    use Nil <- try(save_fixed_files(run, passed))
    Ok(#(passed, search))
  }
  case result {
    Ok(#(passed, search)) ->
      FixOutcome(
        exit_code: get_made_exit_code(search),
        output: format_made(
          flags,
          rounds: passed.rounds,
          proof: passed.proof,
          first: outcomes,
          search:,
          fixes: candidates,
        ),
      )
    Error(error) ->
      FixOutcome(
        exit_code: 2,
        output: "fix wrote nothing: " <> format_fix_error(error),
      )
  }
}

/// 0 when each fix was made, and 1 when a fix failed its proof, so a script
/// sees that a part of the fixes is not made.
fn get_made_exit_code(search: Search(Group, Passed, FixError)) -> Int {
  case search.bad {
    [] -> 0
    _ -> 1
  }
}

/// Tries all fixes. When a proof fails, it searches the groups of files in
/// halves, so one wrong fix does not stop the others.
fn run_fix_search(
  run: FixRun,
  baseline baseline: Baseline,
  outcomes outcomes: List(FileOutcome),
  candidates candidates: List(ProblemFix),
) -> Search(Group, Passed, FixError) {
  let started = get_microseconds()
  let first =
    run_fix_try(run, baseline:, outcomes:)
    |> run_try_report(1, files: length(get_all_fix_paths(candidates)), started:)
  run_search_after_first(first, run:, baseline:, outcomes:, candidates:)
}

/// The search after the first try with all fixes.
fn run_search_after_first(
  first: Result(Passed, FixError),
  run run: FixRun,
  baseline baseline: Baseline,
  outcomes outcomes: List(FileOutcome),
  candidates candidates: List(ProblemFix),
) -> Search(Group, Passed, FixError) {
  case first, result.map_error(first, is_outside_change) {
    Ok(passed), _ ->
      Search(good: [], passed: Ok(passed), bad: [], tries: 1, stopped: None)
    // With no fix the package fails too, so each set of fixes fails: a
    // search would only run the build or the tests again.
    Error(error), Error(True) ->
      Search(
        good: [],
        passed: Error(Nil),
        bad: [],
        tries: 1,
        stopped: Some(error),
      )
    Error(error), _ ->
      run_half_search(
        get_groups(candidates),
        error:,
        try_groups: run_group_try,
        context: TryContext(run:, baseline:, outcomes:),
        stops: is_outside_change,
      )
  }
}

/// One try of the search: the files of the package again, then the fixes
/// of the groups.
fn run_group_try(
  context: TryContext,
  groups: List(Group),
  number number: Int,
) -> Result(Passed, FixError) {
  let TryContext(run:, baseline:, outcomes:) = context
  let paths = flatten(groups)
  let started = get_microseconds()
  {
    use Nil <- try(copy_fresh_package(run))
    run_fix_try(
      FixRun(..run, allowed: Some(from_list(paths))),
      baseline:,
      outcomes:,
    )
  }
  |> run_try_report(number, files: length(paths), started:)
}

/// An error that no set of fixes can pass: the package with no fix fails
/// too. A search stops at it.
fn is_outside_change(error: FixError) -> Bool {
  case error {
    BuildFailsWithoutFixes(..)
    | TestsFailed(without: FailWithoutFixes(..), ..) -> True
    _ -> False
  }
}

/// Makes one try, then prints to stderr its number, the number of files
/// that its fixes may change and its time. A run with many tries takes
/// long, and the line shows that it goes on.
fn run_try_report(
  result: Result(Passed, FixError),
  number: Int,
  files files: Int,
  started started: Int,
) -> Result(Passed, FixError) {
  println_error(format_try_line(
    number,
    files:,
    microseconds: get_microseconds() - started,
  ))
  result
}

fn format_try_line(
  number: Int,
  files files: Int,
  microseconds microseconds: Int,
) -> String {
  let tenths = microseconds / 100_000
  "fix: try "
  <> to_string(number)
  <> ", "
  <> format_count(files, one: "file", more: "files")
  <> ", "
  <> to_string(tenths / 10)
  <> "."
  <> to_string(tenths % 10)
  <> " s"
}

/// The try that passed, or why nothing passed. When the fixes are one group,
/// the error is the error of its try.
fn get_passed(
  search: Search(Group, Passed, FixError),
  fixes fixes: List(ProblemFix),
) -> Result(Passed, FixError) {
  case search.stopped, search.passed, search.bad {
    Some(error), _, _ -> Error(error)
    None, Ok(passed), _ -> Ok(passed)
    None, Error(Nil), [#(_group, error)] -> Error(error)
    None, Error(Nil), bad ->
      Error(EachFixFailed(bad:, tries: search.tries, fixes:))
  }
}

/// One try: the rounds in the copy, then each proof.
fn run_fix_try(
  run: FixRun,
  baseline baseline: Baseline,
  outcomes outcomes: List(FileOutcome),
) -> Result(Passed, FixError) {
  use rounds <- try(run_rounds(
    run,
    Rounds(
      outcomes:,
      made: [],
      changed: set.new(),
      formatted: set.new(),
      held: [],
      originals: dict.new(),
      waited: set.new(),
      recent: [],
    ),
    1,
  ))
  use Nil <- try(
    validate_fixed_copy(run, baseline, rounds, outcomes)
    |> result.map_error(run_unfixed_build_check(run, _)),
  )
  use proof <- try(load_test_proof(run, rounds))
  use texts <- try(
    set.to_list(rounds.changed)
    |> sort(string.compare)
    |> try_map(load_copy_file(run, _)),
  )
  Ok(Passed(rounds:, proof:, texts:))
}

/// A build that fails after the fixes, while the package with no fix
/// builds, comes from the fixes. When the package with no fix does not
/// build either, the error says so, and the copy has no fix.
fn run_unfixed_build_check(run: FixRun, error: FixError) -> FixError {
  case error {
    FixedBuildFailed(..) -> result.unwrap_error(build_without_fixes(run), error)
    _ -> error
  }
}

fn build_without_fixes(run: FixRun) -> Result(String, FixError) {
  use Nil <- try(copy_fresh_package(run))
  build_copy(run, BuildFailsWithoutFixes)
}

/// The groups of the files that the fixes change, sorted.
fn get_groups(candidates: List(ProblemFix)) -> List(Group) {
  candidates
  |> map(get_fix_paths)
  |> fold([], add_to_groups)
  |> map(sort(_, string.compare))
  |> sort(compare_groups)
}

/// Joins the paths with each group that shares one of them.
fn add_to_groups(groups: List(Group), paths: List(String)) -> List(Group) {
  let #(joined, apart) = partition(groups, has_shared_path(_, paths))
  [unique(flatten([paths, ..joined])), ..apart]
}

fn has_shared_path(group: Group, paths: List(String)) -> Bool {
  any(group, contains(paths, _))
}

fn compare_groups(a: Group, b: Group) -> Order {
  string.compare(join(a, "\n"), join(b, "\n"))
}

/// Puts the files of the package in the copy again, so the next try starts
/// from the files that the person has.
fn copy_fresh_package(run: FixRun) -> Result(Nil, FixError) {
  use entries <- try(convert_file_error_to_fix_error(
    read_directory(run.root),
    run.root,
  ))
  use _ <- try(
    entries
    |> filter(is_copied_entry)
    |> try_map(copy_entry_again(_, run)),
  )
  set_copy_paths(run.root, copy: run.copy)
}

fn copy_entry_again(entry: String, run: FixRun) -> Result(Nil, FixError) {
  use Nil <- try(delete_if_there(run.copy <> "/" <> entry))
  copy_entry(entry, root: run.root, copy: run.copy)
}

/// The fixes of the problems that the run may make: safe ones, and the
/// unsafe ones with `--unsafe`, of the rules that `--rule` names. With
/// `--choose`, only the suggestion at its place.
fn get_candidates(
  outcomes: List(FileOutcome),
  flags: FixFlags,
) -> List(ProblemFix) {
  case flags.choose {
    None -> filter(get_all_fixes(outcomes), is_allowed(_, flags))
    Some(choice) ->
      find_suggestions(outcomes)
      |> filter_map(get_chosen(_, choice))
  }
}

fn get_all_fixes(outcomes: List(FileOutcome)) -> List(ProblemFix) {
  outcomes
  |> filter_map(get_report)
  |> flat_map(get_report_fixes)
}

fn get_chosen(
  entry: #(Choice, ProblemFix),
  choice: Choice,
) -> Result(ProblemFix, Nil) {
  case entry.0 == choice {
    True -> Ok(entry.1)
    False -> Error(Nil)
  }
}

fn create_choice(
  path: List(String),
  line line: String,
  number number: String,
) -> Result(Choice, Nil) {
  use line <- try(parse_positive(line))
  use number <- try(parse_positive(number))
  case join(path, ":") {
    "" -> Error(Nil)
    path -> Ok(Choice(path:, line:, number:))
  }
}

fn parse_positive(text: String) -> Result(Int, Nil) {
  case parse(text) {
    Ok(value) if value > 0 -> Ok(value)
    Ok(_) | Error(Nil) -> Error(Nil)
  }
}

/// Each suggestion with its place: the file and the line of its problem,
/// and its number among the suggestions of that line, in the order of the
/// report.
fn find_suggestions(
  outcomes: List(FileOutcome),
) -> List(#(Choice, ProblemFix)) {
  get_all_fixes(outcomes)
  |> filter(is_suggestion)
  |> fold(#(dict.new(), []), add_numbered)
  |> pair_second
  |> reverse
}

fn is_suggestion(candidate: ProblemFix) -> Bool {
  candidate.fix.safety == Suggestion
}

fn add_numbered(
  state: #(Dict(#(String, Int), Int), List(#(Choice, ProblemFix))),
  candidate: ProblemFix,
) -> #(Dict(#(String, Int), Int), List(#(Choice, ProblemFix))) {
  let key = #(candidate.problem.path, candidate.problem.line)
  let number = result.unwrap(get(state.0, key), 0) + 1
  #(insert(state.0, key, number), [
    #(Choice(path: key.0, line: key.1, number:), candidate),
    ..state.1
  ])
}

fn pair_second(pair: #(a, b)) -> b {
  pair.1
}

fn get_report(outcome: FileOutcome) -> Result(LintReport, Nil) {
  result.replace_error(outcome.report, Nil)
}

fn get_report_fixes(report: LintReport) -> List(ProblemFix) {
  report.fixes
}

fn is_allowed(candidate: ProblemFix, flags: FixFlags) -> Bool {
  is_safe_enough(candidate, flags) && is_chosen_rule(candidate, flags)
}

/// A safe fix, or an unsafe fix with `--unsafe`. A suggestion runs only
/// with `--choose`.
fn is_safe_enough(candidate: ProblemFix, flags: FixFlags) -> Bool {
  case candidate.fix.safety {
    Safe -> True
    Unsafe(..) -> flags.unsafe
    Suggestion -> False
  }
}

/// Each rule with no `--rule`, else the rules that `--rule` names.
fn is_chosen_rule(candidate: ProblemFix, flags: FixFlags) -> Bool {
  flags.rules == [] || contains(flags.rules, candidate.problem.rule)
}

/// The files that a fix changes: the file of its problem, and each file
/// that an edit names.
fn get_fix_paths(candidate: ProblemFix) -> List(String) {
  unique([candidate.problem.path, ..map(candidate.fix.edits, get_edit_path)])
}

fn get_all_fix_paths(candidates: List(ProblemFix)) -> List(String) {
  flat_map(candidates, get_fix_paths)
  |> unique
  |> sort(string.compare)
}

fn get_edit_path(edit: Edit) -> String {
  edit.path
}

fn is_plain_relative(parts: List(String)) -> Bool {
  is_copied_top(parts) && !any(parts, is_dot_part)
}

/// A path such as `src/shop/cart.gleam`: from the root, with no empty, `.`
/// or `..` part. The first part is not the build or the Git folder, which the copy
/// leaves out.
fn is_copied_top(parts: List(String)) -> Bool {
  list.first(parts)
  |> result.map(is_copied_entry)
  |> result.unwrap(False)
}

fn is_dot_part(part: String) -> Bool {
  contains(["", ".", ".."], part)
}

/// Each path that the fix changes is plain, names a file of the package in
/// `root`, and has no link on it: a write through a link changes a file
/// that can be outside the package. One look at each step of a path gives
/// all three facts, so no second look can disagree with the first.
fn validate_fix_paths(
  candidate: ProblemFix,
  root root: String,
) -> Result(Nil, FixError) {
  try_each(get_fix_paths(candidate), validate_fix_path(
    _,
    rule: candidate.problem.rule,
    root:,
  ))
}

fn validate_fix_path(
  path: String,
  rule rule: String,
  root root: String,
) -> Result(Nil, FixError) {
  case is_plain_relative(split(path, "/")) {
    False -> Error(EditPathRefused(rule:, path:))
    True ->
      try_each(get_path_steps(path), validate_path_step(_, path:, rule:, root:))
  }
}

fn validate_path_step(
  step: String,
  path path: String,
  rule rule: String,
  root root: String,
) -> Result(Nil, FixError) {
  let full = join_root(root, step)
  link_info(full) |> validate_step_info(full:, step:, path:, rule:)
}

/// A step that is not there refuses the path.
fn validate_step_info(
  looked: Result(FileInfo, FileError),
  full full: String,
  step step: String,
  path path: String,
  rule rule: String,
) -> Result(Nil, FixError) {
  case looked {
    Ok(info) -> validate_step_kind(file_info_type(info), step:, path:, rule:)
    Error(Enoent) -> Error(EditPathRefused(rule:, path:))
    Error(cause) -> Error(SystemFailed(ReadFailed(full, cause)))
  }
}

/// A link refuses the path. Each step before the last is a folder, and the
/// last is a file.
fn validate_step_kind(
  kind: FileType,
  step step: String,
  path path: String,
  rule rule: String,
) -> Result(Nil, FixError) {
  case kind, step == path {
    Symlink, _ -> Error(LinkedFile(step))
    File, True | Directory, False -> Ok(Nil)
    _, _ -> Error(EditPathRefused(rule:, path:))
  }
}

/// `src`, `src/shop` and `src/shop/cart.gleam` for `src/shop/cart.gleam`.
fn get_path_steps(path: String) -> List(String) {
  split(path, "/")
  |> fold([], add_path_step)
  |> reverse
}

fn add_path_step(steps: List(String), part: String) -> List(String) {
  case steps {
    [] -> [part]
    [last, ..] -> [last <> "/" <> part, ..steps]
  }
}

// --- The copy ---------------------------------------------------------------

/// Copies the package without its build and its Git folder, and then the
/// downloaded packages, so the copy builds with no download. Each path
/// dependency of the copy names its real folder.
fn copy_package(root: String, copy: String) -> Result(Nil, FixError) {
  use Nil <- try(convert_file_error_to_fix_error(
    create_directory_all(copy),
    copy,
  ))
  use entries <- try(convert_file_error_to_fix_error(read_directory(root), root))
  use _ <- try(
    entries
    |> filter(is_copied_entry)
    |> try_map(copy_entry(_, root, copy)),
  )
  use Nil <- try(set_copy_paths(root, copy:))
  copy_downloaded(root, copy)
}

/// The path dependencies of gleam.toml and manifest.toml in the copy name
/// the real folders. A file that does not parse stops the fix with the
/// file of the package.
fn set_copy_paths(root: String, copy copy: String) -> Result(Nil, FixError) {
  use Nil <- try(
    apply_file_change(copy <> "/gleam.toml", set_config_paths(_, root:)),
  )
  apply_file_change(copy <> "/manifest.toml", set_manifest_paths(_, root:))
}

fn copy_downloaded(root: String, copy: String) -> Result(Nil, FixError) {
  let packages = root <> "/build/packages"
  use found <- try(
    load_folder_presence(packages) |> result.map_error(SystemFailed),
  )
  case found {
    True ->
      convert_copy_error_to_fix_error(copy_folder(
        at: packages,
        to: copy <> "/build/packages",
      ))
    False -> Ok(Nil)
  }
}

/// Changes the text of a file of the copy, when the package has the file.
fn apply_file_change(
  path: String,
  change: fn(String) -> Result(String, Failure),
) -> Result(Nil, FixError) {
  use found <- try(convert_file_error_to_fix_error(is_file(path), path))
  case found {
    True -> save_changed_file(path, change)
    False -> Ok(Nil)
  }
}

fn save_changed_file(
  path: String,
  change: fn(String) -> Result(String, Failure),
) -> Result(Nil, FixError) {
  use text <- try(convert_file_error_to_fix_error(read(path), path))
  use changed <- try(change(text) |> result.map_error(SystemFailed))
  convert_file_error_to_fix_error(write(to: path, contents: changed), path)
}

fn is_copied_entry(entry: String) -> Bool {
  entry != "build" && entry != ".git"
}

fn copy_entry(
  entry: String,
  root root: String,
  copy copy: String,
) -> Result(Nil, FixError) {
  let from = join_root(root, entry)
  let to = copy <> "/" <> entry
  use folder <- try(convert_file_error_to_fix_error(is_directory(from), from))
  case folder {
    True -> convert_copy_error_to_fix_error(copy_folder(at: from, to:))
    False -> convert_file_error_to_fix_error(copy_file(at: from, to:), from)
  }
}

/// The proofs build the package for Erlang, so the package must have the
/// Erlang target. A `gleam.toml` that names no target has the target of
/// Gleam when it names none: Erlang.
fn validate_target(root: String) -> Result(Nil, FixError) {
  use target <- try(load_target(root))
  case target {
    None | Some("erlang") -> Ok(Nil)
    Some(other) -> Error(NotErlangTarget(other))
  }
}

/// The target that gleam.toml names, or `None` when it names none.
fn load_target(root: String) -> Result(Option(String), FixError) {
  let path = join_root(root, "gleam.toml")
  {
    use text <- try(load_text(path))
    use document <- try(parse_toml(text, path:))
    get_toml_text(document, key: ["target"], path:)
  }
  |> result.map_error(SystemFailed)
}

fn load_package_name(root: String) -> Result(String, FixError) {
  let path = join_root(root, "gleam.toml")
  {
    use text <- try(load_text(path))
    use document <- try(parse_toml(text, path:))
    require_toml_text(document, key: ["name"], path:)
  }
  |> result.map_error(SystemFailed)
}

// --- The proofs -------------------------------------------------------------

/// The warnings, the compiled code and the public interface of the copy
/// before any fix.
fn get_baseline(run: FixRun) -> Result(Baseline, FixError) {
  use output <- try(build_copy(run, BuildFailed))
  use interface <- try(run_interface_export(run, "before"))
  Ok(Baseline(
    warnings: count_warnings(output),
    code: get_compiled_code(get_artefacts(run)),
    interface:,
  ))
}

/// Builds the package of the copy from nothing, so the compiler prints each
/// warning again.
fn build_copy(
  run: FixRun,
  error: fn(String) -> FixError,
) -> Result(String, FixError) {
  use Nil <- try(delete_if_there(
    run.copy <> "/build/dev/erlang/" <> run.package,
  ))
  let #(status, output) = run_gleam(run, ["build"])
  use <- require_success(status, error(output))
  Ok(output)
}

/// Goes on when the program exited with 0.
fn require_success(
  status: Int,
  or error: FixError,
  then next: fn() -> Result(a, FixError),
) -> Result(a, FixError) {
  case status {
    0 -> next()
    _ -> Error(error)
  }
}

fn get_artefacts(run: FixRun) -> String {
  run.copy <> "/build/dev/erlang/" <> run.package <> "/_gleam_artefacts"
}

fn run_interface_export(run: FixRun, name: String) -> Result(String, FixError) {
  let path = run.copy <> "/build/fix_interface_" <> name <> ".json"
  let #(status, output) =
    run_gleam(run, ["export", "package-interface", "--out", path])
  use <- require_success(status, BuildFailed(output))
  load_text(path) |> result.map_error(SystemFailed)
}

fn run_gleam(run: FixRun, arguments: List(String)) -> #(Int, String) {
  run_program("gleam", arguments, run.copy)
}

/// Formats the modules of the copy that the fixes changed.
fn format_copy_files(
  run: FixRun,
  paths: List(String),
) -> Result(Nil, FixError) {
  let arguments = ["format", ..paths]
  case run_gleam(run, arguments) {
    #(0, _) -> Ok(Nil)
    #(exit_code, output) ->
      Error(create_gleam_error(run, arguments:, exit_code:, output:))
  }
}

fn create_gleam_error(
  run: FixRun,
  arguments arguments: List(String),
  exit_code exit_code: Int,
  output output: String,
) -> FixError {
  SystemFailed(RunFailed(
    program: "gleam",
    arguments:,
    folder: run.copy,
    exit_code:,
    output:,
  ))
}

/// Deletes the file or the folder at `path`. A path that is not there is
/// already deleted.
fn delete_if_there(path: String) -> Result(Nil, FixError) {
  case delete(path) {
    Ok(Nil) | Error(Enoent) -> Ok(Nil)
    Error(cause) -> Error(SystemFailed(WriteFailed(path, cause)))
  }
}

fn create_write_error(path: String, cause: FileError) -> FixError {
  SystemFailed(WriteFailed(path, cause))
}

fn count_warnings(output: String) -> Int {
  split(output, "\n")
  |> filter(starts_with(_, "warning:"))
  |> length
}

/// After the rounds: the code compiles with no new warning, and with only
/// safe fixes the compiled code and the public interface are the same.
/// In each file no rule has more problems, and the comments are the same.
fn validate_fixed_copy(
  run: FixRun,
  baseline baseline: Baseline,
  rounds rounds: Rounds,
  first first: List(FileOutcome),
) -> Result(Nil, FixError) {
  use output <- try(build_copy(run, FixedBuildFailed))
  let warnings = count_warnings(output)
  use Nil <- try(validate_warnings(baseline.warnings, warnings))
  use Nil <- try(validate_problem_counts(first, rounds.outcomes))
  let #(modules, texts) = partition(get_original_files(rounds), is_module_file)
  use Nil <- try(try_each(modules, validate_same_comments(run, _)))
  case any(rounds.made, is_unproved_made) {
    True -> Ok(Nil)
    False -> {
      use Nil <- try(try_each(texts, validate_changed_text(run, _)))
      validate_same_code(run, baseline)
    }
  }
}

/// Runs the tests of the copy after the fixes. The compiled code can be the
/// same apart from its lines, and a test can still read a line, as a test
/// of coverage or of a stack trace does. So the tests must pass.
fn load_test_proof(run: FixRun, rounds: Rounds) -> Result(TestProof, FixError) {
  let test_module = run.copy <> "/test/" <> run.package <> "_test.gleam"
  run_tests_when_made(rounds.made, found: load_file_presence(test_module), run:)
}

fn run_tests_when_made(
  made: List(Made),
  found found: Result(Bool, Failure),
  run run: FixRun,
) -> Result(TestProof, FixError) {
  case made, found {
    [], _ -> Ok(NothingToTest)
    _, Ok(True) -> run_tests(run, made:)
    _, Ok(False) -> Ok(NoTestModule)
    _, Error(failure) -> Error(SystemFailed(failure))
  }
}

/// `gleam test` in the copy with the fixes. When it fails, the tests run
/// again on the package with no fix, so the output says only what is
/// certain: whether the fixes or the package make them fail.
fn run_tests(
  run: FixRun,
  made made: List(Made),
) -> Result(TestProof, FixError) {
  let #(status, output) = run_gleam(run, ["test"])
  use <- guard(status == 0, Ok(TestsPassed))
  use Nil <- try(copy_fresh_package(run))
  let without = case run_gleam(run, ["test"]) {
    #(0, _) -> PassWithoutFixes
    #(_, without_output) -> FailWithoutFixes(without_output)
  }
  Error(TestsFailed(output:, without:, made:))
}

/// An unsafe fix or a suggestion: the proof of the same code does not
/// hold for it.
fn is_unproved_made(made: Made) -> Bool {
  made.safety != Safe
}

fn is_suggestion_made(made: Made) -> Bool {
  made.safety == Suggestion
}

fn validate_warnings(before: Int, after: Int) -> Result(Nil, FixError) {
  case after > before {
    True -> Error(NewWarnings(before:, after:))
    False -> Ok(Nil)
  }
}

/// The proof of the same code does not see a file that is not a module,
/// so the kind of the file must prove that the safe fixes keep the package.
fn validate_changed_text(
  run: FixRun,
  file: #(String, String),
) -> Result(Nil, FixError) {
  let #(path, before) = file
  use after <- try(load_copy_text(run, path))
  validate_text(path, before:, after:)
  |> result.map_error(TextRefused(path, _))
}

fn validate_same_code(
  run: FixRun,
  baseline: Baseline,
) -> Result(Nil, FixError) {
  let code = get_compiled_code(get_artefacts(run))
  let changed =
    code
    |> filter(is_changed_module(_, baseline.code))
    |> map(get_module_name)
  use interface <- try(run_interface_export(run, "after"))
  validate_code_change(changed, same_interface: interface == baseline.interface)
}

fn validate_code_change(
  changed: List(String),
  same_interface same_interface: Bool,
) -> Result(Nil, FixError) {
  case changed, same_interface {
    [], True -> Ok(Nil)
    [], False -> Error(InterfaceChanged)
    _, _ -> Error(CodeChanged(changed))
  }
}

fn is_changed_module(
  module: #(String, String),
  before: List(#(String, String)),
) -> Bool {
  !contains(before, module)
}

fn get_module_name(module: #(String, String)) -> String {
  module.0
}

/// For each file, no rule has more problems after the fixes than before.
fn validate_problem_counts(
  first: List(FileOutcome),
  last: List(FileOutcome),
) -> Result(Nil, FixError) {
  let before = count_problems(first)
  case find(dict.to_list(count_problems(last)), has_risen(_, before)) {
    Ok(#(#(path, rule), _)) -> Error(ProblemsRose(path:, rule:))
    Error(Nil) -> Ok(Nil)
  }
}

fn has_risen(
  entry: #(#(String, String), Int),
  before: Dict(#(String, String), Int),
) -> Bool {
  entry.1 > result.unwrap(get(before, entry.0), 0)
}

/// The number of problems of each file and rule.
fn count_problems(outcomes: List(FileOutcome)) -> Dict(#(String, String), Int) {
  outcomes
  |> filter_map(get_report)
  |> flat_map(get_problem_keys)
  |> fold(dict.new(), add_count)
}

fn get_problem_keys(report: LintReport) -> List(#(String, String)) {
  map(report.problems, get_problem_key)
}

fn get_problem_key(problem: Problem) -> #(String, String) {
  #(problem.path, problem.rule)
}

fn add_count(
  counts: Dict(#(String, String), Int),
  key: #(String, String),
) -> Dict(#(String, String), Int) {
  insert(counts, key, result.unwrap(get(counts, key), 0) + 1)
}

/// Each changed file has the same comment lines as before, in any order.
fn validate_same_comments(
  run: FixRun,
  file: #(String, String),
) -> Result(Nil, FixError) {
  let #(path, before) = file
  use after <- try(load_copy_text(run, path))
  case get_comment_lines(before) == get_comment_lines(after) {
    True -> Ok(Nil)
    False -> Error(CommentsChanged(path))
  }
}

fn load_copy_text(run: FixRun, path: String) -> Result(String, FixError) {
  load_text(run.copy <> "/" <> path) |> result.map_error(SystemFailed)
}

fn get_comment_lines(text: String) -> List(String) {
  split(text, "\n")
  |> map(trim)
  |> filter(starts_with(_, "//"))
  |> sort(string.compare)
}

// --- The rounds -------------------------------------------------------------

/// One round makes, in each file, the fixes of one rule, then formats the
/// changed files and runs the rules again. Each fix must remove its
/// problem. The rounds end when a run finds no fix that it can make.
fn run_rounds(
  run: FixRun,
  rounds rounds: Rounds,
  round round: Int,
) -> Result(Rounds, FixError) {
  let candidates = get_candidates(rounds.outcomes, run.flags)
  use Nil <- try(try_each(candidates, validate_fix_paths(_, root: run.copy)))
  use rounds <- try(validate_new_files(run, rounds:, candidates:))
  run_more_rounds(
    filter(candidates, is_open_candidate(_, rounds:, allowed: run.allowed)),
    run:,
    rounds:,
    round:,
  )
}

/// Stops when no fix is left, fails after the last round, else runs the
/// next round. A suggestion of `--choose` is one fix, so its run has one
/// round: the next suggestion at the same place is another one.
fn run_more_rounds(
  candidates: List(ProblemFix),
  run run: FixRun,
  rounds rounds: Rounds,
  round round: Int,
) -> Result(Rounds, FixError) {
  case candidates, round > most_rounds, run.flags.choose, round {
    [], _, _, _ -> Ok(rounds)
    _, _, Some(_), round if round > 1 -> Ok(rounds)
    _, True, _, _ -> Error(TooManyRounds(rules: unique(flatten(rounds.recent))))
    _, False, _, _ -> run_next_round(run, rounds:, candidates:, round:)
  }
}

fn run_next_round(
  run: FixRun,
  rounds rounds: Rounds,
  candidates candidates: List(ProblemFix),
  round round: Int,
) -> Result(Rounds, FixError) {
  use rounds <- try(run_round(run, rounds, candidates))
  run_rounds(run, rounds, round + 1)
}

/// The formatter would change other lines of a file that is not formatted,
/// so a file gets fixes only when it was formatted before any fix. Each
/// file that a fix changes counts, not only the file of its problem.
fn validate_new_files(
  run: FixRun,
  rounds rounds: Rounds,
  candidates candidates: List(ProblemFix),
) -> Result(Rounds, FixError) {
  let paths =
    candidates
    |> flat_map(get_fix_paths)
    |> unique
    |> filter(is_new_file(_, rounds))
  use formatted_paths <- try(try_map(paths, run_format_check(run, _)))
  let #(formatted, held) = partition(formatted_paths, is_kept)
  use erlang_paths <- try(
    try_map(map(formatted, get_kept_path), load_erlang_presence(run, _)),
  )
  let #(provable, outside) = partition(erlang_paths, is_kept)
  Ok(
    Rounds(
      ..rounds,
      formatted: union(
        rounds.formatted,
        from_list(map(provable, get_kept_path)),
      ),
      held: flatten([
        rounds.held,
        map(map(held, get_kept_path), create_unformatted_hold),
        map(map(outside, get_kept_path), create_outside_erlang_hold),
      ]),
    ),
  )
}

fn is_kept(pair: #(String, Bool)) -> Bool {
  pair.1
}

fn get_kept_path(pair: #(String, Bool)) -> String {
  pair.0
}

/// A path with whether the Erlang build has all the code of the file, so
/// the proofs cover each fix in it. A file that is not a module has no code
/// for a target.
fn load_erlang_presence(
  run: FixRun,
  path: String,
) -> Result(#(String, Bool), FixError) {
  use <- require_module(path)
  let full = run.copy <> "/" <> path
  {
    use text <- try(load_text(full))
    use module <- try(parse_gleam(text, path: full))
    Ok(#(path, !has_code_outside_erlang(module)))
  }
  |> result.map_error(SystemFailed)
}

/// A path that is not a module counts as kept.
fn require_module(
  path: String,
  next: fn() -> Result(#(String, Bool), FixError),
) -> Result(#(String, Bool), FixError) {
  case is_module_path(path) {
    True -> next()
    False -> Ok(#(path, True))
  }
}

fn create_outside_erlang_hold(path: String) -> Held {
  Held(path:, reason: OutsideErlang)
}

fn is_new_file(path: String, rounds: Rounds) -> Bool {
  !set.contains(rounds.formatted, path) && !is_held(path, rounds)
}

fn is_held(path: String, rounds: Rounds) -> Bool {
  any(rounds.held, has_held_path(_, path))
}

fn has_held_path(held: Held, path: String) -> Bool {
  held.path == path
}

fn create_unformatted_hold(path: String) -> Held {
  Held(path:, reason: NotFormatted)
}

/// A path with whether the file is formatted. Gleam formats only its
/// modules, so another file counts as formatted. `gleam format --check`
/// exits with 1 and says so for a file that is not formatted; any other
/// failure, such as a syntax error, stops the run.
fn run_format_check(
  run: FixRun,
  path: String,
) -> Result(#(String, Bool), FixError) {
  use <- require_module(path)
  let arguments = ["format", "--check", path]
  run_gleam(run, arguments) |> validate_format_exit(run:, arguments:, path:)
}

/// `gleam format --check` ends with 1 when a file is not formatted.
fn validate_format_exit(
  ran: #(Int, String),
  run run: FixRun,
  arguments arguments: List(String),
  path path: String,
) -> Result(#(String, Bool), FixError) {
  case ran {
    #(0, _) -> Ok(#(path, True))
    #(1, output) -> validate_format_output(run, arguments:, output:, path:)
    #(exit_code, output) ->
      Error(create_gleam_error(run, arguments:, exit_code:, output:))
  }
}

/// The output of `gleam format --check` that exited with 1: a file that is
/// not formatted, or another failure.
fn validate_format_output(
  run: FixRun,
  arguments arguments: List(String),
  output output: String,
  path path: String,
) -> Result(#(String, Bool), FixError) {
  case string.contains(output, unformatted_words) {
    True -> Ok(#(path, False))
    False -> Error(create_gleam_error(run, arguments:, exit_code: 1, output:))
  }
}

/// Each file that the fix changes is formatted and not held.
fn is_open_candidate(
  candidate: ProblemFix,
  rounds rounds: Rounds,
  allowed allowed: Option(Set(String)),
) -> Bool {
  all(get_fix_paths(candidate), is_open_path(_, rounds))
  && all(get_fix_paths(candidate), is_allowed_path(_, allowed))
}

/// Each file, or the files of the groups that this try makes.
fn is_allowed_path(path: String, allowed: Option(Set(String))) -> Bool {
  case allowed {
    None -> True
    Some(paths) -> set.contains(paths, path)
  }
}

fn is_open_path(path: String, rounds: Rounds) -> Bool {
  set.contains(rounds.formatted, path) && !is_held(path, rounds)
}

fn get_candidate_path(candidate: ProblemFix) -> String {
  candidate.problem.path
}

fn run_round(
  run: FixRun,
  rounds rounds: Rounds,
  candidates candidates: List(ProblemFix),
) -> Result(Rounds, FixError) {
  use applied <- try(
    candidates
    |> group(get_candidate_path)
    |> dict.to_list
    |> map(create_chosen)
    |> omit_overlapping_chosen
    |> try_map(apply_file_fixes(_, run:, waited: rounds.waited)),
  )
  let #(written, overlapping) = partition(applied, is_written)
  let originals = flat_map(written, get_applied_originals)
  let paths = map(originals, get_pair_path)
  let chosen = map(written, get_applied_chosen)
  use Nil <- try(format_copy_files(run, filter(paths, is_module_path)))
  let outcomes = run.check(run.copy)
  use Nil <- try(
    try_each(chosen, validate_removed(_, rounds.outcomes, outcomes)),
  )
  Ok(
    Rounds(
      ..rounds,
      outcomes:,
      made: append(rounds.made, flat_map(chosen, get_made)),
      changed: union(rounds.changed, from_list(paths)),
      held: append(rounds.held, map(overlapping, create_overlapping_hold)),
      originals: merge(dict.from_list(originals), rounds.originals),
      waited: from_list(flat_map(written, get_applied_waited)),
      recent: take([unique(map(chosen, get_chosen_rule)), ..rounds.recent], 2),
    ),
  )
}

/// The fixes of files that share no changed file with the fixes before
/// them. The others wait for the next round, because the places of their
/// edits are in the text before this round.
fn omit_overlapping_chosen(chosen: List(Chosen)) -> List(Chosen) {
  fold(chosen, #(set.new(), []), add_if_apart).1
  |> reverse
}

fn add_if_apart(
  state: #(Set(String), List(Chosen)),
  chosen: Chosen,
) -> #(Set(String), List(Chosen)) {
  let paths = flat_map(chosen.fixes, get_fix_paths)
  case any(paths, set.contains(state.0, _)) {
    True -> state
    False -> #(union(state.0, from_list(paths)), [chosen, ..state.1])
  }
}

fn get_applied_originals(applied: Applied) -> List(#(String, String)) {
  applied.originals
}

fn get_pair_path(file: #(String, String)) -> String {
  file.0
}

fn is_written(applied: Applied) -> Bool {
  case applied {
    Written(..) -> True
    Overlapping(..) -> False
  }
}

fn get_applied_chosen(applied: Applied) -> Chosen {
  applied.chosen
}

fn get_chosen_rule(chosen: Chosen) -> String {
  chosen.rule
}

fn get_applied_waited(applied: Applied) -> List(#(String, String)) {
  applied.waited
}

fn create_overlapping_hold(applied: Applied) -> Held {
  Held(path: applied.chosen.path, reason: EditsOverlap)
}

/// The fixes of the rule of the first problem of the file, in the order
/// that the rule gave them. `group` gives the fixes of a file in the
/// reverse order, so this turns them back.
fn create_chosen(entry: #(String, List(ProblemFix))) -> Chosen {
  let path = entry.0
  let candidates = reverse(entry.1)
  let rule =
    sort(candidates, compare_candidates)
    |> list.first
    |> result.map(get_candidate_rule)
    |> result.unwrap("")
  Chosen(path:, rule:, fixes: filter(candidates, has_rule(_, rule)))
}

fn compare_candidates(a: ProblemFix, b: ProblemFix) -> Order {
  int.compare(a.problem.span.start, b.problem.span.start)
}

fn get_candidate_rule(candidate: ProblemFix) -> String {
  candidate.problem.rule
}

fn has_rule(candidate: ProblemFix, rule: String) -> Bool {
  candidate.problem.rule == rule
}

fn get_fix_edits(candidate: ProblemFix) -> List(Edit) {
  candidate.fix.edits
}

/// Writes the edits of the fixes in the copy, each one to the file that it
/// names. A fix that overlaps a fix before it waits for the next round. The
/// tool holds the file when a fix has edits that overlap each other, or
/// when a fix waits again for the same fix as in the round before: then
/// the two undo each other.
fn apply_file_fixes(
  chosen: Chosen,
  run run: FixRun,
  waited waited: Set(#(String, String)),
) -> Result(Applied, FixError) {
  let selected =
    fold(sort(chosen.fixes, compare_candidates), Selected([], [], []), add_fix)
  let taken = reverse(selected.taken)
  let edits = flat_map(taken, get_fix_edits)
  use originals <- try(
    unique(map(flat_map(chosen.fixes, get_fix_edits), get_edit_path))
    |> try_map(load_copy_file(run, _)),
  )
  case selected.broken, any(selected.waited, set.contains(waited, _)) {
    [], False -> {
      use fixed <- try(try_map(originals, apply_path_edits(_, edits)))
      try_each(fixed, save_copy_file(run, _))
      |> result.replace(Written(
        chosen: Chosen(..chosen, fixes: taken),
        originals:,
        waited: selected.waited,
      ))
    }
    _, _ -> Ok(Overlapping(chosen:, originals:, waited: []))
  }
}

/// Takes the fix when its edits overlap neither each other nor a fix taken
/// before it.
fn add_fix(selected: Selected, candidate: ProblemFix) -> Selected {
  case
    has_overlapping_edits(candidate.fix.edits),
    find(selected.taken, overlaps(_, candidate.fix.edits))
  {
    True, _ -> Selected(..selected, broken: [candidate, ..selected.broken])
    False, Ok(taken) ->
      Selected(..selected, waited: [
        #(get_fix_key(candidate), get_fix_key(taken)),
        ..selected.waited
      ])
    False, Error(Nil) ->
      Selected(..selected, taken: [candidate, ..selected.taken])
  }
}

fn overlaps(taken: ProblemFix, edits: List(Edit)) -> Bool {
  has_overlapping_edits(append(taken.fix.edits, edits))
}

/// A fix by its rule, its problem and its title, which stay the same from
/// one round to the next while its place moves.
fn get_fix_key(candidate: ProblemFix) -> String {
  candidate.problem.rule
  <> "\n"
  <> candidate.problem.message
  <> "\n"
  <> candidate.fix.title
}

fn load_copy_file(
  run: FixRun,
  path: String,
) -> Result(#(String, String), FixError) {
  load_copy_text(run, path)
  |> result.map(pair.new(path, _))
}

fn apply_path_edits(
  file: #(String, String),
  edits: List(Edit),
) -> Result(#(String, String), FixError) {
  apply_edits(file.1, filter(edits, has_edit_path(_, file.0)))
  |> result.map(pair.new(file.0, _))
  |> result.replace_error(EditsUnfit(file.0))
}

fn has_edit_path(edit: Edit, path: String) -> Bool {
  edit.path == path
}

fn save_copy_file(
  run: FixRun,
  file: #(String, String),
) -> Result(Nil, FixError) {
  let path = run.copy <> "/" <> file.0
  write(to: path, contents: file.1)
  |> result.map_error(create_write_error(path, _))
}

/// The rule of the fixes has fewer problems in the file than before.
fn validate_removed(
  chosen: Chosen,
  before before: List(FileOutcome),
  after after: List(FileOutcome),
) -> Result(Nil, FixError) {
  let key = #(chosen.path, chosen.rule)
  let old = get(count_problems(before), key) |> result.unwrap(0)
  let new = get(count_problems(after), key) |> result.unwrap(0)
  case new < old {
    True -> Ok(Nil)
    False -> Error(FixKeptProblem(path: chosen.path, rule: chosen.rule))
  }
}

fn get_made(chosen: Chosen) -> List(Made) {
  map(chosen.fixes, create_made)
}

fn create_made(candidate: ProblemFix) -> Made {
  Made(
    path: candidate.problem.path,
    line: candidate.problem.line,
    rule: candidate.problem.rule,
    title: candidate.fix.title,
    safety: candidate.fix.safety,
  )
}

// --- Writing ----------------------------------------------------------------

/// Writes the changed files to the package, unless `--show` asks for none.
/// A file with changes that Git has not committed stops the write, unless
/// `--allow-uncommitted`. So does a file that changed after the copy.
fn save_fixed_files(run: FixRun, passed: Passed) -> Result(Nil, FixError) {
  let paths = map(passed.texts, get_pair_path)
  use Nil <- try(validate_committed(root: run.root, flags: run.flags, paths:))
  case run.flags.show {
    True -> Ok(Nil)
    False -> save_unchanged(run, passed)
  }
}

fn save_unchanged(run: FixRun, passed: Passed) -> Result(Nil, FixError) {
  use Nil <- try(validate_unchanged(run, passed.rounds))
  save_all(run, passed.texts)
}

/// Each file of the package still has the text that the tool copied, so
/// the write loses no change made during the run.
fn validate_unchanged(run: FixRun, rounds: Rounds) -> Result(Nil, FixError) {
  use pairs <- try(
    get_original_files(rounds)
    |> try_map(load_change_after_copy(run, _)),
  )
  case map(filter(pairs, is_kept), get_kept_path) {
    [] -> Ok(Nil)
    changed -> Error(ChangedAfterCopy(changed))
  }
}

/// A path with whether its file changed after the copy. A file that is
/// gone changed.
fn load_change_after_copy(
  run: FixRun,
  file: #(String, String),
) -> Result(#(String, Bool), FixError) {
  let #(path, original) = file
  let full = join_root(run.root, path)
  read(full) |> compare_read_after_copy(path:, original:, full:)
}

/// A file that is gone changed.
fn compare_read_after_copy(
  read: Result(String, FileError),
  path path: String,
  original original: String,
  full full: String,
) -> Result(#(String, Bool), FixError) {
  case read {
    Ok(text) -> Ok(#(path, text != original))
    Error(Enoent) -> Ok(#(path, True))
    Error(cause) -> Error(SystemFailed(ReadFailed(full, cause)))
  }
}

/// Each file that the fixes changed, with its text before the first fix,
/// in the order of the paths.
fn get_original_files(rounds: Rounds) -> List(#(String, String)) {
  dict.to_list(rounds.originals)
  |> sort(compare_file_paths)
}

fn compare_file_paths(a: #(String, String), b: #(String, String)) -> Order {
  string.compare(a.0, b.0)
}

fn is_module_file(file: #(String, String)) -> Bool {
  is_module_path(file.0)
}

/// Each file goes first to a file beside it. When one of them cannot be
/// written, the run removes them all, so it writes nothing. Then a rename
/// puts each one in place.
fn save_all(
  run: FixRun,
  texts: List(#(String, String)),
) -> Result(Nil, FixError) {
  let paths = map(texts, get_pair_path)
  case try_each(texts, save_beside(run, _)) {
    Ok(Nil) -> try_each(paths, save_in_place(run, _))
    Error(error) ->
      delete_beside_files(error, map(paths, get_beside_path(run, _)))
  }
}

/// Deletes the files beside after `error`, and gives `error`, with the
/// files that are left when they cannot be deleted.
fn delete_beside_files(
  error: FixError,
  beside: List(String),
) -> Result(Nil, FixError) {
  case delete_all(beside) {
    Ok(Nil) -> Error(error)
    Error(cause) ->
      Error(BesideFilesLeft(
        error:,
        failure: WriteFailed(join(beside, ", "), cause),
      ))
  }
}

fn get_beside_path(run: FixRun, path: String) -> String {
  join_root(run.root, path <> ".fix")
}

fn save_beside(run: FixRun, file: #(String, String)) -> Result(Nil, FixError) {
  let path = get_beside_path(run, file.0)
  write(to: path, contents: file.1)
  |> result.map_error(create_write_error(path, _))
}

fn save_in_place(run: FixRun, path: String) -> Result(Nil, FixError) {
  rename(at: get_beside_path(run, path), to: join_root(run.root, path))
  |> result.map_error(create_write_error(join_root(run.root, path), _))
}

/// Git has no change to commit in the files. The run checks the files of
/// the fixes before any work, and the changed files again before it
/// writes.
fn validate_committed(
  root root: String,
  flags flags: FixFlags,
  paths paths: List(String),
) -> Result(Nil, FixError) {
  case is_git_check_skipped(flags, paths) {
    True -> Ok(Nil)
    False -> validate_git_status(root, paths)
  }
}

/// With `--allow-uncommitted`, or when the run writes nothing, Git need
/// not check the files.
fn is_git_check_skipped(flags: FixFlags, paths: List(String)) -> Bool {
  flags.allow_uncommitted || is_nothing_written(flags, paths)
}

fn is_nothing_written(flags: FixFlags, paths: List(String)) -> Bool {
  flags.show || paths == []
}

fn validate_git_status(
  root: String,
  paths: List(String),
) -> Result(Nil, FixError) {
  let #(status, output) =
    run_program(
      "git",
      ["status", "--porcelain", "--ignored", "--", ..paths],
      root,
    )
  validate_status_output(status, output:, paths:)
}

fn validate_status_output(
  status: Int,
  output output: String,
  paths paths: List(String),
) -> Result(Nil, FixError) {
  case status, trim(output) {
    0, "" -> Ok(Nil)
    0, _ -> Error(Uncommitted(filter(paths, is_named_in(_, output))))
    _, _ -> Error(NotInGit)
  }
}

fn is_named_in(path: String, output: String) -> Bool {
  string.contains(output, path)
}

// --- The output -------------------------------------------------------------

/// The fixes, what the copy proved, and the suggestions that are left: in
/// the files as they are now, so each place of `--choose` is right.
fn format_made(
  flags: FixFlags,
  rounds rounds: Rounds,
  proof proof: TestProof,
  first first: List(FileOutcome),
  search search: Search(Group, Passed, FixError),
  fixes fixes: List(ProblemFix),
) -> String {
  let now = case flags.show {
    True -> first
    False -> rounds.outcomes
  }
  let count =
    format_count(length(rounds.made), "problem", "problems")
    <> " in "
    <> format_count(size(rounds.changed), "file", "files")
  [
    format_head(flags.show, made: rounds.made, count:),
    ..map(rounds.made, format_one_made)
  ]
  |> append(format_held(rounds.held, failed: search.bad, fixes:))
  |> append(format_proof(rounds, proof))
  |> append(format_tries(search))
  |> append(format_suggestions(now))
  |> join("\n")
}

/// After a failed proof: how many tries the search needed.
fn format_tries(search: Search(Group, Passed, FixError)) -> List(String) {
  case search.bad {
    [] -> []
    _ -> [format_tries_line(search.tries)]
  }
}

fn format_tries_line(tries: Int) -> String {
  "A proof failed, so the tool tried the fixes in "
  <> to_string(tries)
  <> " sets to keep each fix that passes."
}

/// A group whose fixes fail a proof, with the reason in one line, then the
/// rule, the place and the title of each fix of the group.
fn format_one_failed(
  failed: #(Group, FixError),
  fixes fixes: List(ProblemFix),
) -> List(String) {
  [
    "  " <> join(failed.0, ", ") <> "  " <> format_short_error(failed.1),
    ..fixes
    |> filter(is_in_group(_, failed.0))
    |> map(format_failed_fix)
  ]
  |> append(format_tests_notes(failed.1))
}

/// After the fixes of a group whose tests fail: what the run of the tests
/// with no fix showed, the two causes, and the output of `gleam test`.
fn format_tests_notes(error: FixError) -> List(String) {
  case error {
    TestsFailed(output:, without: PassWithoutFixes, ..) -> [
      "    The tests pass without these fixes and fail with them, and the files of these fixes are as they were. A fix that changes what the code does is a fault of its rule. A test that reads the source of a file fails for any change of that file: to keep such a file as it is, leave it out of the rule with set_exclude.",
      "    The output of gleam test with the fixes:",
      ..format_test_output(output)
    ]
    TestsFailed(without: FailWithoutFixes(output:), ..) -> [
      "    The tests fail without the fixes too, so the tool cannot prove a fix with them. Make the tests pass, then run fix again.",
      "    The output of gleam test without the fixes:",
      ..format_test_output(output)
    ]
    _ -> []
  }
}

fn format_test_output(output: String) -> List(String) {
  map(split(trim(omit_colors(output)), "\n"), format_indented_test_line)
}

/// The text with no terminal codes: a test runner colors its output, and
/// the output of `fix` is plain text.
@external(erlang, "dream_quality_fix", "drop_terminal_codes")
fn omit_colors(text: String) -> String

fn format_indented_test_line(line: String) -> String {
  "      " <> line
}

fn format_each_failed(
  bad: List(#(Group, FixError)),
  fixes fixes: List(ProblemFix),
) -> List(String) {
  flat_map(bad, format_one_failed(_, fixes:))
  |> append(format_fault(bad))
}

/// The compiler proves it: the code built before the fixes and its
/// compiled code was the code after them, so a failure there comes from
/// the fixes. A test, a count of problems or a comment says nothing that
/// certain.
fn format_fault(bad: List(#(Group, FixError))) -> List(String) {
  case any(bad, is_compiler_failure) {
    True -> [fault_line]
    False -> []
  }
}

fn is_compiler_failure(failed: #(Group, FixError)) -> Bool {
  case failed.1 {
    FixedBuildFailed(..)
    | NewWarnings(..)
    | CodeChanged(..)
    | InterfaceChanged -> True
    _ -> False
  }
}

/// A fix that fails a proof of the compiler comes from its rule: the code
/// before it built.
const fault_line =
  "  A fix that fails its proof is a fault of its rule, not of your code. Tell the author of the rule what the line above says."

fn is_in_group(fix: ProblemFix, group: Group) -> Bool {
  any(get_fix_paths(fix), contains(group, _))
}

fn format_failed_fix(fix: ProblemFix) -> String {
  "    "
  <> fix.problem.rule
  <> " at "
  <> fix.problem.path
  <> ":"
  <> to_string(fix.problem.line)
  <> "  "
  <> fix.fix.title
}

/// The reason of a failed proof in one line. The output of the compiler
/// or of the tests is long, so the line gives its first error.
fn format_short_error(error: FixError) -> String {
  case error {
    FixedBuildFailed(output:) ->
      "the package does not build after its fixes" <> format_first_error(output)
    TestsFailed(..) -> "the tests fail with its fixes"
    _ -> format_fix_error(error)
  }
}

/// The first line of the compiler that starts with `error`. Output with no
/// such line, such as the output of a compiler that did not start, adds
/// nothing to the short line.
fn format_first_error(output: String) -> String {
  case find(map(split(output, "\n"), trim), starts_with(_, "error")) {
    Ok(line) -> add_compiler_words(line)
    Error(Nil) -> ""
  }
}

fn add_compiler_words(line: String) -> String {
  ". The compiler says: " <> line
}

/// Each suggestion that a person can pick, with the flag that picks it.
fn format_suggestions(outcomes: List(FileOutcome)) -> List(String) {
  case find_suggestions(outcomes) {
    [] -> []
    suggestions -> [
      "",
      "Suggestions, which a person picks one at a time:",
      ..map(suggestions, format_one_suggestion)
    ]
  }
}

fn format_one_suggestion(entry: #(Choice, ProblemFix)) -> String {
  let #(choice, candidate) = entry
  "  "
  <> candidate.problem.rule
  <> "  "
  <> candidate.fix.title
  <> "  fix --choose="
  <> format_choice(choice)
}

fn format_choice(choice: Choice) -> String {
  choice.path
  <> ":"
  <> to_string(choice.line)
  <> ":"
  <> to_string(choice.number)
}

fn format_head(
  show: Bool,
  made made: List(Made),
  count count: String,
) -> String {
  case show, made {
    _, [] -> "No fix was made."
    True, _ ->
      "The fixes of "
      <> count
      <> " pass each proof, and fix --show wrote nothing. Run fix without --show to write them:"
    False, _ -> "Fixed " <> count <> ":"
  }
}

/// What the copy proved, after the fixes that were made. With no fix made
/// there is nothing to prove, so the output says nothing about it.
fn format_proof(rounds: Rounds, proof: TestProof) -> List(String) {
  use <- guard(rounds.made == [], [])
  let proved =
    "In a copy, the tool proved: the code compiles with no new warning,"
    <> format_tests_clause(proof)
    <> " the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make."
  ["", proved, format_code_proof(rounds), ..format_test_notes(proof)]
}

fn format_tests_clause(proof: TestProof) -> String {
  case proof {
    TestsPassed -> " the tests pass,"
    NoTestModule | NothingToTest -> ""
  }
}

fn format_test_notes(proof: TestProof) -> List(String) {
  case proof {
    NoTestModule -> [
      "The tool ran no tests: the package has no test module that gleam test runs.",
    ]
    TestsPassed | NothingToTest -> []
  }
}

fn format_count(count: Int, one one: String, more more: String) -> String {
  case count {
    1 -> "1 " <> one
    _ -> to_string(count) <> " " <> more
  }
}

fn format_held(
  held: List(Held),
  failed failed: List(#(Group, FixError)),
  fixes fixes: List(ProblemFix),
) -> List(String) {
  case held, failed {
    [], [] -> []
    _, _ -> [
      "",
      "Not fixed:",
      ..append(map(held, format_one_held), format_failed_lines(failed, fixes:))
    ]
  }
}

fn format_failed_lines(
  failed: List(#(Group, FixError)),
  fixes fixes: List(ProblemFix),
) -> List(String) {
  case failed {
    [] -> []
    _ -> format_each_failed(failed, fixes:)
  }
}

fn format_one_held(held: Held) -> String {
  "  " <> held.path <> "  " <> format_held_reason(held.reason)
}

fn format_held_reason(reason: HeldReason) -> String {
  case reason {
    NotFormatted -> "the file is not formatted, so run gleam format first"
    EditsOverlap -> "two fixes change the same place, so fix it by hand"
    OutsideErlang ->
      "the Erlang build leaves out some of its code, so the tool cannot prove a fix there"
  }
}

fn format_code_proof(rounds: Rounds) -> String {
  case
    any(rounds.made, is_suggestion_made),
    any(rounds.made, is_unproved_made)
  {
    True, _ ->
      "The fix is a suggestion, so the compiled code and the public interface can be different."
    False, True ->
      "Some fixes are unsafe, so the compiled code and the public interface can be different."
    False, False -> "The compiled code and the public interface are the same."
  }
}

fn format_one_made(made: Made) -> String {
  "  "
  <> made.path
  <> ":"
  <> to_string(made.line)
  <> "  "
  <> made.rule
  <> "  "
  <> made.title
}

/// The words of `gleam format --check` for a file that is not formatted.
const unformatted_words = "These files have not been formatted"

fn format_fix_error(error: FixError) -> String {
  case error {
    CopyFailed(path:, cause:) ->
      "could not copy " <> path <> ": " <> describe_error(cause)
    NotErlangTarget(target:) ->
      "the target of the package is "
      <> target
      <> ", and fix proves its fixes only on the Erlang build"
    BuildFailed(output:) ->
      "the package does not build before any fix:\n" <> output
    FixedBuildFailed(output:) ->
      "the package does not build after the fixes:\n" <> output
    NewWarnings(before:, after:) ->
      "the fixes add warnings: "
      <> to_string(before)
      <> " before, "
      <> to_string(after)
      <> " after"
    CodeChanged(modules:) ->
      "the fixes change the compiled code of " <> join(modules, ", ")
    InterfaceChanged -> "the fixes change the public interface"
    TestsFailed(made:, ..) ->
      "the tests fail with these fixes:\n"
      <> join(
        append(map(made, format_one_made), format_tests_notes(error)),
        "\n",
      )
    SystemFailed(failure:) -> format_failure(failure)
    EditsUnfit(path:) ->
      "the edits of the fixes do not fit the text of "
      <> path
      <> ": correct the fix of the rule"
    BesideFilesLeft(error:, failure:) ->
      format_fix_error(error)
      <> "\nand "
      <> format_failure(failure)
      <> ": delete these files"
    FixKeptProblem(path:, rule:) ->
      "a fix of " <> rule <> " in " <> path <> " did not remove its problem"
    ProblemsRose(path:, rule:) ->
      "after the fixes, " <> path <> " has more problems of " <> rule
    CommentsChanged(path:) -> "the fixes change the comments of " <> path
    TooManyRounds(rules:) ->
      "after "
      <> to_string(most_rounds)
      <> " rounds, a run still finds a fix. The last two rounds made fixes of "
      <> join(rules, ", ")
    NoSuggestion(choice:, suggestions:) ->
      "no suggestion has the place "
      <> format_choice(choice)
      <> format_suggestion_hint(choice, suggestions)
    LinkedFile(path:) ->
      path
      <> " is a link, so a write could change a file outside the package. Fix this file by hand"
    NotInGit ->
      "Git cannot say if the files have changes that are not committed. Add --allow-uncommitted to write anyway"
    Uncommitted(paths:) ->
      "these files have changes that are not committed: "
      <> join(paths, ", ")
      <> ". Commit them, or add --allow-uncommitted"
    EditPathRefused(rule:, path:) ->
      "a fix of "
      <> rule
      <> " names "
      <> path
      <> ", which is not a file of the package"
    EachFixFailed(bad:, tries:, fixes:) ->
      "each group of fixes fails a proof:\n"
      <> join(format_each_failed(bad, fixes:), "\n")
      <> "\n"
      <> format_tries_line(tries)
    TextRefused(path:, refusal:) -> format_text_refusal(path, refusal)
    BuildFailsWithoutFixes(output:) ->
      "the package does not build now even with no fix, though it built when the run began. Something outside the fixes changed during the run, such as a path dependency or a file of the package. Make the package build, then run fix again:\n"
      <> output
    ChangedAfterCopy(paths:) ->
      "these files changed after the tool copied them: "
      <> join(paths, ", ")
      <> ". Run fix again"
  }
}

/// The places in the file of the choice, so a person sees which one to
/// give. A package can have hundreds of suggestions, so the line names the
/// first ones only.
fn format_suggestion_hint(
  choice: Choice,
  suggestions: List(#(Choice, ProblemFix)),
) -> String {
  case suggestions, filter(suggestions, has_choice_path(_, choice.path)) {
    [], _ -> ". The package has no suggestion"
    _, [] -> ". " <> choice.path <> " has no suggestion. Run fix to see all"
    _, in_file ->
      ". The places in "
      <> choice.path
      <> " are: "
      <> join(map(take(in_file, most_places), format_suggestion_place), ", ")
      <> format_more_places(length(in_file) - most_places)
  }
}

/// The most places that a wrong `--choose` lists.
const most_places = 10

fn format_more_places(more: Int) -> String {
  case more > 0 {
    True -> ", and " <> to_string(more) <> " more: run fix to see all"
    False -> ""
  }
}

fn has_choice_path(entry: #(Choice, ProblemFix), path: String) -> Bool {
  let #(place, _fix) = entry
  place.path == path
}

fn format_suggestion_place(entry: #(Choice, ProblemFix)) -> String {
  format_choice(entry.0)
}

// --- The system -------------------------------------------------------------

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_fix", "get_temporary_folder")
fn get_temporary_folder() -> String

/// Runs `run`, then removes the copy: also when the run crashes, and when
/// the system stops the program with TERM.
@external(erlang, "dream_quality_fix_copy", "with_copy")
fn with_copy(copy: String, run: fn() -> a) -> a

/// Removes each copy of an earlier run whose program no longer runs. A run
/// that a signal such as INT ended could not remove its copy.
@external(erlang, "dream_quality_fix_copy", "remove_stale_copies")
fn remove_stale_copies() -> Nil

@external(erlang, "dream_quality_fix", "get_compiled_code")
fn get_compiled_code(folder: String) -> List(#(String, String))

fn convert_copy_error_to_fix_error(
  result: Result(Nil, FolderCopyError),
) -> Result(Nil, FixError) {
  result.map_error(result, convert_copy_failure_to_fix_error)
}

fn convert_copy_failure_to_fix_error(error: FolderCopyError) -> FixError {
  CopyFailed(error.path, error.cause)
}

fn convert_file_error_to_fix_error(
  result: Result(a, FileError),
  path: String,
) -> Result(a, FixError) {
  result.map_error(result, CopyFailed(path, _))
}
