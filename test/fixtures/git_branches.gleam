//// Git repositories for the tests of `check`. Each Git command runs with
//// no settings of this computer, and with a test author.

import gleam/list.{append}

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
    run_program(
      "env",
      append(
        [
          "GIT_CONFIG_GLOBAL=/dev/null", "GIT_CONFIG_NOSYSTEM=1",
          "GIT_AUTHOR_NAME=Test", "GIT_AUTHOR_EMAIL=test@example.com",
          "GIT_COMMITTER_NAME=Test", "GIT_COMMITTER_EMAIL=test@example.com",
          "git",
        ],
        arguments,
      ),
      root,
    )
  Nil
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
