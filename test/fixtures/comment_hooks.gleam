//// Git repositories whose commit-msg hook runs the command `message` with
//// the standards of the messages of a shop, in a new BEAM on the code of
//// the tests. So a test sees what a real `git commit` does with the
//// comment lines of a message, and which process is above the tool.
////
//// Each test runs its Git steps as one shell script in the repository,
//// with no settings of this computer, a fixed author, and an editor that
//// adds the text of `msg.txt` to the message of Git.

import fixtures/packages.{create_package_with, get_current_directory, save_file}
import gleam/int.{to_string}
import gleam/list
import gleam/string.{join}
import simplifile.{set_permissions_octal}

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

/// Makes the repository `build/test-cli-<name>` with one commit, the
/// hook, and `msg.txt` with `message`. Gives its full path.
pub fn create_comment_repository(
  name: String,
  hook hook: Hook,
  message message: String,
) -> String {
  let root =
    create_package_with(name, [
      #("src/shop.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
      #("msg.txt", message),
    ])
  let full = get_current_directory() <> "/" <> root
  save_file(full <> "/.gitignore", "build\nps.log\nmsg.txt\n")
  save_executable(full <> "/editor.sh", editor)
  save_executable(full <> "/append-editor.sh", append_editor)
  save_executable(full <> "/bin/logged/ps", logged_ps)
  save_executable(full <> "/bin/other/ps", other_ps)
  let assert #(0, _) =
    run_steps(
      full,
      "git init --quiet --initial-branch=main && git add --all && git commit --quiet --message 'feat(cart): start'",
    )
  save_executable(full <> "/.git/hooks/commit-msg", create_hook(full, hook))
  full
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

/// The editor puts the text of msg.txt before the comments of Git.
const editor =
  "#!/bin/sh
cat \"$(dirname \"$0\")/msg.txt\" \"$1\" > \"$1.new\" && mv \"$1.new\" \"$1\"
"

/// This editor writes a title, then the text of Git, then the text of
/// msg.txt: below the scissors line of Git, when there is one.
const append_editor =
  "#!/bin/sh
{ echo 'feat(cart): change the total'; cat \"$1\" \"$(dirname \"$0\")/msg.txt\"; } > \"$1.new\" && mv \"$1.new\" \"$1\"
"

const logged_ps =
  "#!/bin/sh
echo \"ps $*\" >> \"$(dirname \"$0\")/../../ps.log\"
exec /bin/ps \"$@\"
"

const other_ps =
  "#!/bin/sh
echo 'no table here'
"

fn create_hook(root: String, hook: Hook) -> String {
  let #(path, shells) = case hook {
    Direct -> #("", 0)
    ThroughShells(count:) -> #("", count)
    LoggedPs -> #("PATH=\"" <> root <> "/bin/logged:$PATH\"; export PATH\n", 0)
    OtherPs -> #("PATH=\"" <> root <> "/bin/other:$PATH\"; export PATH\n", 0)
  }
  join(
    [
      "#!/bin/sh\n",
      path,
      "n=${SHELLS:-" <> to_string(shells) <> "}\n",
      "if [ \"$n\" -gt 0 ]; then SHELLS=$((n - 1)) sh \"$0\" \"$1\"; exit $?; fi\n",
      "exec \"" <> get_erl() <> "\" -noshell -pa ",
      get_current_directory(),
      "/build/dev/erlang/*/ebin -eval 'fixtures@comment_hook_main:main()' -extra message \"$1\"\n",
    ],
    "",
  )
}

fn save_executable(path: String, content: String) -> Nil {
  let assert Ok(Nil) = simplifile.create_directory_all(get_folder(path))
  save_file(path, content)
  let assert Ok(Nil) = set_permissions_octal(path, 0o755)
  Nil
}

fn get_folder(path: String) -> String {
  case string.split(path, "/") |> list.reverse {
    [_, ..rest] -> rest |> list.reverse |> join("/")
    [] -> path
  }
}

@external(erlang, "comment_hooks_ffi", "get_erl")
fn get_erl() -> String

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
