//// What the baseline does to the problems of a run. The run reads the
//// baseline, finds the place of each problem, and compares. A full run
//// then writes the lines of the run, when each problem is recorded.
//// `baseline record` adds the lines of one rule.

import dream_quality.{type Exception, type Problem}
import dream_quality/internal/baseline/baseline_files.{
  type BaselineLine, find_conflicted_files, load_baseline_lines,
  load_folder_presence, load_text_if_there, rules_file, save_baseline,
}
import dream_quality/internal/baseline/comparison.{
  type CheckBase, type CheckComparison, type Comparison, type Placed,
  type PlacedException, BranchBase, OnBaseBranch, Placed, PlacedException,
  StrictBase, compare_for_check, compare_with_lines, create_lines,
  create_rules_text, get_gone_places, record_rule,
}
import dream_quality/internal/baseline/moves.{type OldFiles, apply_moves}
import dream_quality/internal/baseline/places.{type Item, get_items, get_place}
import dream_quality/internal/cli/diagnostics.{create_failure_diagnostic}
import dream_quality/internal/cli/files.{get_repository_relative_path}
import dream_quality/internal/files/line_ends.{is_same_text}
import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/result.{
  type Diagnostic, type DocumentState, type GonePlace, type StaleLines,
  DocumentConflicted, DocumentCreated, DocumentKept, DocumentNotCompared,
  DocumentOutOfDate, DocumentUnread, DocumentUpToDate, DocumentWritten,
} as _run_result
import dream_quality/standards.{type Standards, get_baseline, get_rules}
import gleam/dict.{type Dict, from_list, get, keys}
import gleam/list.{
  append, contains, drop, filter, filter_map, flatten, fold, length, map,
  split_while, unique,
}
import gleam/option.{type Option, None, Some}
import gleam/result.{map as map_result, try, unwrap}
import simplifile.{type FileError, read}

/// What a run does with the baseline.
pub type BaselineMode {
  /// Compares, and writes nothing: a run with `--only`, with paths, or
  /// with a diagnostic.
  CompareOnly
  /// Compares, and writes the lines of the run when each problem is
  /// recorded. `note` says why the run could not compare with the start of
  /// the branch, when it tried.
  WriteWhenRecorded(note: Option(String))
  /// A full run of a branch that changes the rules: it writes when each
  /// problem is recorded, as on the base branch.
  WriteStrict
  /// A full run of a branch, with the problems of the same rules at the
  /// commit where the branch began. It judges as `check` does, and writes
  /// the lines of each problem except the old ones that it tells.
  WriteInBranch(root: String, problems: List(Problem), kept: List(Problem))
  /// Adds the lines of the new and worse problems of one rule, then
  /// compares.
  RecordRule(rule: String)
  /// `check` on the base branch: a problem with no line fails.
  CheckOnBaseBranch
  /// `check` of a branch that changes the rules: each problem and each
  /// line must match.
  CheckStrict
  /// `check` of a branch, with the problems of the same rules at the
  /// commit where the branch began. `root` is the root of the package in
  /// that commit. `kept` are problems of this run that count as old,
  /// because the start could not be compared for their rules.
  CheckBranch(root: String, problems: List(Problem), kept: List(Problem))
}

/// The problems of a run after the comparison with the baseline.
pub type BaselineOutcome {
  BaselineOutcome(
    failing: List(Problem),
    recorded: List(Problem),
    gone: List(GonePlace),
    states: List(DocumentState),
    diagnostics: List(Diagnostic),
    old: List(Problem),
    stale: List(StaleLines),
    strict: Bool,
  )
}

/// The parts of a run that the baseline reads.
type BaselineRun {
  BaselineRun(
    standards: Standards,
    root: String,
    folder: String,
    problems: List(Problem),
    exceptions: List(Exception),
    ran: List(String),
    old_files: OldFiles,
  )
}

/// The lines of the baseline, of the run, and what the run read.
type Lines {
  Lines(
    /// The lines as the files of the baseline hold them.
    stored: Dict(String, List(BaselineLine)),
    /// The lines after each proven move.
    old: Dict(String, List(BaselineLine)),
    current: Dict(String, List(BaselineLine)),
    placed: List(Placed),
    excepted: List(PlacedException),
    items: Dict(String, List(Item)),
    /// Whether the folder of the baseline was there when the run read it.
    found: Bool,
  )
}

/// Compares the problems with the baseline of the standards. Standards
/// with no baseline give each problem as failing.
pub fn apply_baseline(
  standards: Standards,
  root root: String,
  problems problems: List(Problem),
  exceptions exceptions: List(Exception),
  mode mode: BaselineMode,
  ran ran: List(String),
  old_files old_files: OldFiles,
) -> BaselineOutcome {
  case get_baseline(standards) {
    None ->
      create_plain_outcome(problems, diagnostics: [])
      |> set_strict(mode == CheckStrict)
    Some(folder) ->
      apply_folder(
        BaselineRun(
          standards:,
          root:,
          folder:,
          problems:,
          exceptions:,
          ran:,
          old_files:,
        ),
        mode,
      )
  }
}

fn apply_folder(run: BaselineRun, mode: BaselineMode) -> BaselineOutcome {
  case load_baseline(join_root(run.root, run.folder)) {
    Ok(#(found, old)) -> apply_lines(run, old:, found:, mode:)
    Error(diagnostic) -> create_unread_outcome(run, diagnostic)
  }
}

/// Whether the folder is there, and its lines. A folder that is not there
/// has none.
fn load_baseline(
  folder: String,
) -> Result(#(Bool, Dict(String, List(BaselineLine))), Diagnostic) {
  use found <- try(load_folder_presence(folder))
  use old <- try(load_baseline_lines(folder))
  Ok(#(found, old))
}

fn apply_lines(
  run: BaselineRun,
  old old: Dict(String, List(BaselineLine)),
  found found: Bool,
  mode mode: BaselineMode,
) -> BaselineOutcome {
  let items = load_items(run, old)
  let stored = old
  case apply_moves(old, items:, root: run.root, old_files: run.old_files) {
    Ok(old) -> apply_moved_lines(run, stored:, old:, items:, found:, mode:)
    Error(failure) ->
      create_unread_outcome(run, create_failure_diagnostic(failure))
  }
}

fn apply_moved_lines(
  run: BaselineRun,
  stored stored: Dict(String, List(BaselineLine)),
  old old: Dict(String, List(BaselineLine)),
  items items: Dict(String, List(Item)),
  found found: Bool,
  mode mode: BaselineMode,
) -> BaselineOutcome {
  let placed = map(run.problems, create_placed(_, items:, root: run.root))
  let excepted = map(run.exceptions, place_exception(_, items:, root: run.root))
  let current = create_lines(placed, excepted)
  apply_mode(
    mode,
    run:,
    lines: Lines(stored:, old:, current:, placed:, excepted:, items:, found:),
  )
}

fn apply_mode(
  mode: BaselineMode,
  run run: BaselineRun,
  lines lines: Lines,
) -> BaselineOutcome {
  case mode {
    CompareOnly ->
      create_outcome(
        compare_with_lines(lines.placed, lines.old),
        states: [],
        diagnostics: [],
      )
    WriteWhenRecorded(note:) -> save_recorded_lines(run, lines, note:)
    WriteStrict ->
      save_recorded_lines(run, lines, note: None) |> set_strict(True)
    WriteInBranch(root:, problems:, kept:) ->
      save_branch_lines(run, lines:, root:, problems:, kept:)
    RecordRule(rule:) ->
      save_lines(
        run,
        lines:,
        new: record_rule(lines.old, current: lines.current, rule:),
      )
    CheckOnBaseBranch ->
      run_line_check(run, lines:, base: OnBaseBranch, before: [])
    CheckStrict -> run_line_check(run, lines:, base: StrictBase, before: [])
    CheckBranch(root:, problems:, kept:) ->
      run_branch_check(run, lines:, root:, problems:, kept:)
  }
}

/// A branch that changed `rules.jsonl` changed the rules, so its check is
/// strict. Else the check compares with the problems and the lines of the
/// commit where the branch began.
fn run_branch_check(
  run: BaselineRun,
  lines lines: Lines,
  root root: String,
  problems problems: List(Problem),
  kept kept: List(Problem),
) -> BaselineOutcome {
  case load_rules_record_current(run) {
    Error(diagnostic) -> create_unread_outcome(run, diagnostic)
    Ok(False) -> run_line_check(run, lines:, base: StrictBase, before: [])
    Ok(True) -> run_base_check(run, lines:, root:, problems:, kept:)
  }
}

fn run_base_check(
  run: BaselineRun,
  lines lines: Lines,
  root root: String,
  problems problems: List(Problem),
  kept kept: List(Problem),
) -> BaselineOutcome {
  let folder = join_root(root, run.folder)
  let base = {
    use old <- try(load_baseline_lines(folder))
    use before <- try(find_conflicted_files(folder))
    Ok(#(old, before))
  }
  case base {
    Ok(#(old, before)) ->
      run_line_check(
        run,
        lines:,
        base: create_branch_base(
          BaselineRun(..run, root:, problems:, exceptions: []),
          old:,
          kept: filter(lines.placed, is_kept(_, kept)),
        ),
        before:,
      )
    Error(diagnostic) -> create_unread_outcome(run, diagnostic)
  }
}

fn create_branch_base(
  run: BaselineRun,
  old old: Dict(String, List(BaselineLine)),
  kept kept: List(Placed),
) -> CheckBase {
  let items = load_items(run, old)
  BranchBase(
    placed: append(
      map(run.problems, create_placed(_, items:, root: run.root)),
      kept,
    ),
    lines: old,
  )
}

/// A problem of this run that counts as old keeps its place in the files
/// of this run, so it matches itself.
fn is_kept(placed: Placed, kept: List(Problem)) -> Bool {
  contains(kept, placed.problem)
}

/// `before` holds the small files with conflict signs where the branch
/// began. A branch answers only for the signs that it put there.
fn run_line_check(
  run: BaselineRun,
  lines lines: Lines,
  base base: CheckBase,
  before before: List(String),
) -> BaselineOutcome {
  let compared =
    compare_for_check(lines.placed, lines: lines.old, base:, ran: run.ran)
  let #(states, diagnostics) = case load_check_states(run, before:) {
    Ok(states) -> #(states, [])
    Error(diagnostic) -> #([], [diagnostic])
  }
  BaselineOutcome(
    failing: compared.failing,
    recorded: compared.recorded,
    gone: get_gone_places(lines.old, items: lines.items),
    states:,
    diagnostics:,
    old: compared.old,
    stale: compared.stale,
    strict: base == StrictBase,
  )
}

/// A state for each small file of the baseline with the conflict signs of
/// Git. `check` fails for the signs that are not in `before`.
fn get_conflicted_states(
  run: BaselineRun,
  before before: List(String),
) -> Result(List(DocumentState), Diagnostic) {
  find_conflicted_files(join_root(run.root, run.folder))
  |> map_result(map(_, create_conflicted_state(_, folder: run.folder, before:)))
}

fn load_check_states(
  run: BaselineRun,
  before before: List(String),
) -> Result(List(DocumentState), Diagnostic) {
  use rules <- try(get_rules_record_state(run))
  use conflicted <- try(get_conflicted_states(run, before:))
  Ok([rules, ..conflicted])
}

fn create_conflicted_state(
  path: String,
  folder folder: String,
  before before: List(String),
) -> DocumentState {
  DocumentConflicted(
    path: folder <> "/" <> path <> ".jsonl",
    caused: !contains(before, path),
  )
}

/// Whether `rules.jsonl` has the rules of the standards now.
/// A `rules.jsonl` that is not there is not current.
fn load_rules_record_current(run: BaselineRun) -> Result(Bool, Diagnostic) {
  use found <- try(load_text_if_there(get_rules_record_path(run)))
  let rules = create_rules_text(get_rules(run.standards))
  Ok(option.map(found, is_same_text(_, rules)) == Some(True))
}

fn get_rules_record_state(
  run: BaselineRun,
) -> Result(DocumentState, Diagnostic) {
  let path = run.folder <> "/" <> rules_file
  use current <- try(load_rules_record_current(run))
  case current {
    True -> Ok(DocumentUpToDate(path))
    False -> Ok(DocumentOutOfDate(path))
  }
}

fn get_rules_record_path(run: BaselineRun) -> String {
  join_root(run.root, run.folder <> "/" <> rules_file)
}

fn save_recorded_lines(
  run: BaselineRun,
  lines: Lines,
  note note: Option(String),
) -> BaselineOutcome {
  let compared = compare_with_lines(lines.placed, lines.old)
  case compared.failing {
    [] -> save_lines(run, lines:, new: lines.current)
    _ ->
      create_outcome(
        compared,
        states: [DocumentKept(run.folder), ..create_note_states(run, note)],
        diagnostics: [],
      )
      |> set_gone(get_gone_places(lines.old, items: lines.items))
  }
}

/// Says why the run did not compare with the start of the branch, when
/// that could change which problems fail.
fn create_note_states(
  run: BaselineRun,
  note: Option(String),
) -> List(DocumentState) {
  case note {
    Some(reason) -> [DocumentNotCompared(path: run.folder, reason:)]
    None -> []
  }
}

/// A full run of a branch. When the branch must answer for a problem, the
/// baseline stays as it is, so that `baseline rename` still finds the old
/// lines. Else the run writes the lines of each problem except the old
/// ones with no line, which it tells and never records.
fn save_branch_lines(
  run: BaselineRun,
  lines lines: Lines,
  root root: String,
  problems problems: List(Problem),
  kept kept: List(Problem),
) -> BaselineOutcome {
  case load_baseline_lines(join_root(root, run.folder)) {
    Ok(old) ->
      compare_for_check(
        lines.placed,
        lines: lines.old,
        base: create_branch_base(
          BaselineRun(..run, root:, problems:, exceptions: []),
          old:,
          kept: filter(lines.placed, is_kept(_, kept)),
        ),
        ran: run.ran,
      )
      |> save_compared_lines(run, lines:, compared: _)
    Error(unread) ->
      save_recorded_lines(
        run,
        lines,
        note: Some(create_start_note(unread, root:)),
      )
  }
}

/// The note of a full run in a branch whose baseline at the commit where
/// the branch began cannot be read. The copy of that commit is in a
/// temporary folder, so the note names the path in the package.
fn create_start_note(unread: Diagnostic, root root: String) -> String {
  "The run cannot read the baseline of the commit where the branch began, at "
  <> get_repository_relative_path(root, unread.path)
}

fn save_compared_lines(
  run: BaselineRun,
  lines lines: Lines,
  compared compared: CheckComparison,
) -> BaselineOutcome {
  case compared.failing {
    [] -> save_lines_without_old(run, lines:, old: compared.old)
    _ ->
      BaselineOutcome(
        failing: compared.failing,
        recorded: compared.recorded,
        gone: get_gone_places(lines.old, items: lines.items),
        states: [DocumentKept(run.folder)],
        diagnostics: [],
        old: compared.old,
        stale: [],
        strict: False,
      )
  }
}

/// Writes the lines of the problems that are not `old`, and tells `old`.
fn save_lines_without_old(
  run: BaselineRun,
  lines lines: Lines,
  old old: List(Problem),
) -> BaselineOutcome {
  let placed = fold(old, lines.placed, remove_placed)
  save_lines(
    run,
    lines: Lines(..lines, placed:),
    new: create_lines(placed, lines.excepted),
  )
  |> set_old(old)
}

/// The placed problems without one of `problem`.
fn remove_placed(placed: List(Placed), problem: Problem) -> List(Placed) {
  let #(before, after) = split_while(placed, is_other_problem(_, problem))
  append(before, drop(after, 1))
}

fn is_other_problem(placed: Placed, problem: Problem) -> Bool {
  placed.problem != problem
}

fn set_old(outcome: BaselineOutcome, old: List(Problem)) -> BaselineOutcome {
  BaselineOutcome(..outcome, old:)
}

/// Writes the lines `new` in place of the old lines, and compares the
/// problems with them.
fn save_lines(
  run: BaselineRun,
  lines lines: Lines,
  new new: Dict(String, List(BaselineLine)),
) -> BaselineOutcome {
  let path = join_root(run.root, run.folder)
  let state = create_written_state(run.folder, new: !lines.found)
  save_baseline(
    path,
    old: lines.stored,
    lines: new,
    rules_text: Some(create_rules_text(get_rules(run.standards))),
  )
  |> create_written_outcome(
    compared: compare_with_lines(lines.placed, new),
    folder: run.folder,
    state:,
  )
}

/// A person must know when the folder appeared.
fn create_written_state(folder: String, new new: Bool) -> DocumentState {
  case new {
    True -> DocumentCreated(folder)
    False -> DocumentWritten(folder)
  }
}

fn create_written_outcome(
  written: Result(Bool, Diagnostic),
  compared compared: Comparison,
  folder folder: String,
  state state: DocumentState,
) -> BaselineOutcome {
  case written {
    Ok(True) -> create_outcome(compared, states: [state], diagnostics: [])
    Ok(False) ->
      create_outcome(
        compared,
        states: [DocumentUpToDate(folder)],
        diagnostics: [],
      )
    Error(diagnostic) ->
      create_outcome(compared, states: [], diagnostics: [diagnostic])
  }
}

fn create_outcome(
  compared: Comparison,
  states states: List(DocumentState),
  diagnostics diagnostics: List(Diagnostic),
) -> BaselineOutcome {
  BaselineOutcome(
    failing: compared.failing,
    recorded: compared.recorded,
    gone: [],
    states:,
    diagnostics:,
    old: [],
    stale: [],
    strict: False,
  )
}

/// The problems as they are, with no comparison.
fn create_plain_outcome(
  problems: List(Problem),
  diagnostics diagnostics: List(Diagnostic),
) -> BaselineOutcome {
  BaselineOutcome(
    failing: problems,
    recorded: [],
    gone: [],
    states: [],
    diagnostics:,
    old: [],
    stale: [],
    strict: False,
  )
}

/// The outcome when the run cannot read a baseline. Its problems were not
/// compared with the baseline, so the run does not show them: in old code,
/// they are many lines that are not true, and the diagnostic is lost
/// among them. The diagnostics make the run incomplete.
fn create_unread_outcome(
  run: BaselineRun,
  diagnostic: Diagnostic,
) -> BaselineOutcome {
  BaselineOutcome(
    ..create_plain_outcome([], diagnostics: [diagnostic]),
    states: [
      DocumentUnread(
        path: join_root(run.root, run.folder),
        problems: length(run.problems),
      ),
    ],
  )
}

fn set_strict(outcome: BaselineOutcome, strict: Bool) -> BaselineOutcome {
  BaselineOutcome(..outcome, strict:)
}

fn set_gone(
  outcome: BaselineOutcome,
  gone: List(GonePlace),
) -> BaselineOutcome {
  BaselineOutcome(..outcome, gone:)
}

/// The definitions of each file that has a problem, an exception or a
/// line of the baseline, and that is there, by its path from the root.
fn load_items(
  run: BaselineRun,
  old: Dict(String, List(BaselineLine)),
) -> Dict(String, List(Item)) {
  flatten([
    map(run.problems, get_problem_path(_, run.root)),
    map(run.exceptions, get_exception_path(_, run.root)),
    keys(old),
  ])
  |> unique
  |> filter_map(load_file_items(_, run.root))
  |> from_list
}

/// A file that the run cannot read has no definitions. Its problems are
/// in the place `module`, and a line of a file that is gone is gone.
fn load_file_items(
  path: String,
  root: String,
) -> Result(#(String, List(Item)), FileError) {
  read(join_root(root, path))
  |> map_result(create_file_items(path, _))
}

fn create_file_items(path: String, source: String) -> #(String, List(Item)) {
  #(path, get_items(path, source))
}

fn create_placed(
  problem: Problem,
  items items: Dict(String, List(Item)),
  root root: String,
) -> Placed {
  let path = get_problem_path(problem, root)
  Placed(problem:, path:, place: find_place(problem, path:, items:))
}

fn place_exception(
  exception: Exception,
  items items: Dict(String, List(Item)),
  root root: String,
) -> PlacedException {
  let path = get_problem_path(exception.problem, root)
  PlacedException(
    exception:,
    path:,
    place: find_place(exception.problem, path:, items:),
  )
}

fn find_place(
  problem: Problem,
  path path: String,
  items items: Dict(String, List(Item)),
) -> String {
  get_place(
    path,
    items: get(items, path) |> unwrap([]),
    start: problem.span.start,
  )
}

/// The path of the file of a problem, from the root of the package.
fn get_problem_path(problem: Problem, root: String) -> String {
  get_repository_relative_path(root, problem.path)
}

fn get_exception_path(exception: Exception, root: String) -> String {
  get_problem_path(exception.problem, root)
}
