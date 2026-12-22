//// The files of the word `changed`: the files of the package that differ
//// from the commit where the branch began on the base branch. Git compares
//// that commit with the files on disk, so a staged and an unstaged change
//// both count. A file that Git does not track and does not ignore counts
//// too. A deleted file does not, and a moved file counts at its new path.

import dream_quality/internal/baseline/branch.{
  type BranchError, type BranchStart, type Repository, OnBaseBranch, StartedAt,
  find_branch_start, find_repository, format_branch_error, no_git_flags,
  run_git_query, run_in_repository,
}
import gleam/list.{append, filter, map, sort, unique}
import gleam/option.{type Option, None, Some}
import gleam/result.{map_error, try}
import gleam/string.{compare, drop_start, length, split, starts_with}

/// Where discovery of the changed paths stopped.
pub type ChangedFilesError {
  /// Git could not identify the repository, branch point or head.
  BranchLookupFailed(cause: BranchError)
  /// Git could not list the paths to check.
  PathsFailed(cause: BranchError)
}

/// The paths of the changed files of the package in `root`, from its root,
/// such as `src/shop/cart.gleam`, sorted.
///
/// Keep the Git failure until the command issues its diagnostic.
pub fn find_changed_files(
  root: String,
  base_branch base_branch: String,
) -> Result(List(String), ChangedFilesError) {
  use repository <- try(
    find_repository(root, given: no_git_flags, who:)
    |> map_error(BranchLookupFailed),
  )
  use start <- try(
    find_branch_start(repository, base_branch:, who:)
    |> map_error(BranchLookupFailed),
  )
  use tracked <- try(find_tracked(repository, start))
  use untracked <- try(
    run_git_paths(repository, [
      "ls-files",
      "-z",
      "--others",
      "--exclude-standard",
      "--",
      get_pathspec(repository),
    ]),
  )
  append(tracked, untracked)
  |> filter(starts_with(_, repository.prefix))
  |> map(trim_prefix(_, repository.prefix))
  |> unique
  |> sort(compare)
  |> Ok
}

/// Describe a changed-file failure in a command diagnostic.
pub fn format_changed_files_error(error: ChangedFilesError) -> String {
  case error {
    BranchLookupFailed(cause:) -> format_branch_error(cause)
    PathsFailed(cause:) ->
      who
      <> " cannot read the changed files from Git: "
      <> format_branch_error(cause)
  }
}

const who = "changed"

/// The tracked files that differ from the start: from the commit where the
/// branch began, from `HEAD` on the base branch, or each tracked file when
/// the repository has no commit yet.
fn find_tracked(
  repository: Repository,
  start: BranchStart,
) -> Result(List(String), ChangedFilesError) {
  use head <- try(load_head_commit(repository))
  find_started_files(start, head:, repository:)
}

/// A base branch with no commit yet has every tracked file as changed.
fn find_started_files(
  start: BranchStart,
  head head: Option(String),
  repository repository: Repository,
) -> Result(List(String), ChangedFilesError) {
  case start, head {
    StartedAt(commit:, ..), _ -> find_different(repository, commit)
    OnBaseBranch, Some(_commit) -> find_different(repository, repository.head)
    OnBaseBranch, None ->
      run_git_paths(repository, [
        "ls-files",
        "-z",
        "--cached",
        "--",
        get_pathspec(repository),
      ])
  }
}

/// The files that differ between the commit and the files on disk. With
/// no rename detection, a moved file is a new path and a deleted one, and
/// the filter leaves out each deleted path.
fn find_different(
  repository: Repository,
  commit: String,
) -> Result(List(String), ChangedFilesError) {
  run_git_paths(repository, [
    "diff",
    "-z",
    "--name-only",
    "--no-renames",
    "--diff-filter=d",
    commit,
    "--",
    get_pathspec(repository),
  ])
}

/// The commit of the head, or `None` before the first commit.
fn load_head_commit(
  repository: Repository,
) -> Result(Option(String), ChangedFilesError) {
  run_git_query(repository, [
    "rev-parse",
    "--verify",
    "--quiet",
    repository.head <> "^{commit}",
  ])
  |> map_error(BranchLookupFailed)
}

/// The folder of the package in the repository, or the whole repository.
/// `--literal-pathspecs` keeps a `*` or a `[` in the name a plain letter.
fn get_pathspec(repository: Repository) -> String {
  case repository.prefix {
    "" -> "."
    prefix -> prefix
  }
}

/// Git names each path from the top of the repository, and ends each one
/// with a zero byte, so a path with a space or a new line stays whole.
fn run_git_paths(
  repository: Repository,
  arguments: List(String),
) -> Result(List(String), ChangedFilesError) {
  run_in_repository(repository, ["--literal-pathspecs", ..arguments])
  |> result.map(split(_, "\u{0}"))
  |> result.map(filter(_, is_path))
  |> map_error(PathsFailed)
}

fn is_path(text: String) -> Bool {
  text != ""
}

/// The path from the root of the package, for a path inside it.
fn trim_prefix(path: String, prefix: String) -> String {
  drop_start(path, length(prefix))
}
