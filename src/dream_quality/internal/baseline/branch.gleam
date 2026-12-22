//// What a run asks Git: the repository of the package, the commit where
//// the branch began, and a copy of the package at that commit.

import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/internal/syntax/tree.{get_import_module}
import dream_quality/internal/system/failure.{
  type Failure, GleamUnparseable, ReadFailed, RunFailed, format_failure,
  load_file_presence, load_text, parse_gleam, run_command,
}
import glance.{type Module}
import gleam/int.{to_string}
import gleam/list.{filter, filter_map, flatten, map, try_map, unique}
import gleam/option.{type Option, None, Some}
import gleam/result.{map as map_result, map_error, try, unwrap}
import gleam/set.{type Set, contains, from_list, to_list, union}
import gleam/string.{
  drop_start, ends_with, join, length, replace, split, split_once, trim,
}
import simplifile.{type FileError, Enoent, delete, get_files, read}

/// Structured reasons for failure while locating a branch or its files.
pub type BranchError {
  /// Git could not locate the working tree.
  RepositoryUnavailable(who: String, cause: RepositoryError)
  /// The named comparison branch does not exist locally or on origin.
  BaseMissing(who: String, name: String)
  /// The merge head file could not be read.
  MergeFileFailed(cause: Failure)
  /// A command failed during a specific branch operation.
  BranchCommandFailed(operation: Operation, cause: Failure)
  /// Attach the branch operation to a lower-level failure.
  OperationFailed(operation: Operation, cause: BranchError)
  /// A command returned output that the caller normally uses verbatim.
  CommandOutput(
    program: String,
    arguments: List(String),
    folder: String,
    exit_code: Int,
    output: String,
  )
}

/// The operation for which Git or the copy program failed.
pub type Operation {
  /// Run a command for the caller.
  RunProgram
  /// Check for a reference.
  CheckReference(who: String, reference: String)
  /// Read the current branch name.
  CurrentBranch(who: String)
  /// Locate MERGE_HEAD.
  MergePath(who: String)
  /// Locate the branch point.
  MergeBase(who: String, reference: String)
  /// Copy the branch point to a temporary folder.
  CopyStart(who: String)
}

/// The Git repository of a package, and how to reach it.
pub type Repository {
  Repository(
    /// The Git folder that `--git-dir` gave, or `None` when Git finds the
    /// repository from the folder of the package.
    git_folder: Option(String),
    /// The folder where each Git command runs.
    folder: String,
    /// The folder of the package in the repository, such as
    /// `packages/shop/`, or an empty text when the package is the root.
    prefix: String,
    /// The commit that the run judges: `HEAD`, or the commit of `--head`.
    head: String,
    /// The name of the branch from `--branch`, which Git does not give.
    branch: Option(String),
  )
}

/// What the command line says about Git.
pub type GitFlags {
  GitFlags(
    /// The Git folder of `--git-dir` and the path of `--package-path`,
    /// which the Git hooks give together.
    place: Option(#(String, String)),
    /// The commit of `--head`, which the run judges in place of `HEAD`.
    head: Option(String),
    /// The name of `--branch`.
    branch: Option(String),
  )
}

/// Where the branch of a run began.
pub type BranchStart {
  /// The current branch is the base branch, or the repository has no
  /// commit yet.
  OnBaseBranch
  /// The branch began at a commit of the base branch.
  StartedAt(
    /// The commit where the branch began.
    commit: String,
    /// The repository of the package.
    repository: Repository,
  )
}

/// Why Git gave no repository. The run never guesses from the text of Git
/// which one it is: each case keeps what Git said.
pub type RepositoryError {
  /// The program `git` is not on the PATH: `env` ends with the exit code
  /// 127 then.
  GitNotStarted(output: String)
  /// Git ran and gave no repository: the folder is outside any
  /// repository, or Git refuses the repository there.
  NoRepository(folder: String, exit_code: Int, output: String)
}

/// What the comparison of the rules of a branch with its start found.
pub type RulesComparison {
  /// The branch has the rules of its start.
  SameRules
  /// The branch changed the rules.
  ChangedRules
  /// A module of the rules at the start of the branch does not parse. A
  /// start with no readable rules has no rules that the branch could be
  /// equal to, so the branch changed the rules.
  StartRulesUnreadable(cause: Failure)
}

/// The flags of a run that names no Git folder, commit or branch.
pub const no_git_flags = GitFlags(place: None, head: None, branch: None)

/// Render a branch failure only for a command or reporter.
pub fn format_branch_error(error: BranchError) -> String {
  case error {
    RepositoryUnavailable(who:, cause:) -> format_repository_error(cause, who:)
    BaseMissing(who:, name:) ->
      who
      <> " finds no branch "
      <> name
      <> " and no origin/"
      <> name
      <> " to compare with. Fetch it first, or give the base branch with --base=<branch>. In CI, fetch the whole history, such as with fetch-depth: 0"
    MergeFileFailed(cause:) -> format_failure(cause)
    BranchCommandFailed(operation:, cause:) ->
      format_operation(operation) <> format_failure(cause)
    CommandOutput(output:, ..) -> trim(output)
    OperationFailed(operation:, cause:) ->
      format_operation(operation) <> format_branch_error(cause)
  }
}

/// Finds the Git repository of the package in `root`. When `given` has a
/// place, the Git folder and the path of the package in the repository
/// come from the command line, as the Git hooks give them, and `root` can
/// be a copy of the package outside the repository. A relative Git folder
/// is relative to the folder where the run started.
///
/// Returns a message that starts with `who` when there is no repository.
pub fn find_repository(
  root: String,
  given given: GitFlags,
  who who: String,
) -> Result(Repository, BranchError) {
  load_repository(root, given:)
  |> map_error(RepositoryUnavailable(who, _))
}

/// The repository of the package, or what Git said instead.
pub fn load_repository(
  root: String,
  given given: GitFlags,
) -> Result(Repository, RepositoryError) {
  case given.place {
    None -> find_work_tree(root)
    Some(#(git_folder, package_path)) ->
      load_git_folder(root, git_folder:, package_path:)
  }
  |> map_result(set_head(_, given))
}

/// The error in words, with the exit code and the text of Git.
pub fn format_repository_error(
  error: RepositoryError,
  who who: String,
) -> String {
  case error {
    GitNotStarted(output:) ->
      who <> " needs Git, and git is not on the PATH: " <> trim(output)
    NoRepository(folder:, exit_code:, output:) ->
      who
      <> " needs the Git repository of "
      <> folder
      <> ", and Git ended with the exit code "
      <> to_string(exit_code)
      <> ": "
      <> trim(output)
  }
}

/// Finds where the current branch began on `base_branch`, or on
/// `origin/<base_branch>` when there is no local branch of that name.
/// During a merge that is not committed yet, it is where the merge commit
/// begins: the merge base of the base branch, `HEAD` and each commit of
/// `MERGE_HEAD`.
///
/// The branch of `--branch` is the current branch when the command line
/// gives it. A repository with no commit yet is like the base branch: there
/// is nothing to compare with.
///
/// Returns a message that starts with `who` when Git has no commit where
/// the branch began. A check must not pass when it cannot compare.
pub fn find_branch_start(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(BranchStart, BranchError) {
  use found <- try(load_commit_presence(repository, repository.head, who:))
  case found {
    True -> find_named_start(repository, base_branch:, who:)
    False -> Ok(OnBaseBranch)
  }
}

/// The text of a file of the package in the last commit, with each byte as
/// it is, or `None` when that commit has no such file.
pub fn load_commit_file(
  repository: Repository,
  path: String,
) -> Result(Option(String), Failure) {
  let full = repository.prefix <> path
  use listed <- try(
    run_git_command(repository, ["ls-tree", "HEAD", "--", full]),
  )
  case listed {
    "" -> Ok(None)
    _ ->
      run_git_command(repository, ["show", "HEAD:" <> full]) |> map_result(Some)
  }
}

/// Deletes the copy of `copy_commit`. A copy that cannot be deleted stays
/// in the folder for temporary files, where the system deletes it, so the
/// run does not wait for it.
pub fn delete_copy(folder: String) -> Nil {
  let _deleted = delete(folder)
  Nil
}

/// Compares the rules of the branch with the rules where it began: the
/// `gleam.toml` or the `manifest.toml` of the package, a module in `dev/`,
/// or a module that a module in `dev/` imports, directly or through other
/// modules. It compares the files of the package in `root` with the files
/// of the package at the commit where the branch began, in `start`.
///
/// A module of the branch that does not parse is an error: it is the code
/// under check. A module of the start that does not parse is a named case,
/// so the run never stops the repair of a start that does not compile.
pub fn compare_rules(
  root: String,
  start start: String,
) -> Result(RulesComparison, Failure) {
  use own <- try(load_rule_modules(root))
  compare_started_rules(load_rule_modules(start), own:, root:, start:)
}

/// Copies the package at `commit` into the new folder `folder`.
///
/// Returns the root of the package in the copy. Delete the folder after
/// the run with `delete_copy`.
pub fn copy_commit(
  commit: String,
  repository repository: Repository,
  folder folder: String,
  who who: String,
) -> Result(String, BranchError) {
  use _copied <- try(
    run_text(
      "sh",
      arguments: [
        "-c",
        copy_script,
        "sh",
        folder,
        commit,
        option.unwrap(repository.git_folder, ""),
      ],
      folder: repository.folder,
    )
    |> map_error(OperationFailed(CopyStart(who), _)),
  )
  Ok(folder <> "/" <> repository.prefix)
}

/// Runs one Git command in the repository of the package, and gives its
/// output.
pub fn run_in_repository(
  repository: Repository,
  arguments: List(String),
) -> Result(String, BranchError) {
  run_text(
    "git",
    arguments: get_git_arguments(repository, arguments),
    folder: repository.folder,
  )
}

/// Asks Git a question whose answer can be "none": the exit code 1, as
/// `config --get` gives for a setting that is not set, and
/// `symbolic-ref --quiet` and `rev-parse --verify --quiet` give for a
/// reference that is not there. Any other failure is an error.
pub fn run_git_query(
  repository: Repository,
  arguments: List(String),
) -> Result(Option(String), BranchError) {
  let arguments = get_git_arguments(repository, arguments)
  run_program("git", arguments:, folder: repository.folder)
  |> create_query_answer(arguments:, folder: repository.folder)
}

pub fn omit_carriage_returns(text: String) -> String {
  replace(text, "\r\n", "\n")
}

/// Whether the package at `root` has a file at `path`.
pub fn load_package_file_presence(
  path: String,
  root: String,
) -> Result(Bool, Failure) {
  load_file_presence(join_root(root, path))
}

fn run_git_command(
  repository: Repository,
  arguments: List(String),
) -> Result(String, Failure) {
  run_command(
    "git",
    arguments: get_git_arguments(repository, arguments),
    folder: repository.folder,
  )
}

fn create_comparison(changed: Bool) -> RulesComparison {
  case changed {
    True -> ChangedRules
    False -> SameRules
  }
}

fn find_work_tree(root: String) -> Result(Repository, RepositoryError) {
  use folder <- try(run_git(
    ["rev-parse", "--show-toplevel"],
    folder: root,
    shown: root,
  ))
  use prefix <- try(run_git(
    ["rev-parse", "--show-prefix"],
    folder: root,
    shown: root,
  ))
  Ok(Repository(git_folder: None, folder:, prefix:, head: "HEAD", branch: None))
}

/// Runs Git in `folder` for the repository that `shown` names.
fn run_git(
  arguments: List(String),
  folder folder: String,
  shown shown: String,
) -> Result(String, RepositoryError) {
  case run_program("git", arguments:, folder:) {
    #(0, output) -> Ok(trim(output))
    #(127, output) -> Error(GitNotStarted(output:))
    #(exit_code, output) ->
      Error(NoRepository(folder: shown, exit_code:, output:))
  }
}

fn load_git_folder(
  root: String,
  git_folder git_folder: String,
  package_path package_path: String,
) -> Result(Repository, RepositoryError) {
  use absolute <- try(run_git(
    ["--git-dir=" <> git_folder, "rev-parse", "--absolute-git-dir"],
    folder: ".",
    shown: git_folder,
  ))
  Ok(Repository(
    git_folder: Some(absolute),
    folder: root,
    prefix: create_prefix(package_path),
    head: "HEAD",
    branch: None,
  ))
}

/// `packages/shop` and `packages/shop/` give `packages/shop/`, and an
/// empty path gives an empty prefix.
fn create_prefix(package_path: String) -> String {
  case package_path, ends_with(package_path, "/") {
    "", _ -> ""
    _, True -> package_path
    _, False -> package_path <> "/"
  }
}

/// Makes the folder `$1`, and unpacks the files of the commit `$2` into it.
/// `$3` is the Git folder, or empty.
const copy_script =
  "mkdir -p \"$1\" && git ${3:+--git-dir=\"$3\"} archive --format=tar --output=\"$1.tar\" \"$2\" && tar -xf \"$1.tar\" -C \"$1\"; status=$?; rm -f \"$1.tar\"; exit $status"

fn find_start(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(BranchStart, BranchError) {
  use reference <- try(find_base_reference(repository, base_branch:, who:))
  use heads <- try(get_merge_heads(repository, who))
  use commit <- try(
    run_in_repository(repository, [
      "merge-base",
      reference,
      repository.head,
      ..heads
    ])
    |> map_error(OperationFailed(MergeBase(who, reference), _)),
  )
  Ok(StartedAt(commit:, repository:))
}

/// The commits of a merge that is not committed yet: one line of
/// `MERGE_HEAD` for each, and more than one for an octopus merge. A run
/// that judges another commit than `HEAD` has none, and so has a
/// repository with no `MERGE_HEAD`.
fn get_merge_heads(
  repository: Repository,
  who: String,
) -> Result(List(String), BranchError) {
  case repository.head {
    "HEAD" -> load_merge_heads(repository, who)
    _ -> Ok([])
  }
}

fn load_merge_heads(
  repository: Repository,
  who: String,
) -> Result(List(String), BranchError) {
  use path <- try(
    run_in_repository(repository, [
      "rev-parse",
      "--path-format=absolute",
      "--git-path",
      "MERGE_HEAD",
    ])
    |> map_error(OperationFailed(MergePath(who), _)),
  )
  read(path) |> create_merge_heads(path:)
}

/// No `MERGE_HEAD` means no merge.
fn create_merge_heads(
  read: Result(String, FileError),
  path path: String,
) -> Result(List(String), BranchError) {
  case read {
    Ok(text) -> Ok(split_lines(text))
    Error(Enoent) -> Ok([])
    Error(cause) -> Error(MergeFileFailed(ReadFailed(path, cause)))
  }
}

/// Whether one of the files differs between the package and the copy, as
/// the comparison sees them. It stops at the first file that differs.
fn find_changed_file(
  paths: List(String),
  root root: String,
  start start: String,
) -> Result(Bool, Failure) {
  case paths {
    [] -> Ok(False)
    [path, ..rest] -> {
      use own <- try(load_compared_file(root, path))
      use started <- try(load_compared_file(start, path))
      find_any_change(own == started, rest:, root:, start:)
    }
  }
}

fn find_any_change(
  same: Bool,
  rest rest: List(String),
  root root: String,
  start start: String,
) -> Result(Bool, Failure) {
  case same {
    True -> find_changed_file(rest, root:, start:)
    False -> Ok(True)
  }
}

/// The text of a file as the comparison sees it, or `None` when the
/// package has no such file. Gleam writes the path of a local dependency
/// in `manifest.toml` from the folder where it builds, so a copy of the
/// package has another path. The path comes from `gleam.toml`, which the
/// comparison reads too, so it is left out.
fn load_compared_file(
  root: String,
  path: String,
) -> Result(Option(String), Failure) {
  let full = join_root(root, path)
  read(full) |> create_compared(path:, full:)
}

/// A file that is not there is a stated case: `None`.
fn create_compared(
  read: Result(String, FileError),
  path path: String,
  full full: String,
) -> Result(Option(String), Failure) {
  case read {
    Ok(text) -> Ok(Some(omit_local_paths(omit_carriage_returns(text), path)))
    Error(Enoent) -> Ok(None)
    Error(cause) -> Error(ReadFailed(full, cause))
  }
}

fn omit_local_paths(text: String, path: String) -> String {
  case path {
    "manifest.toml" -> split(text, "\n") |> map(omit_local_path) |> join("\n")
    _ -> text
  }
}

/// `path = "../tiny"` becomes `path = ""`, in the package and in the
/// requirements.
fn omit_local_path(line: String) -> String {
  case split_once(line, "path = \"") {
    Ok(#(before, after)) -> before <> "path = \"\"" <> trim_through_quote(after)
    Error(Nil) -> line
  }
}

/// The text after the closing quote of a quoted path.
fn trim_through_quote(text: String) -> String {
  split_once(text, "\"") |> map_result(second) |> unwrap("")
}

fn second(pair: #(String, String)) -> String {
  pair.1
}

/// The local branch, or else the branch of the remote `origin`.
fn find_base_reference(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(String, BranchError) {
  use local <- try(load_commit_presence(repository, base_branch, who:))
  use remote <- try(load_commit_presence(
    repository,
    "origin/" <> base_branch,
    who:,
  ))
  validate_base_reference(local:, remote:, base_branch:, who:)
}

fn validate_base_reference(
  local local: Bool,
  remote remote: Bool,
  base_branch base_branch: String,
  who who: String,
) -> Result(String, BranchError) {
  case local, remote {
    True, _ -> Ok(base_branch)
    False, True -> Ok("origin/" <> base_branch)
    False, False -> Error(BaseMissing(who, base_branch))
  }
}

/// Whether Git has the commit. `rev-parse --verify --quiet` ends with the
/// exit code 1 when it has none; any other failure stops the run.
fn load_commit_presence(
  repository: Repository,
  reference: String,
  who who: String,
) -> Result(Bool, BranchError) {
  let arguments =
    get_git_arguments(repository, [
      "rev-parse",
      "--verify",
      "--quiet",
      reference <> "^{commit}",
    ])
  run_program("git", arguments:, folder: repository.folder)
  |> create_commit_presence(
    arguments:,
    reference:,
    folder: repository.folder,
    who:,
  )
}

/// The exit code 1 of `rev-parse --verify --quiet` is the stated "no such
/// commit".
fn create_commit_presence(
  ran: #(Int, String),
  arguments arguments: List(String),
  reference reference: String,
  folder folder: String,
  who who: String,
) -> Result(Bool, BranchError) {
  case ran {
    #(0, _output) -> Ok(True)
    #(1, _output) -> Ok(False)
    #(exit_code, output) ->
      Error(BranchCommandFailed(
        CheckReference(who, reference),
        RunFailed(program: "git", arguments:, folder:, exit_code:, output:),
      ))
  }
}

/// The modules that the modules in `dev/` import, by their path from the
/// root of the package. A package with no `dev/` folder has none.
fn load_rule_modules(root: String) -> Result(Set(String), Failure) {
  let dev = root <> "/dev"
  use files <- try(get_files(dev) |> create_dev_files(dev:))
  files
  |> filter(ends_with(_, ".gleam"))
  |> map(drop_start(_, length(root) + 1))
  |> add_imported(set.new(), paths: _, root:)
}

/// No `dev/` folder means no rule modules.
fn create_dev_files(
  listed: Result(List(String), FileError),
  dev dev: String,
) -> Result(List(String), Failure) {
  case listed {
    Ok(files) -> Ok(files)
    Error(Enoent) -> Ok([])
    Error(cause) -> Error(ReadFailed(dev, cause))
  }
}

fn add_imported(
  seen: Set(String),
  paths paths: List(String),
  root root: String,
) -> Result(Set(String), Failure) {
  case filter(unique(paths), is_new(_, seen)) {
    [] -> Ok(seen)
    new -> {
      use imported <- try(try_map(new, load_imported_paths(_, root)))
      add_imported(union(seen, from_list(new)), paths: flatten(imported), root:)
    }
  }
}

fn is_new(path: String, seen: Set(String)) -> Bool {
  !contains(seen, path)
}

/// The files of the package that one module imports.
fn load_imported_paths(
  path: String,
  root: String,
) -> Result(List(String), Failure) {
  let full = join_root(root, path)
  use text <- try(load_text(full))
  use parsed <- try(parse_gleam(text, path: full))
  let modules = get_import_modules(parsed)
  use paths <- try(try_map(modules, get_module_paths(_, root)))
  Ok(flatten(paths))
}

fn get_import_modules(parsed: Module) -> List(String) {
  map(parsed.imports, get_import_module)
}

fn get_module_paths(
  module: String,
  root: String,
) -> Result(List(String), Failure) {
  ["src/", "dev/", "test/"]
  |> map(join_module_path(_, module))
  |> try_map(load_path_presence(_, root))
  |> map_result(find_present_paths)
}

fn load_path_presence(
  path: String,
  root: String,
) -> Result(#(String, Bool), Failure) {
  load_package_file_presence(path, root) |> map_result(pair(path, _))
}

fn pair(path: String, found: Bool) -> #(String, Bool) {
  #(path, found)
}

fn find_present_paths(pairs: List(#(String, Bool))) -> List(String) {
  filter_map(pairs, get_found_path)
}

fn get_found_path(pair: #(String, Bool)) -> Result(String, Nil) {
  case pair.1 {
    True -> Ok(pair.0)
    False -> Error(Nil)
  }
}

fn join_module_path(folder: String, module: String) -> String {
  folder <> module <> ".gleam"
}

fn split_lines(output: String) -> List(String) {
  split(output, "\n")
  |> filter(is_line)
}

fn is_line(line: String) -> Bool {
  line != ""
}

/// The arguments of a Git command, after `--git-dir` when it is given.
fn get_git_arguments(
  repository: Repository,
  arguments: List(String),
) -> List(String) {
  case repository.git_folder {
    Some(git_folder) -> ["--git-dir=" <> git_folder, ..arguments]
    None -> arguments
  }
}

/// Runs a program in the folder. Gives its output without the last new
/// line, or its output as the error when it fails.
fn run_text(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, BranchError) {
  run_bytes(program, arguments:, folder:)
  |> map_result(trim)
}

/// The output of a program with each byte as it is: `Ok` when its exit
/// code is 0. A failure gives the words of the program, or, when it
/// printed nothing, the command and its exit code: a cause is never
/// empty.
fn run_bytes(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, BranchError) {
  run_program(program, arguments:, folder:)
  |> create_run_bytes(program:, arguments:, folder:)
}

fn create_run_bytes(
  ran: #(Int, String),
  program program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, BranchError) {
  case ran, trim(ran.1) {
    #(0, output), _ -> Ok(output)
    #(exit_code, output), "" ->
      Error(BranchCommandFailed(
        RunProgram,
        RunFailed(program:, arguments:, folder:, exit_code:, output:),
      ))
    #(exit_code, output), _ ->
      Error(CommandOutput(program:, arguments:, folder:, exit_code:, output:))
  }
}

fn format_operation(operation: Operation) -> String {
  case operation {
    RunProgram -> ""
    CheckReference(who:, reference:) ->
      who <> " cannot ask Git for " <> reference <> ": "
    CurrentBranch(who:) -> who <> " cannot read the branch from Git: "
    MergePath(who:) -> who <> " cannot find the merge in Git: "
    MergeBase(who:, reference:) ->
      who <> " finds no commit where this branch began on " <> reference <> ": "
    CopyStart(who:) -> who <> " cannot copy the commit where the branch began: "
  }
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

fn set_head(repository: Repository, given: GitFlags) -> Repository {
  Repository(
    ..repository,
    head: option.unwrap(given.head, "HEAD"),
    branch: given.branch,
  )
}

fn find_named_start(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(BranchStart, BranchError) {
  use current <- try(load_current_branch(repository, who))
  case current == base_branch {
    True -> Ok(OnBaseBranch)
    False -> find_start(repository, base_branch:, who:)
  }
}

fn load_current_branch(
  repository: Repository,
  who: String,
) -> Result(String, BranchError) {
  case repository.branch {
    Some(name) -> Ok(name)
    None ->
      run_in_repository(repository, ["rev-parse", "--abbrev-ref", "HEAD"])
      |> map_error(OperationFailed(CurrentBranch(who), _))
  }
}

/// The rules of the start that do not parse are a named case; the start
/// that the run cannot read stops it.
fn compare_started_rules(
  started: Result(Set(String), Failure),
  own own: Set(String),
  root root: String,
  start start: String,
) -> Result(RulesComparison, Failure) {
  case started {
    Ok(started) -> compare_rule_files(own:, started:, root:, start:)
    Error(GleamUnparseable(..) as cause) -> Ok(StartRulesUnreadable(cause:))
    Error(failure) -> Error(failure)
  }
}

fn compare_rule_files(
  own own: Set(String),
  started started: Set(String),
  root root: String,
  start start: String,
) -> Result(RulesComparison, Failure) {
  [["gleam.toml", "manifest.toml"], to_list(own), to_list(started)]
  |> flatten
  |> unique
  |> find_changed_file(root:, start:)
  |> map_result(create_comparison)
}

/// The exit code 1 is the stated "none" of the question.
fn create_query_answer(
  ran: #(Int, String),
  arguments arguments: List(String),
  folder folder: String,
) -> Result(Option(String), BranchError) {
  case ran {
    #(0, output) -> Ok(Some(trim(output)))
    #(1, _output) -> Ok(None)
    #(exit_code, output) ->
      Error(BranchCommandFailed(
        RunProgram,
        RunFailed(program: "git", arguments:, folder:, exit_code:, output:),
      ))
  }
}
