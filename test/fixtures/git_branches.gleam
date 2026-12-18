//// Git repositories for the tests of `check`. Each Git command runs with
//// no settings of this computer, and with a test author.

import gleam/list.{append, filter_map}
import gleam/string.{split, split_once, starts_with, trim}
import simplifile.{copy_directory, delete, read, set_permissions_octal, write}

/// Makes the package a Git repository on the branch main, with one commit
/// of all its files.
pub fn start_repository(root: String) -> Nil {
  run_git(root, ["init", "--quiet", "--initial-branch=main"])
  commit_all(root)
}

/// Commits each file of the package.
pub fn commit_all(root: String) -> Nil {
  run_git(root, ["add", "--all"])
  run_git(root, ["commit", "--quiet", "--allow-empty", "--message", "Change"])
}

/// Starts a new branch from the current commit, and switches to it.
pub fn start_branch(root: String, name: String) -> Nil {
  run_git(root, ["checkout", "--quiet", "-b", name])
}

/// Runs one Git command in the package, which must succeed.
pub fn run_git(root: String, arguments: List(String)) -> Nil {
  let assert #(0, _) =
    run_program("env", append(git_environment, ["git", ..arguments]), root)
  Nil
}

/// Gives the full name of a commit, such as of `HEAD`.
pub fn read_commit(root: String, reference: String) -> String {
  let assert #(0, output) =
    run_program(
      "env",
      append(git_environment, ["git", "rev-parse", reference]),
      root,
    )
  trim(output)
}

/// The settings of each Git command of the tests: no settings of this
/// computer, a fixed author, and no editor.
const git_environment = [
  "GIT_CONFIG_GLOBAL=/dev/null", "GIT_CONFIG_NOSYSTEM=1", "GIT_AUTHOR_NAME=Test",
  "GIT_AUTHOR_EMAIL=test@example.com", "GIT_COMMITTER_NAME=Test",
  "GIT_COMMITTER_EMAIL=test@example.com", "GIT_EDITOR=true",
]

/// Adds a linked worktree of the repository at `folder`, an absolute
/// path, on a new branch `branch`. A folder of an earlier test run there
/// is deleted first.
pub fn add_worktree(
  root: String,
  folder folder: String,
  branch branch: String,
) -> Nil {
  let _ = delete(folder)
  run_git(root, ["worktree", "add", "--quiet", "-b", branch, folder])
}

/// Merges `branch`, which stops with a conflict that the test resolves.
pub fn run_merge_with_conflict(root: String, branch: String) -> Nil {
  let assert #(1, _) =
    run_program(
      "env",
      append(git_environment, ["git", "merge", "--no-ff", branch]),
      root,
    )
  Nil
}

/// Rebases on `branch`, which stops with a conflict that the test
/// resolves.
pub fn run_rebase_with_conflict(root: String, branch: String) -> Nil {
  let assert #(1, _) =
    run_program("env", append(git_environment, ["git", "rebase", branch]), root)
  Nil
}

/// Copies the folder `from` to the new folder `to`, without its Git
/// folder, as a Git hook copies the staged files.
pub fn copy_without_git(from from: String, to to: String) -> Nil {
  let _ = delete(to)
  let assert Ok(Nil) = copy_directory(from, to)
  let _ = delete(to <> "/.git")
  Nil
}

/// Writes a `pre-commit` hook for the repository that saves each `GIT_`
/// variable that Git gives it in `saved`, an absolute path, and lets the
/// commit pass.
pub fn add_saving_hook(root: String, saved: String) -> Nil {
  let hook = root <> "/.git/hooks/pre-commit"
  let assert Ok(Nil) =
    write(hook, "#!/bin/sh\nenv | grep '^GIT_' > '" <> saved <> "'\n")
  let assert Ok(Nil) = set_permissions_octal(hook, 0o755)
  Nil
}

/// The variables that the hook of `add_saving_hook` saved, as pairs.
pub fn read_saved_variables(saved: String) -> List(#(String, String)) {
  let assert Ok(text) = read(saved)
  split(text, "\n")
  |> filter_map(split_variable)
}

fn split_variable(line: String) -> Result(#(String, String), Nil) {
  case starts_with(line, "GIT_") {
    True -> split_once(line, "=")
    False -> Error(Nil)
  }
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
