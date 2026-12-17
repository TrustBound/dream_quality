//// The files of the word `changed`: the files of the package that differ
//// from the commit where the branch began on the base branch. Git compares
//// that commit with the files on disk, so a staged and an unstaged change
//// both count. A file that Git does not track and does not ignore counts
//// too. A deleted file does not, and a moved file counts at its new path.

import dream_quality/internal/baseline/branch.{
  type BranchStart, type Repository, OnBaseBranch, StartedAt, find_branch_start,
  find_repository, no_git_flags, run_in_repository,
}
import gleam/list.{append, filter, filter_map, sort, unique}
import gleam/result.{is_ok, try}
import gleam/string.{split, starts_with}

/// The paths of the changed files of the package in `root`, from its root,
/// such as `src/shop/cart.gleam`, sorted.
///
/// Returns a message for the person when Git cannot answer: no repository,
/// or no base branch to compare with.
pub fn find_changed_files(
  root: String,
  base_branch base_branch: String,
) -> Result(List(String), String) {
  use repository <- try(find_repository(root, given: no_git_flags, who:))
  use start <- try(find_branch_start(repository, base_branch:, who:))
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
  |> filter_map(drop_prefix(_, repository.prefix))
  |> unique
  |> sort(string.compare)
  |> Ok
}

const who = "changed"

/// The tracked files that differ from the start: from the commit where the
/// branch began, from `HEAD` on the base branch, or each tracked file when
/// the repository has no commit yet.
fn find_tracked(
  repository: Repository,
  start: BranchStart,
) -> Result(List(String), String) {
  case start, has_commit(repository) {
    StartedAt(commit:, ..), _ -> find_different(repository, commit)
    OnBaseBranch, True -> find_different(repository, repository.head)
    OnBaseBranch, False ->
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
) -> Result(List(String), String) {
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

fn has_commit(repository: Repository) -> Bool {
  run_in_repository(repository, [
    "rev-parse",
    "--verify",
    "--quiet",
    repository.head <> "^{commit}",
  ])
  |> is_ok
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
) -> Result(List(String), String) {
  run_in_repository(repository, ["--literal-pathspecs", ..arguments])
  |> result.map(split(_, "\u{0}"))
  |> result.map(filter(_, is_path))
  |> result.map_error(create_git_message)
}

fn is_path(text: String) -> Bool {
  text != ""
}

fn create_git_message(output: String) -> String {
  who <> " cannot read the changed files from Git: " <> output
}

/// The path from the root of the package, when the path is inside it.
fn drop_prefix(path: String, prefix: String) -> Result(String, Nil) {
  case starts_with(path, prefix) {
    True -> Ok(string.drop_start(path, string.length(prefix)))
    False -> Error(Nil)
  }
}
