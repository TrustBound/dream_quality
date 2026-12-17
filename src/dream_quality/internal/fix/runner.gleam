//// The command `fix`. It makes the fixes in a copy of the package, in
//// rounds, until a run finds no fix. Then it proves the result in the copy,
//// and only then writes the changed files to the package. When a proof
//// fails, it writes nothing and says why.

import dream_quality.{
  type Edit, type FileOutcome, type LintReport, type Problem, type ProblemFix,
  Safe, Unsafe,
}
import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/internal/fix/edits.{apply_edits}
import dream_quality/internal/fix/paths.{
  resolve_config_paths, resolve_manifest_paths,
}
import dream_quality/internal/fix/targets.{has_code_outside_erlang}
import gleam/bool.{negate}
import gleam/dict.{type Dict, get, insert, merge}
import gleam/int.{to_string}
import gleam/list.{
  all, any, append, contains, filter, filter_map, find, flat_map, flatten, fold,
  group, length, map, partition, reverse, sort, try_each, try_map, unique,
}
import gleam/order.{type Order}
import gleam/result.{try}
import gleam/set.{type Set, from_list, size, union}
import gleam/string.{ends_with, join, split, starts_with, trim}
import simplifile.{
  type FileError, copy_directory, copy_file, create_directory_all, delete,
  delete_all, is_directory, is_file, read, read_directory, rename, write,
}
import tom.{type Toml, get_string, parse}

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
  )
}

/// The exit code and the output of the command.
pub type FixOutcome {
  FixOutcome(exit_code: Int, output: String)
}

/// Why the command writes nothing.
type FixError {
  CopyFailed(path: String)
  NotErlangTarget(target: String)
  BuildFailed(output: String)
  FixedBuildFailed(output: String)
  NewWarnings(before: Int, after: Int)
  CodeChanged(modules: List(String))
  InterfaceChanged
  TestsFailed(output: String)
  FileFailed(path: String)
  FixKeptProblem(path: String, rule: String)
  ProblemsRose(path: String, rule: String)
  CommentsChanged(path: String)
  TooManyRounds
  NotInGit
  Uncommitted(paths: List(String))
  EditPathRefused(rule: String, path: String)
  ChangedAfterCopy(paths: List(String))
}

/// One fix that a round made.
type Made {
  Made(path: String, line: Int, rule: String, title: String, unsafe: Bool)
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
/// before the round.
type Applied {
  Written(chosen: Chosen, originals: List(#(String, String)))
  Overlapping(chosen: Chosen, originals: List(#(String, String)))
}

/// What every step of a run shares.
type FixRun {
  FixRun(
    root: String,
    copy: String,
    package: String,
    flags: FixFlags,
    check: fn(String) -> List(FileOutcome),
  )
}

const most_rounds = 20

/// Runs `fix` on the package at the absolute path `root`. `check` runs the
/// rules on the package at a root, and gives the outcome of each file.
pub fn run_fixes(
  root root: String,
  flags flags: FixFlags,
  check check: fn(String) -> List(FileOutcome),
) -> FixOutcome {
  let outcomes = check(root)
  case get_candidates(outcomes, flags) {
    [] -> FixOutcome(exit_code: 0, output: "No fix to make.")
    _ -> run_in_copy(root, flags, check, outcomes)
  }
}

fn run_in_copy(
  root: String,
  flags flags: FixFlags,
  check check: fn(String) -> List(FileOutcome),
  outcomes outcomes: List(FileOutcome),
) -> FixOutcome {
  let copy = get_temp_folder()
  let candidates = get_candidates(outcomes, flags)
  let result = {
    use Nil <- try(try_each(candidates, check_edit_paths(_, folder: root)))
    use Nil <- try(check_committed(
      root:,
      flags:,
      paths: get_all_fix_paths(candidates),
    ))
    use Nil <- try(copy_package(root, copy))
    use Nil <- try(check_target(copy))
    let run =
      FixRun(root:, copy:, package: read_package_name(copy), flags:, check:)
    use baseline <- try(get_baseline(run))
    use rounds <- try(run_rounds(
      run,
      Rounds(
        outcomes:,
        made: [],
        changed: set.new(),
        formatted: set.new(),
        held: [],
        originals: dict.new(),
      ),
      1,
    ))
    use Nil <- try(check_result(run, baseline, rounds, outcomes))
    use proof <- try(check_tests(run, rounds))
    use Nil <- try(write_files(run, rounds))
    Ok(#(rounds, proof))
  }
  let _ = delete(copy)
  case result {
    Ok(#(rounds, proof)) ->
      FixOutcome(exit_code: 0, output: format_made(flags, rounds:, proof:))
    Error(error) ->
      FixOutcome(
        exit_code: 2,
        output: "fix wrote nothing: " <> format_fix_error(error),
      )
  }
}

/// The fixes of the problems that the run may make: safe ones, and the
/// unsafe ones with `--unsafe`, of the rules that `--rule` names.
fn get_candidates(
  outcomes: List(FileOutcome),
  flags: FixFlags,
) -> List(ProblemFix) {
  outcomes
  |> filter_map(get_report)
  |> flat_map(get_report_fixes)
  |> filter(is_allowed(_, flags))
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

/// A safe fix, or an unsafe fix with `--unsafe`.
fn is_safe_enough(candidate: ProblemFix, flags: FixFlags) -> Bool {
  case candidate.fix.safety {
    Safe -> True
    Unsafe(..) -> flags.unsafe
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

/// Each edit of the fix names a Gleam module of the package in `folder`,
/// by a path from its root.
fn check_edit_paths(
  candidate: ProblemFix,
  folder folder: String,
) -> Result(Nil, FixError) {
  case
    find(map(candidate.fix.edits, get_edit_path), is_refused_path(_, folder))
  {
    Ok(path) -> Error(EditPathRefused(rule: candidate.problem.rule, path:))
    Error(Nil) -> Ok(Nil)
  }
}

fn is_refused_path(path: String, folder: String) -> Bool {
  !is_plain_module_path(path) || is_file(folder <> "/" <> path) != Ok(True)
}

/// A path such as `src/shop/cart.gleam`: from the root, with no empty, `.`
/// or `..` part, and not in the build or the Git folder.
fn is_plain_module_path(path: String) -> Bool {
  ends_with(path, ".gleam") && is_plain_relative(split(path, "/"))
}

fn is_plain_relative(parts: List(String)) -> Bool {
  is_copied_top(parts) && !any(parts, is_dot_part)
}

/// The first part is not the build or the Git folder, which the copy
/// leaves out.
fn is_copied_top(parts: List(String)) -> Bool {
  list.first(parts)
  |> result.map(is_copied_entry)
  |> result.unwrap(False)
}

fn is_dot_part(part: String) -> Bool {
  contains(["", ".", ".."], part)
}

// --- The copy ---------------------------------------------------------------

/// Copies the package without its build and its Git folder, and then the
/// downloaded packages, so the copy builds with no download. Each path
/// dependency of the copy names its real folder.
fn copy_package(root: String, copy: String) -> Result(Nil, FixError) {
  use Nil <- try(map_file_error(create_directory_all(copy), copy))
  use entries <- try(map_file_error(read_directory(root), root))
  use _ <- try(
    entries
    |> filter(is_copied_entry)
    |> try_map(copy_entry(_, root, copy)),
  )
  use Nil <- try(
    change_copy_file(copy <> "/gleam.toml", resolve_config_paths(_, root:)),
  )
  use Nil <- try(
    change_copy_file(copy <> "/manifest.toml", resolve_manifest_paths(_, root:)),
  )
  copy_downloaded(root, copy)
}

fn copy_downloaded(root: String, copy: String) -> Result(Nil, FixError) {
  case is_directory(root <> "/build/packages") |> result.unwrap(False) {
    True ->
      map_file_error(
        copy_directory(
          at: root <> "/build/packages",
          to: copy <> "/build/packages",
        ),
        root <> "/build/packages",
      )
    False -> Ok(Nil)
  }
}

/// Changes the text of a file of the copy, when the package has the file.
fn change_copy_file(
  path: String,
  change: fn(String) -> String,
) -> Result(Nil, FixError) {
  use found <- try(map_file_error(is_file(path), path))
  case found {
    True -> rewrite_copy_file(path, change)
    False -> Ok(Nil)
  }
}

fn rewrite_copy_file(
  path: String,
  change: fn(String) -> String,
) -> Result(Nil, FixError) {
  use text <- try(map_file_error(read(path), path))
  map_file_error(write(to: path, contents: change(text)), path)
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
  let copied = case is_directory(from) |> result.unwrap(False) {
    True -> copy_directory(at: from, to:)
    False -> copy_file(at: from, to:)
  }
  map_file_error(copied, from)
}

fn map_file_error(
  result: Result(a, FileError),
  path: String,
) -> Result(a, FixError) {
  result.replace_error(result, CopyFailed(path))
}

/// The proofs build the package for Erlang, so the package must have the
/// Erlang target.
fn check_target(copy: String) -> Result(Nil, FixError) {
  case read_target(copy) {
    "erlang" -> Ok(Nil)
    target -> Error(NotErlangTarget(target))
  }
}

/// The target in gleam.toml, or `erlang` when it names none.
fn read_target(copy: String) -> String {
  read(copy <> "/gleam.toml")
  |> result.replace_error(Nil)
  |> result.try(parse_target)
  |> result.unwrap("erlang")
}

fn parse_target(text: String) -> Result(String, Nil) {
  parse(text)
  |> result.replace_error(Nil)
  |> result.try(get_toml_target)
}

fn get_toml_target(toml: Dict(String, Toml)) -> Result(String, Nil) {
  get_string(toml, ["target"]) |> result.replace_error(Nil)
}

fn read_package_name(copy: String) -> String {
  read(copy <> "/gleam.toml")
  |> result.replace_error(Nil)
  |> result.try(parse_package_name)
  |> result.unwrap("")
}

fn parse_package_name(text: String) -> Result(String, Nil) {
  parse(text)
  |> result.replace_error(Nil)
  |> result.try(get_toml_name)
}

fn get_toml_name(toml: Dict(String, Toml)) -> Result(String, Nil) {
  get_string(toml, ["name"]) |> result.replace_error(Nil)
}

// --- The proofs -------------------------------------------------------------

/// The warnings, the compiled code and the public interface of the copy
/// before any fix.
fn get_baseline(run: FixRun) -> Result(Baseline, FixError) {
  use output <- try(build_copy(run, BuildFailed))
  use interface <- try(export_interface(run, "before"))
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
  let _ = delete(run.copy <> "/build/dev/erlang/" <> run.package)
  let #(status, output) = run_gleam(run, ["build"])
  use <- check_status(status, error(output))
  Ok(output)
}

/// Goes on when the program exited with 0.
fn check_status(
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

fn export_interface(run: FixRun, name: String) -> Result(String, FixError) {
  let path = run.copy <> "/build/fix_interface_" <> name <> ".json"
  let #(status, output) =
    run_gleam(run, ["export", "package-interface", "--out", path])
  use <- check_status(status, BuildFailed(output))
  read(path) |> result.replace_error(BuildFailed(output))
}

fn run_gleam(run: FixRun, arguments: List(String)) -> #(Int, String) {
  run_program("gleam", arguments, run.copy)
}

fn count_warnings(output: String) -> Int {
  split(output, "\n")
  |> filter(starts_with(_, "warning:"))
  |> length
}

/// After the rounds: the code compiles with no new warning, and with only
/// safe fixes the compiled code and the public interface are the same.
/// In each file no rule has more problems, and the comments are the same.
fn check_result(
  run: FixRun,
  baseline baseline: Baseline,
  rounds rounds: Rounds,
  first first: List(FileOutcome),
) -> Result(Nil, FixError) {
  use output <- try(build_copy(run, FixedBuildFailed))
  let warnings = count_warnings(output)
  use Nil <- try(check_warnings(baseline.warnings, warnings))
  use Nil <- try(check_problems(first, rounds.outcomes))
  use Nil <- try(check_comments(
    run,
    rounds:,
    paths: set.to_list(rounds.changed),
  ))
  case any(rounds.made, is_unsafe_made) {
    True -> Ok(Nil)
    False -> check_same_code(run, baseline)
  }
}

/// Runs the tests of the copy after the fixes. The compiled code can be the
/// same apart from its lines, and a test can still read a line, as a test
/// of coverage or of a stack trace does. So the tests must pass.
fn check_tests(run: FixRun, rounds: Rounds) -> Result(TestProof, FixError) {
  let test_module = run.copy <> "/test/" <> run.package <> "_test.gleam"
  choose_tests(rounds.made, found: is_file(test_module), run:)
}

fn choose_tests(
  made: List(Made),
  found found: Result(Bool, FileError),
  run run: FixRun,
) -> Result(TestProof, FixError) {
  case made, found {
    [], _ -> Ok(NothingToTest)
    _, Ok(True) -> run_tests(run)
    _, _ -> Ok(NoTestModule)
  }
}

fn run_tests(run: FixRun) -> Result(TestProof, FixError) {
  let #(status, output) = run_gleam(run, ["test"])
  use <- check_status(status, TestsFailed(output))
  Ok(TestsPassed)
}

fn is_unsafe_made(made: Made) -> Bool {
  made.unsafe
}

fn check_warnings(before: Int, after: Int) -> Result(Nil, FixError) {
  case after > before {
    True -> Error(NewWarnings(before:, after:))
    False -> Ok(Nil)
  }
}

fn check_same_code(run: FixRun, baseline: Baseline) -> Result(Nil, FixError) {
  let code = get_compiled_code(get_artefacts(run))
  let changed =
    code
    |> filter(is_changed_module(_, baseline.code))
    |> map(get_module_name)
  use interface <- try(export_interface(run, "after"))
  judge_same_code(changed, same_interface: interface == baseline.interface)
}

fn judge_same_code(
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
fn check_problems(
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
fn check_comments(
  run: FixRun,
  rounds rounds: Rounds,
  paths paths: List(String),
) -> Result(Nil, FixError) {
  case find(paths, has_other_comments(run, rounds:, path: _)) {
    Ok(path) -> Error(CommentsChanged(path))
    Error(Nil) -> Ok(Nil)
  }
}

fn has_other_comments(
  run: FixRun,
  rounds rounds: Rounds,
  path path: String,
) -> Bool {
  let before = get(rounds.originals, path) |> result.unwrap("")
  let after = read(run.copy <> "/" <> path) |> result.unwrap("")
  get_comment_lines(before) != get_comment_lines(after)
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
  use Nil <- try(try_each(candidates, check_edit_paths(_, folder: run.copy)))
  let rounds = check_new_files(run, rounds:, candidates:)
  choose_round(
    filter(candidates, is_open_candidate(_, rounds)),
    run:,
    rounds:,
    round:,
  )
}

/// Stops when no fix is left, fails after the last round, else runs the
/// next round.
fn choose_round(
  candidates: List(ProblemFix),
  run run: FixRun,
  rounds rounds: Rounds,
  round round: Int,
) -> Result(Rounds, FixError) {
  case candidates, round > most_rounds {
    [], _ -> Ok(rounds)
    _, True -> Error(TooManyRounds)
    _, False -> run_next_round(run, rounds:, candidates:, round:)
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
fn check_new_files(
  run: FixRun,
  rounds rounds: Rounds,
  candidates candidates: List(ProblemFix),
) -> Rounds {
  let #(formatted, held) =
    candidates
    |> flat_map(get_fix_paths)
    |> unique
    |> filter(is_new_file(_, rounds))
    |> partition(is_formatted(run, _))
  let #(provable, outside) = partition(formatted, is_all_in_erlang(run, _))
  Rounds(
    ..rounds,
    formatted: union(rounds.formatted, from_list(provable)),
    held: flatten([
      rounds.held,
      map(held, hold_unformatted),
      map(outside, hold_outside_erlang),
    ]),
  )
}

/// The Erlang build has all the code of the file, so the proofs cover each
/// fix in it.
fn is_all_in_erlang(run: FixRun, path: String) -> Bool {
  read(run.copy <> "/" <> path)
  |> result.map(has_code_outside_erlang)
  |> result.unwrap(True)
  |> negate
}

fn hold_outside_erlang(path: String) -> Held {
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

fn hold_unformatted(path: String) -> Held {
  Held(path:, reason: NotFormatted)
}

fn is_formatted(run: FixRun, path: String) -> Bool {
  run_gleam(run, ["format", "--check", path]).0 == 0
}

/// Each file that the fix changes is formatted and not held.
fn is_open_candidate(candidate: ProblemFix, rounds: Rounds) -> Bool {
  all(get_fix_paths(candidate), is_open_path(_, rounds))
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
    |> map(choose_file_fixes)
    |> select_apart
    |> try_map(apply_file_fixes(_, run)),
  )
  let #(written, overlapping) = partition(applied, is_written)
  let originals = flat_map(written, get_applied_originals)
  let paths = map(originals, get_pair_path)
  let chosen = map(written, get_applied_chosen)
  let _ = run_gleam(run, ["format", ..paths])
  let outcomes = run.check(run.copy)
  use Nil <- try(try_each(chosen, check_removed(_, rounds.outcomes, outcomes)))
  Ok(
    Rounds(
      ..rounds,
      outcomes:,
      made: append(rounds.made, flat_map(chosen, get_made)),
      changed: union(rounds.changed, from_list(paths)),
      held: append(rounds.held, map(overlapping, hold_overlapping)),
      originals: merge(dict.from_list(originals), rounds.originals),
    ),
  )
}

/// The fixes of files that share no changed file with the fixes before
/// them. The others wait for the next round, because the places of their
/// edits are in the text before this round.
fn select_apart(chosen: List(Chosen)) -> List(Chosen) {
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

fn hold_overlapping(applied: Applied) -> Held {
  Held(path: applied.chosen.path, reason: EditsOverlap)
}

/// The fixes of the rule of the first problem of the file.
fn choose_file_fixes(entry: #(String, List(ProblemFix))) -> Chosen {
  let #(path, candidates) = entry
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
/// names. When two edits overlap in one of the files, it writes none.
fn apply_file_fixes(chosen: Chosen, run: FixRun) -> Result(Applied, FixError) {
  let edits = flat_map(chosen.fixes, get_fix_edits)
  use originals <- try(
    unique(map(edits, get_edit_path))
    |> try_map(read_copy_file(run, _)),
  )
  case try_map(originals, apply_path_edits(_, edits)) {
    Ok(fixed) ->
      try_each(fixed, write_copy_file(run, _))
      |> result.replace(Written(chosen:, originals:))
    Error(Nil) -> Ok(Overlapping(chosen:, originals:))
  }
}

fn read_copy_file(
  run: FixRun,
  path: String,
) -> Result(#(String, String), FixError) {
  read(run.copy <> "/" <> path)
  |> result.map(pair_with_path(_, path))
  |> result.replace_error(FileFailed(path))
}

fn apply_path_edits(
  file: #(String, String),
  edits: List(Edit),
) -> Result(#(String, String), Nil) {
  apply_edits(file.1, filter(edits, has_edit_path(_, file.0)))
  |> result.map(pair_with_path(_, file.0))
}

fn has_edit_path(edit: Edit, path: String) -> Bool {
  edit.path == path
}

fn pair_with_path(text: String, path: String) -> #(String, String) {
  #(path, text)
}

fn write_copy_file(
  run: FixRun,
  file: #(String, String),
) -> Result(Nil, FixError) {
  write(to: run.copy <> "/" <> file.0, contents: file.1)
  |> result.replace_error(FileFailed(file.0))
}

/// The rule of the fixes has fewer problems in the file than before.
fn check_removed(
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
    unsafe: candidate.fix.safety != Safe,
  )
}

// --- Writing ----------------------------------------------------------------

/// Writes the changed files to the package, unless `--show` asks for none.
/// A file with changes that Git has not committed stops the write, unless
/// `--allow-uncommitted`. So does a file that changed after the copy.
fn write_files(run: FixRun, rounds: Rounds) -> Result(Nil, FixError) {
  let paths = sort(set.to_list(rounds.changed), string.compare)
  use Nil <- try(check_committed(root: run.root, flags: run.flags, paths:))
  case run.flags.show {
    True -> Ok(Nil)
    False -> write_unchanged(run, rounds:, paths:)
  }
}

fn write_unchanged(
  run: FixRun,
  rounds rounds: Rounds,
  paths paths: List(String),
) -> Result(Nil, FixError) {
  use Nil <- try(check_unchanged(run, rounds:, paths:))
  write_all(run, paths)
}

/// Each file of the package still has the text that the tool copied, so
/// the write loses no change made during the run.
fn check_unchanged(
  run: FixRun,
  rounds rounds: Rounds,
  paths paths: List(String),
) -> Result(Nil, FixError) {
  case filter(paths, has_changed_after_copy(run, rounds:, path: _)) {
    [] -> Ok(Nil)
    changed -> Error(ChangedAfterCopy(changed))
  }
}

fn has_changed_after_copy(
  run: FixRun,
  rounds rounds: Rounds,
  path path: String,
) -> Bool {
  result.replace_error(read(join_root(run.root, path)), Nil)
  != get(rounds.originals, path)
}

/// Each file goes first to a file beside it. When one of them cannot be
/// written, the run removes them all, so it writes nothing. Then a rename
/// puts each one in place.
fn write_all(run: FixRun, paths: List(String)) -> Result(Nil, FixError) {
  case try_each(paths, write_beside(run, _)) {
    Ok(Nil) -> try_each(paths, put_in_place(run, _))
    Error(error) -> {
      let _ = delete_all(map(paths, get_beside_path(run, _)))
      Error(error)
    }
  }
}

fn get_beside_path(run: FixRun, path: String) -> String {
  join_root(run.root, path <> ".fix")
}

fn write_beside(run: FixRun, path: String) -> Result(Nil, FixError) {
  copy_file(at: run.copy <> "/" <> path, to: get_beside_path(run, path))
  |> result.replace_error(FileFailed(path))
}

fn put_in_place(run: FixRun, path: String) -> Result(Nil, FixError) {
  rename(at: get_beside_path(run, path), to: join_root(run.root, path))
  |> result.replace_error(FileFailed(path))
}

/// Git has no change to commit in the files. The run checks the files of
/// the fixes before any work, and the changed files again before it
/// writes.
fn check_committed(
  root root: String,
  flags flags: FixFlags,
  paths paths: List(String),
) -> Result(Nil, FixError) {
  case skips_git_check(flags, paths) {
    True -> Ok(Nil)
    False -> check_git_status(root, paths)
  }
}

/// With `--allow-uncommitted`, or when the run writes nothing, Git need
/// not check the files.
fn skips_git_check(flags: FixFlags, paths: List(String)) -> Bool {
  flags.allow_uncommitted || writes_nothing(flags, paths)
}

fn writes_nothing(flags: FixFlags, paths: List(String)) -> Bool {
  flags.show || paths == []
}

fn check_git_status(
  root: String,
  paths: List(String),
) -> Result(Nil, FixError) {
  let #(status, output) =
    run_program(
      "git",
      ["status", "--porcelain", "--ignored", "--", ..paths],
      root,
    )
  judge_git_status(status, output:, paths:)
}

fn judge_git_status(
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

fn format_made(
  flags: FixFlags,
  rounds rounds: Rounds,
  proof proof: TestProof,
) -> String {
  let count =
    format_count(length(rounds.made), "problem", "problems")
    <> " in "
    <> format_count(size(rounds.changed), "file", "files")
  [
    format_head(flags.show, made: rounds.made, count:),
    ..map(rounds.made, format_one_made)
  ]
  |> append(format_held(rounds.held))
  |> append(["", ..format_proof(rounds, proof)])
  |> join("\n")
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

fn format_proof(rounds: Rounds, proof: TestProof) -> List(String) {
  let proved =
    "In a copy, the tool proved: the code compiles with no new warning,"
    <> format_tests_clause(proof)
    <> " the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make."
  [proved, format_code_proof(rounds), ..format_test_notes(proof)]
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

fn format_held(held: List(Held)) -> List(String) {
  case held {
    [] -> []
    _ -> ["", "Not fixed:", ..map(held, format_one_held)]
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
  case any(rounds.made, is_unsafe_made) {
    True ->
      "Some fixes are unsafe, so the compiled code and the public interface can be different."
    False -> "The compiled code and the public interface are the same."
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

fn format_fix_error(error: FixError) -> String {
  case error {
    CopyFailed(path:) -> "the tool could not copy " <> path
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
    TestsFailed(output:) ->
      "the tests fail after the fixes. When they pass without the fixes, a fix changes what a test sees, such as the line of a function in a file that a test reads. Leave that file out of the rule with set_exclude. The output of gleam test:\n"
      <> output
    FileFailed(path:) -> "the tool could not read or write " <> path
    FixKeptProblem(path:, rule:) ->
      "a fix of " <> rule <> " in " <> path <> " did not remove its problem"
    ProblemsRose(path:, rule:) ->
      "after the fixes, " <> path <> " has more problems of " <> rule
    CommentsChanged(path:) -> "the fixes change the comments of " <> path
    TooManyRounds ->
      "after " <> to_string(most_rounds) <> " rounds, a run still finds a fix"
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
      <> ", which is not a Gleam module of the package"
    ChangedAfterCopy(paths:) ->
      "these files changed after the tool copied them: "
      <> join(paths, ", ")
      <> ". Run fix again"
  }
}

// --- The system -------------------------------------------------------------

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_fix", "get_temp_folder")
fn get_temp_folder() -> String

@external(erlang, "dream_quality_fix", "get_compiled_code")
fn get_compiled_code(folder: String) -> List(#(String, String))
