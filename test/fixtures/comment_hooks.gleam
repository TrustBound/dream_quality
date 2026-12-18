//// Git repositories whose commit-msg hook runs the command `message` with
//// the standards of the messages of a shop, in a new BEAM on the code of
//// the tests. So a test sees what a real `git commit` does with the
//// comment lines of a message, and which process is above the tool.
////
//// Each test runs its Git steps as one shell script in the repository,
//// with no settings of this computer, a fixed author, and an editor that
//// adds the text of `msg.txt` to the message of Git.

/// How the hook starts the tool.
pub type Hook {
  /// The hook starts the tool itself.
  Direct
  /// The hook starts the tool through this many shells, one in the other.
  ThroughShells(count: Int)
  /// The hook puts a `ps` first on the PATH that writes each call in
  /// `ps.log`, and runs the real one.
  LoggedPs
  /// The hook puts a `ps` first on the PATH that prints other text.
  OtherPs
}

/// The part of a step that commits, then prints `commit-exit=<code>` and
/// the message of the last commit.
pub fn commit_and_show(arguments: String) -> String {
  "echo change >> src/shop.gleam && git add src/shop.gleam && git commit --quiet "
  <> arguments
  <> "; echo commit-exit=$?; git log -1 --format=%B"
}

/// Runs the shell script in the repository. Gives the exit code and what
/// it printed, with the errors.
pub fn run_steps(root: String, script: String) -> #(Int, String) {
  run_program(
    "env",
    arguments: [
      "GIT_CONFIG_GLOBAL=/dev/null",
      "GIT_CONFIG_NOSYSTEM=1",
      "GIT_AUTHOR_NAME=Test",
      "GIT_AUTHOR_EMAIL=test@example.com",
      "GIT_COMMITTER_NAME=Test",
      "GIT_COMMITTER_EMAIL=test@example.com",
      "GIT_EDITOR=" <> root <> "/editor.sh",
      "sh",
      "-c",
      script,
    ],
    folder: root,
  )
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
