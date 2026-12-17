//// Git repositories with the hooks of the standards, for the tests of the
//// hooks. A template repository is made once: a package that has a copy
//// of the source of this tool in `dev/`, a recorded problem in
//// `src/shop/cart.gleam` and the hooks of `hook install`. Each test copies
//// it, and runs its Git steps as a shell script in the copy.
////
//// The source of the tool is in the repository, and not a path
//// dependency: the hooks build a copy of the staged files in the Git
//// folder, and with a path dependency Gleam resolves the versions again
//// with Hex for each new copy.

import fixtures/packages.{get_current_directory, save_file}
import gleam/string.{join}
import simplifile.{copy_directory, create_directory_all, delete}

/// The folder of the template repository.
const template = "build/test-hook-template"

/// Makes the template repository. Each test of the hooks copies it.
pub fn create_hook_template() -> Result(Nil, String) {
  let _ = delete(template)
  let assert Ok(Nil) = copy_directory("src", template <> "/dev")
  let assert Ok(Nil) = create_directory_all(template <> "/src/shop")
  save_file(template <> "/gleam.toml", shop_toml)
  save_file(template <> "/dev/our_standards.gleam", shop_standards)
  save_file(template <> "/STANDARDS.md", shop_document)
  save_file(template <> "/.gitignore", "build\n")
  case run_steps(template, template_steps) {
    #(0, _) -> Ok(Nil)
    #(_, output) -> Error("the template of the hook tests: " <> output)
  }
}

/// Copies the template repository to `build/test-hook-<name>`, and gives
/// its folder.
pub fn create_hooked_repository(name: String) -> String {
  let root = "build/test-hook-" <> name
  let _ = delete(root)
  let assert #(0, _) =
    run_program("cp", arguments: ["-R", template, root], folder: ".")
  get_current_directory() <> "/" <> root
}

/// Runs `steps` with `sh` in `root`, with the Git settings of the tests
/// and the shell functions of `prelude`. Gives the exit code, and the
/// output with the errors.
pub fn run_steps(root: String, steps: String) -> #(Int, String) {
  run_program(
    "sh",
    arguments: ["-c", join([prelude, steps], "\n")],
    folder: root,
  )
}

/// The Git settings of the tests: none of this computer, a fixed author,
/// and no editor. `bad <name>` prints a function with a nested case, and
/// `good <name>` one with no problem. `try_both` makes a commit with a new
/// problem, then a commit of correct code, and prints both exit codes.
const prelude =
  "set -u
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com GIT_EDITOR=true
bad() { printf 'pub fn %s(x) {\\n  case x {\\n    1 ->\\n      case x {\\n        2 -> 1\\n        _ -> 2\\n      }\\n    _ -> 3\\n  }\\n}\\n' \"$1\"; }
good() { printf 'pub fn %s(x) {\\n  x + 1\\n}\\n' \"$1\"; }
room=.git/dream_quality
try_both() {
  bad extra >> src/shop/page.gleam; git commit -qam bad > /dev/null 2>&1; b=$?
  [ $b = 0 ] && git reset -q --soft HEAD~1
  good show > src/shop/page.gleam; good later >> src/shop/page.gleam
  git commit -qam good > /dev/null 2>&1; g=$?
  echo \"bad $b good $g\"
}
# Runs a command with no terminal, so that a hook cannot ask a question.
no_tty() { perl -MPOSIX -e 'my $p = fork; if ($p) { waitpid($p, 0); exit($? >> 8) } setsid(); exec @ARGV' \"$@\"; }
# Runs a command in a terminal, and gives the answer $1 to the question of a hook.
answer() { python3 -c '
import os, pty, sys
pid, fd = pty.fork()
if pid == 0:
    os.execvp(\"sh\", [\"sh\", \"-c\", sys.argv[2]])
seen = b\"\"
sent = False
while True:
    try:
        data = os.read(fd, 1024)
    except OSError:
        break
    if not data:
        break
    seen += data
    if not sent and b\"[y/N]\" in seen:
        os.write(fd, sys.argv[1].encode() + b\"\\n\")
        sent = True
sys.stdout.write(seen.decode(errors=\"replace\"))
_, status = os.waitpid(pid, 0)
sys.exit(os.waitstatus_to_exitcode(status))
' \"$1\" \"$2\"; }
# Adds the item Docs.Read for src to the standards, with the checklist at the moment $1, and commits it.
ask_checklist() {
  sed -e 's/  type Message, type MessageFinding, type Settings, Commit, OnMessages,/  type Message, type MessageFinding, type Settings, ByReader, Commit, OnMessages, set_include,/' \\
    -e 's/  add_rule, create_standards, set_baseline, set_document, set_paths,/  AtEachCommit, InPullRequest, add_rule, create_standards, set_baseline, set_checklist_moment, set_document, set_paths,/' \\
    -e \"s/  |> set_baseline(\\\"standards_baseline\\\")/  |> add_rule(create_rule(name: \\\"Docs.Read\\\", description: \\\"The change reads well\\\", check: ByReader(steps: [\\\"Read the change.\\\"], good: \\\"It reads well.\\\", fix: \\\"Write it again.\\\")) |> set_include([\\\"src\\/**\\\"])) |> set_checklist_moment($1) |> set_baseline(\\\"standards_baseline\\\")/\" \\
    dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam || return 1
  gleam run --no-print-progress -m our_standards > /dev/null 2>&1
  git add -A && git commit --no-verify -qm 'fix: the checklist' > /dev/null
}"

/// Makes the repository, records the problem of `load`, writes the files
/// of the standards, makes the first commit, and installs the hooks.
const template_steps =
  "bad load > src/shop/cart.gleam && good save >> src/shop/cart.gleam
good show > src/shop/page.gleam
git init -q -b main || exit 1
gleam run --no-print-progress -m our_standards -- baseline record Lint.NoNestedCase > /dev/null || exit 1
gleam run --no-print-progress -m our_standards > /dev/null || exit 1
git add -A && git commit -qm first || exit 1
gleam run --no-print-progress -m our_standards -- hook install > /dev/null"

const shop_toml =
  "name = \"shop\"
version = \"1.0.0\"

[dependencies]
gleam_stdlib = \">= 1.0.0 and < 2.0.0\"
gleam_json = \">= 3.0.0 and < 4.0.0\"
glance = \">= 7.0.1 and < 8.0.0\"
glexer = \">= 2.0.0 and < 3.0.0\"
dream_errors = \">= 1.0.0 and < 2.0.0\"
simplifile = \">= 2.7.0 and < 3.0.0\"
tom = \">= 2.1.0 and < 3.0.0\"
"

const shop_standards =
  "import dream_quality.{
  type Message, type MessageFinding, type Settings, Commit, OnMessages,
  create_message_finding, create_rule,
}
import dream_quality/command.{run_command}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  add_rule, create_standards, set_baseline, set_document, set_paths,
}
import gleam/string

pub fn main() -> Nil {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(create_rule(
    name: \"Git.NoWip\",
    description: \"A commit is finished.\",
    check: OnMessages([Commit], find_wip),
  ))
  |> set_baseline(\"standards_baseline\")
  |> set_document(\"STANDARDS.md\")
  |> set_paths([\"src\"])
  |> run_command
}

fn find_wip(message: Message, _settings: Settings) -> List(MessageFinding) {
  case string.starts_with(message.title, \"WIP\") {
    True -> [create_message_finding(line: 1, message: \"the commit is not finished\")]
    False -> []
  }
}
"

const shop_document =
  "# Our standards

Our own text.

<!-- dream_quality:start -->
<!-- dream_quality:end -->

More of our own text.
"

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
