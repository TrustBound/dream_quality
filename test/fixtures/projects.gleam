//// Every scratch package and Git repository of the tests comes from this
//// module. A test calls one of its helpers, and gets a folder of its own
//// under `build/`, with a name that no other test uses. Nothing else in
//// `test/` runs `git init` or writes a `gleam.toml` for a new project.
////
//// `create_project_states` runs one time, before the first test. It
//// deletes the folders of an earlier run, and makes the states that the
//// helpers copy. A helper never deletes a folder: when its folder is
//// there already, two tests use the same name, and the helper fails.
////
//// The states:
////
//// - `empty-repository`, in `build/projects.noindex/`: the `.git` folder
////   of `git init` on the branch `main`, with no settings of this
////   computer. `start_repository` and `commit_package` copy it in place
////   of a new `git init`. It has no commit, so no date is in it.
//// - the hook template, in `build/hooks.noindex/`: made by
////   `create_hook_template` before the first test of the hooks, with a
////   fixed author, and copied by `create_hooked_repository`.
////
//// The other helpers write their few files directly: a copy of a state
//// would take as long as the write.
////
//// The hook tests use Git repositories with the hooks of the standards.
//// A template repository is made once: a package that has a copy
//// of the source of this tool in `dev/`, a recorded problem in
//// `src/shop/cart.gleam`, the hooks of `hook install`, and a private
//// folder that the pre-commit hook built once. Each test copies it, and
//// runs its Git steps as a shell script in the copy.
////
//// A copy of the template keeps the built private folder: the copy
//// writes its own path into the folder, as the hook does after a build.
//// So the first commit of a test does not compile the tool again. A
//// build has no path in it, so its copy works in the new folder. The
//// tests of an empty, moved, copied or broken private folder make that
//// state in their own steps, and the hook builds again.
////
//// The source of the tool is in the repository, and not a path
//// dependency: the hooks build a copy of the staged files in the Git
//// folder, and with a path dependency Gleam resolves the versions again
//// with Hex for each new copy.
////
//// No test fetches anything. The template depends only on the packages
//// from Hex that the tool needs, at the exact versions of the manifest of
//// the root package, so Gleam takes them from its own cache, which the
//// download of the root package filled. A dependency of the root from Git
//// or a path is not a dependency of the template: its source goes into
//// `dev/`, next to the source of the tool. So a new version of a
//// dependency changes only `gleam.toml` and `manifest.toml` of the root.

import fixtures/comment_hooks.{
  type Hook, Direct, LoggedPs, OtherPs, ThroughShells,
  run_steps as run_comment_steps,
}
import fixtures/git_branches.{commit_all, read_commit, run_git}
import fixtures/init_folders.{create_manifest, save_nested}
import fixtures/packages.{
  create_directory_if_missing, create_empty_directory, fixture_root,
  get_current_directory, save_file, set_no_permissions,
}
import gleam/dict.{type Dict, from_list, get}
import gleam/int.{to_string}
import gleam/list.{
  any, append, drop, each, filter, filter_map, find, flat_map, length, map,
  reverse, take,
}
import gleam/regexp.{from_string, replace}
import gleam/result.{replace_error, try, unwrap}
import gleam/set.{type Set, contains, insert, new}
import gleam/string.{join, split, starts_with, trim}
import simplifile.{
  copy_directory, create_directory_all, create_symlink, describe_error,
  is_directory, is_file, read, set_permissions_octal, write,
}
import tom.{type Toml, InlineTable, get_array, get_string, get_table, parse}

/// The Git settings of the tests: none of this computer, a fixed author,
/// and no editor. `bad <name>` prints a function with a nested case, and
/// `good <name>` one with no problem. `try_both` makes a commit with a new
/// problem, then a commit of correct code, and prints both exit codes.
const prelude =
  "set -u
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com GIT_EDITOR=true
bad() { printf 'pub fn %s(x) {\\n  case x {\\n    1 ->\\n      case x {\\n        2 -> 1\\n        _ -> 2\\n      }\\n    _ -> 3\\n  }\\n}\\n' \"$1\"; }
good() { printf 'pub fn %s(x) {\\n  x + 1\\n}\\n' \"$1\"; }
room=.git/dream_quality/%2F
# Makes a bare repository at the path $1, as the remote of a test.
create_remote() { git init -q --bare \"$1\"; }
# Makes the folder a Git repository on the branch $1, with no commit.
start_empty_repository() { git init -q -b \"$1\"; }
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
# Copies the package into the folder $1, commits it, and installs its hooks.
# The package is a copy of the root package, so it starts with a copy of the
# two builds of the root package: its own, and the one in its private folder.
# So no test builds the same package from nothing. $1 is a plain name.
add_package() {
  mkdir -p \"$1\" && cp -R gleam.toml manifest.toml dev src STANDARDS.md standards_baseline .gitignore \"$1/\" || return 1
  copy build \"$1/build\" || return 1
  git add -A \"$1\" && git commit --no-verify -qm \"fix: the package $1\" || return 1
  (cd \"$1\" && gleam run --no-print-progress -m our_standards -- hook install > /dev/null 2>&1) || return 1
  seed_seat \"$(git rev-parse --absolute-git-dir)\" \"%2F$1\" \"$1/\"
}
# Gives a new private folder the build of the root package, as the hook
# would after its first build, so no test builds the same package from
# nothing when it only moves it: $1 is the Git folder, $2 the name of the
# private folder, $3 the folder of the package in the tree, with a / at its
# end or empty, and $4 the build to copy, by default the one of the root.
seed_seat() {
  seat=\"$1/dream_quality/$2\"
  mkdir -p \"$seat/tree/$3\" && copy \"${4:-$room/tree/build}\" \"$seat/tree/$3build\" && printf '%s\\n' \"$seat\" > \"$seat/place\"
}
# Makes each package from Hex in manifest.toml a path dependency to the
# download of this tool in $tool_root/build/packages, at the same version,
# and writes manifest.toml again. Gleam asks Hex for the versions of each
# package that has a path dependency, also with a manifest, unless every
# dependency is a path. A test that adds a path dependency runs this
# first, so that it needs no network.
local_dependencies() {
  names=$(sed -n 's/^  { name = \"\\([^\"]*\\)\".*source = \"hex\".*/\\1/p' manifest.toml)
  [ -n \"$names\" ] || return 1
  { sed '/^\\[dependencies\\]/,$d' gleam.toml; echo '[dependencies]'
    for name in $names; do printf '%s = { path = \"%s/build/packages/%s\" }\\n' \"$name\" \"$tool_root\" \"$name\"; done
  } > gleam.tmp && mv gleam.tmp gleam.toml || return 1
  gleam deps download > /dev/null 2>&1
}
# Adds the rule Git.BranchWip, which reports a branch whose name starts with WIP, and commits it.
ask_branch_rule() {
  sed -e 's/  type Message, type MessageFinding, type Settings, Commit, OnMessages,/  type Message, type MessageFinding, type Settings, BranchName, Commit, OnMessages,/' \\
    -e \"s/  |> set_baseline(\\\"standards_baseline\\\")/  |> add_rule(create_rule(name: \\\"Git.BranchWip\\\", description: \\\"A branch is finished.\\\", check: OnMessages([BranchName], find_wip))) |> set_baseline(\\\"standards_baseline\\\")/\" \\
    dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam || return 1
  gleam run --no-print-progress -m our_standards > /dev/null 2>&1
  git add -A && git commit --no-verify -qm 'fix: the rule of branches' > /dev/null
}
# Adds the rules Git.ForbiddenFiles and Git.ForbiddenFilesIgnored for .env files, and commits them.
ask_secret_rules() {
  sed -e 's|^import dream_quality/rules/code.{no_nested_case}|import dream_quality/rules/code.{no_nested_case} import dream_quality/rules/git.{create_forbidden_paths, forbidden_files, forbidden_files_ignored}|' \\
    -e \"s/  |> set_baseline(\\\"standards_baseline\\\")/  |> add_rule(forbidden_files(create_forbidden_paths(patterns: [\\\"**\\/.env\\\"]))) |> add_rule(forbidden_files_ignored(create_forbidden_paths(patterns: [\\\"**\\/.env\\\"]))) |> set_baseline(\\\"standards_baseline\\\")/\" \\
    dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam || return 1
  gleam run --no-print-progress -m our_standards > /dev/null 2>&1
  git add -A && git commit --no-verify -qm 'fix: the rules of secret files' > /dev/null
}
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
/// of the standards, makes the first commit, installs the hooks, and runs
/// the pre-commit hook once, which builds the private folder and stages
/// nothing.
const template_steps =
  "bad load > src/shop/cart.gleam && good save >> src/shop/cart.gleam
good show > src/shop/page.gleam
git init -q -b main || exit 1
gleam run --no-print-progress -m our_standards -- baseline record Lint.NoNestedCase > /dev/null || exit 1
gleam run --no-print-progress -m our_standards > /dev/null || exit 1
git add -A && git commit -qm first || exit 1
gleam run --no-print-progress -m our_standards -- hook install > /dev/null || exit 1
.git/hooks/pre-commit > /dev/null 2>&1 || exit 1
[ -f .git/dream_quality/%2F/tree/build/dev/erlang/shop/ebin/shop.app ] && [ -z \"$(git status --porcelain)\" ]"

/// The `gleam.toml` and `manifest.toml` of the template, and the
/// dependencies of the root whose source goes into `dev/`.
type TemplateDependencies {
  TemplateDependencies(
    /// The text of `gleam.toml`.
    gleam_toml: String,
    /// The text of `manifest.toml`.
    manifest: String,
    /// The dependencies of the root from Git or a path.
    copied: List(String),
  )
}

/// The folder of the states that the helpers copy.
const states = "build/projects.noindex"

/// The folders of the scratch projects of an earlier run.
const old_folders =
  "build/test-config build/test-fix build/test-cli-* build/test-init-* build/test-types-* build/locked-tree build/pkgmix build/hooks.noindex build/projects.noindex"

/// Deletes the scratch projects of an earlier run, then makes each state
/// that the helpers copy. The test main calls it one time, before the
/// first test.
pub fn create_project_states() -> Nil {
  let assert #(0, _) =
    run_program(
      "sh",
      arguments: [
        "-c",
        // A stopped run can leave a folder that a test locked, so each
        // folder gets its permissions back first.
        "chmod -R u+rwx "
          <> old_folders
          <> " 2> /dev/null; rm -rf "
          <> old_folders,
      ],
      folder: ".",
    )
  create_new_directory(states <> "/empty-repository")
  run_git(states <> "/empty-repository", [
    "init", "--quiet", "--initial-branch=main",
  ])
}

/// Makes the empty folder of a new project, for a test that writes the
/// whole project itself, such as a repository with packages in folders.
/// The folder must not be there.
pub fn create_project_folder(path: String) -> Nil {
  create_new_directory(path)
}

/// Writes the `gleam.toml` of a package in `root`, with only its name:
/// `name = "<name>"`. It makes the folders that are missing. A test whose
/// subject is the text of a `gleam.toml` writes that text itself.
pub fn create_package_toml(root: String, name name: String) -> Nil {
  save_nested(root <> "/gleam.toml", "name = \"" <> name <> "\"\n")
}

/// Makes the package a Git repository on the branch main, with one commit
/// of all its files.
pub fn start_repository(root: String) -> Nil {
  start_empty_repository(root, branch: "main")
  commit_all(root)
}

/// Makes the package a Git repository on the branch `branch`, with no
/// commit: a copy of the state `empty-repository`, as `git init` makes it.
pub fn start_empty_repository(root: String, branch branch: String) -> Nil {
  let assert Ok(Nil) =
    copy_directory(states <> "/empty-repository/.git", root <> "/.git")
  let assert Ok(Nil) =
    write(root <> "/.git/HEAD", "ref: refs/heads/" <> branch <> "\n")
  Nil
}

/// The plain package under build/test-config/: a gleam.toml and an empty
/// src. The root path comes back.
pub fn create_package(name: String) -> String {
  let root = fixture_root <> "/" <> name
  create_directory_if_missing(fixture_root)
  create_new_directory(root)
  save_file(root <> "/gleam.toml", "name = \"" <> name <> "\"\n")
  create_directory_if_missing(root <> "/src")
  root
}

/// The CLI's kitchen-sink package under build/test-cli-<name>, for the run
/// that `standards_sets.get_kitchen_sink_standards` sets up. mixed.gleam
/// offends twice, whole_file.gleam is the run exclude's target, and
/// named/pool.gleam is the rule exclude's.
pub fn create_config_package(name: String) -> String {
  let root = "build/test-cli-" <> name
  create_new_directory(root)
  save_file(root <> "/gleam.toml", "name = \"test-cli\"\n")
  create_directory_if_missing(root <> "/src")
  create_directory_if_missing(root <> "/src/named")
  save_file(
    root <> "/src/mixed.gleam",
    "pub fn mixed_open(text: String) -> Int {\n"
      <> "  case parse(text) {\n"
      <> "    Error(_) -> 0\n"
      <> "    Ok(value) -> case value {\n"
      <> "      1 -> 1\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "  }\n"
      <> "}\n",
  )
  save_file(
    root <> "/src/whole_file.gleam",
    "pub fn whole(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  save_file(
    root <> "/src/named/pool.gleam",
    "pub fn pool_open(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  root
}

/// The warning-only package for the warn_fails exit-code tests: the only
/// problem of src/warn.gleam is one of NoModulePrefix, which
/// `standards_sets.get_warning_standards` makes a warning.
pub fn create_warn_package(name: String) -> String {
  let root = "build/test-cli-warnfails-" <> name
  create_new_directory(root)
  save_file(root <> "/gleam.toml", "name = \"warnfails\"\n")
  create_directory_if_missing(root <> "/src")
  save_file(
    root <> "/src/warn.gleam",
    "pub fn warn_open(x: Int) -> Int {\n  x\n}\n",
  )
  root
}

/// A package under build/test-cli-<name> with the given source files, each a path under the root and its content. The root
/// comes back.
pub fn create_package_with(
  name: String,
  files: List(#(String, String)),
) -> String {
  let root = "build/test-cli-" <> name
  create_new_directory(root)
  save_file(root <> "/gleam.toml", "name = \"" <> name <> "\"\n")
  save_files(root, files)
  root
}

/// A package with a pin from its own repository in both dependency tables.
pub fn create_pin_project(name: String) -> String {
  let root =
    create_package_with(name, [
      #("src/shop.gleam", "pub fn price() { 1 }\n"),
      #("pr.json", "{\"title\":\"driver\",\"body\":\"test\"}"),
    ])
  start_repository(root)
  let pin =
    " = { git = \"https://example.org/pkg.git\", ref = \""
    <> read_commit(root, "HEAD")
    <> "\" }\n"
  save_nested(
    root <> "/gleam.toml",
    "name = \"shop\"\n[dependencies]\ndriver"
      <> pin
      <> "[dev-dependencies]\nchecker"
      <> pin,
  )
  root
}

/// An empty package `shop` under build/test-init-<name>.
pub fn create_init_folder(name: String) -> String {
  let folder = "build/test-init-" <> name
  create_new_directory(folder)
  save_nested(folder <> "/gleam.toml", "name = \"shop\"\n")
  folder
}

/// A package `shop` whose manifest has the rule package `shop_standards`
/// with this source, in a folder beside it.
pub fn create_package_folder(name: String, source source: String) -> String {
  create_named_package_folder(name, name: "shop_standards", source: source)
}

/// A package `shop` whose manifest has the rule package `name` with this
/// source, in a folder beside it.
pub fn create_named_package_folder(
  folder_name: String,
  name name: String,
  source source: String,
) -> String {
  let folder = create_init_folder(folder_name)
  let source_folder = "build/test-init-" <> folder_name <> "-source"
  create_new_directory(source_folder)
  save_nested(source_folder <> "/src/" <> name <> ".gleam", source)
  save_nested(
    folder <> "/manifest.toml",
    create_manifest(
      name,
      source: "local",
      path: "../test-init-" <> folder_name <> "-source",
    ),
  )
  folder
}

/// A project `standards` in the folder standards of a new package.
pub fn create_standards_project(name: String) -> String {
  let package = create_init_folder(name)
  let folder = package <> "/standards"
  create_directory_if_missing(folder)
  save_nested(folder <> "/gleam.toml", "name = \"standards\"\n")
  folder
}

/// A project `standards` in a folder with a long name, in a new package.
pub fn create_long_standards_project() -> String {
  let package = create_init_folder("long-root")
  let folder =
    package
    <> "/the_standards_of_a_team_in_a_folder_with_a_name_that_goes_on_and_on"
  create_directory_if_missing(folder)
  save_nested(folder <> "/gleam.toml", "name = \"standards\"\n")
  folder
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
    run_comment_steps(
      full,
      "git init --quiet --initial-branch=main && git add --all && git commit --quiet --message 'feat(cart): start'",
    )
  save_executable(full <> "/.git/hooks/commit-msg", create_hook(full, hook))
  full
}

/// The text with `<copy>` in place of the path of each copy that `fix`
/// makes in the folder for temporary files, which has a new name in each
/// run.
pub fn mask_copy_folder(text: String) -> String {
  let assert Ok(copy) = from_string("/[^ ]*/dream_quality_fix_[0-9]+_[0-9]+")
  replace(each: copy, in: text, with: "<copy>")
}

/// A program that fails, for the tests of a world where a program does not
/// do its job. Saves in `folder` a stand-in for `program` that prints
/// `output` and exits with `exit_code` when its arguments start with
/// `failing`, and runs the real program for other arguments. Gives the
/// variables of a test BEAM: the PATH with the stand-in in front.
pub fn save_failing_program(
  folder: String,
  program program: String,
  failing failing: String,
  exit_code exit_code: Int,
  output output: String,
) -> List(#(String, String)) {
  let full = get_current_directory() <> "/" <> folder
  let path = full <> "/" <> program
  let assert Ok(Nil) = create_directory_all(full)
  let assert Ok(Nil) =
    write(
      path,
      "#!/bin/sh\ncase \"$*\" in\n  '"
        <> failing
        <> "'*) printf '%s' '"
        <> output
        <> "'; exit "
        <> to_string(exit_code)
        <> ";;\nesac\n"
        <> real_program_lines
        <> program
        <> " \"$@\"\n",
    )
  let assert Ok(Nil) = set_permissions_octal(path, 0o755)
  [#("PATH", full <> ":" <> get_test_path())]
}

/// A program that does more than its job, for the tests of a world that
/// changes while the tool runs. Saves in `folder` a stand-in for `program`
/// that runs the real program, then runs `script` in the same folder when
/// its arguments start with `acting`, and exits as the real program did.
/// Gives the variables of a test BEAM: the PATH with the stand-in in front.
pub fn save_acting_program(
  folder: String,
  program program: String,
  acting acting: String,
  script script: String,
) -> List(#(String, String)) {
  let full = get_current_directory() <> "/" <> folder
  let path = full <> "/" <> program
  let assert Ok(Nil) = create_directory_all(full)
  let assert Ok(Nil) =
    write(
      path,
      "#!/bin/sh\nhere=$(cd \"$(dirname \"$0\")\" && pwd)\nrest=$(printf '%s' \"$PATH\" | tr ':' '\\n' | grep -vx \"$here\" | paste -sd: -)\nPATH=$rest "
        <> program
        <> " \"$@\"\nstatus=$?\ncase \"$*\" in\n  '"
        <> acting
        <> "'*) "
        <> script
        <> ";;\nesac\nexit $status\n",
    )
  let assert Ok(Nil) = set_permissions_octal(path, 0o755)
  [#("PATH", full <> ":" <> get_test_path())]
}

/// Writes the package `shop` under build/test-fix/<name>, with the files of
/// `files` as #(path, text), and returns its root.
pub fn create_fix_package(
  name name: String,
  files files: List(#(String, String)),
) -> String {
  let root = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_new_directory(root)
  save_file(root <> "/gleam.toml", "name = \"shop\"\nversion = \"1.0.0\"\n")
  each(files, save_package_file(_, root))
  root
}

/// Writes the package `shop` in a new folder for temporary files, outside
/// any Git repository, and returns its root.
pub fn create_outside_package(files files: List(#(String, String))) -> String {
  let root = get_temporary_folder()
  create_directory_if_missing(root)
  save_file(root <> "/gleam.toml", "name = \"shop\"\nversion = \"1.0.0\"\n")
  each(files, save_package_file(_, root))
  root
}

/// Writes the packages `shop`, `money` and `coin` under
/// build/test-fix/<name>, and returns the root of shop. The text of
/// `shop_links` goes at the end of the gleam.toml of shop, and the text of
/// `money_links` at the end of the gleam.toml of money, to name path
/// dependencies. Then it builds shop, so manifest.toml of shop holds the
/// paths, as in a real package.
pub fn create_linked_package(
  name name: String,
  shop_links shop_links: String,
  money_links money_links: String,
  files files: List(#(String, String)),
) -> String {
  let folder = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_new_directory(folder)
  save_linked(folder <> "/coin", name: "coin", links: "", files: [
    #("src/coin.gleam", "pub fn get_coin() -> Int {\n  1\n}\n"),
  ])
  save_linked(folder <> "/money", name: "money", links: money_links, files: [
    #("src/money.gleam", "pub fn get_amount() -> Int {\n  1\n}\n"),
  ])
  save_linked(folder <> "/shop", name: "shop", links: shop_links, files:)
  let assert #(0, _) = run_program("gleam", ["build"], folder <> "/shop")
  folder <> "/shop"
}

/// Writes the package `shop` under build/test-fix/<name>/shop with a path
/// dependency on the package `dependency` in build/test-fix/<name>, as
/// `dependency = { path = "../dependency" }`. src/shop.gleam calls the
/// dependency, so the build needs it. Then it builds shop, and returns its
/// root.
pub fn create_named_link_package(
  name name: String,
  dependency dependency: String,
) -> String {
  let folder = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_new_directory(folder)
  save_linked(folder <> "/" <> dependency, name: dependency, links: "", files: [
    #(
      "src/" <> dependency <> ".gleam",
      "pub fn get_amount() -> Int {\n  1\n}\n",
    ),
  ])
  let links =
    "[dependencies]\n"
    <> dependency
    <> " = { path = \"../"
    <> dependency
    <> "\" }\n"
  save_linked(folder <> "/shop", name: "shop", links:, files: [
    #(
      "src/shop.gleam",
      "import "
        <> dependency
        <> "\n\npub fn get_total() -> Int {\n  "
        <> dependency
        <> ".get_amount()\n}\n",
    ),
  ])
  let assert #(0, _) = run_program("gleam", ["build"], folder <> "/shop")
  folder <> "/shop"
}

/// Writes a Git repository under build/test-fix/<name>/repository with the
/// package `money` in its folder packages/money, and one commit. Then it
/// writes the package `shop` under build/test-fix/<name>/shop, with `money`
/// as a Git dependency on that commit, and the files of `files`. It builds
/// shop, so manifest.toml holds the dependency, and returns the root of
/// shop. Git reads the repository from its folder, so nothing is
/// downloaded.
pub fn create_git_linked_package(
  name name: String,
  files files: List(#(String, String)),
) -> String {
  let folder = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_new_directory(folder)
  let repository = folder <> "/repository"
  save_linked(repository <> "/packages/money", name: "money", links: "", files: [
    #("src/money.gleam", "pub fn get_amount() -> Int {\n  1\n}\n"),
  ])
  commit_package(repository)
  let assert #(0, commit) =
    run_program("git", ["rev-parse", "HEAD"], repository)
  let links =
    "[dependencies]\nmoney = { git = \""
    <> get_current_directory()
    <> "/"
    <> repository
    <> "\", ref = \""
    <> trim(commit)
    <> "\", path = \"packages/money\" }\n"
  save_linked(folder <> "/shop", name: "shop", links:, files:)
  let assert #(0, _) = run_program("gleam", ["build"], folder <> "/shop")
  folder <> "/shop"
}

/// Makes the package a Git repository on the branch main, with one commit
/// of all its files and the message `Start`.
pub fn commit_package(root: String) -> Nil {
  start_empty_repository(root, branch: "main")
  run_git(root, ["add", "--all"])
  run_git(root, ["commit", "--quiet", "--message", "Start"])
}

/// The locked tree: the manifest sits in the tree's parent, so the tree
/// resolves to the default config and both rules run. locked/ is unreadable,
/// deeplink.gleam symlinks into it, and the files beside them still offend.
pub fn create_locked_tree() -> String {
  let scratch_folder = "build/locked-tree/inner-tree"
  create_new_directory("build/locked-tree")
  create_package_toml("build/locked-tree", name: "locked_tree")
  create_directory_if_missing(scratch_folder)
  save_file(
    scratch_folder <> "/a.gleam",
    "pub fn sub_a(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  save_file(
    scratch_folder <> "/b.gleam",
    "pub fn sub_b(result: Result(Int, String)) -> Int {\n"
      <> "  case load(result) {\n"
      <> "    Error(_) -> 0\n"
      <> "    Ok(value) -> value\n"
      <> "  }\n"
      <> "}\n",
  )
  create_directory_if_missing(scratch_folder <> "/locked")
  save_file(
    scratch_folder <> "/locked/inner.gleam",
    "pub fn inner() -> Int {\n  1\n}\n",
  )
  let assert Ok(Nil) =
    create_symlink(
      to: "locked/inner.gleam",
      from: scratch_folder <> "/deeplink.gleam",
    )
  set_no_permissions(scratch_folder <> "/locked")
  scratch_folder
}

/// The package with a readable but not traversable directory: its src/
/// entry asks whether the directory is a package root, that stat fails,
/// and the entry is walked as a folder like any other, which then fails
/// its own stat.
pub fn create_pkgmix() -> String {
  let scratch_folder = "build/pkgmix"
  create_new_directory(scratch_folder)
  create_package_toml(scratch_folder, name: "pkgmix")
  create_directory_if_missing(scratch_folder <> "/locked444")
  create_directory_if_missing(scratch_folder <> "/locked444/src")
  save_file(
    scratch_folder <> "/locked444/src/y.gleam",
    "pub fn y(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  let assert Ok(Nil) =
    set_permissions_octal(scratch_folder <> "/locked444", 0o444)
  scratch_folder
}

/// The folder of all repositories of the hook tests. Spotlight on macOS
/// does not index a folder whose name ends in `.noindex`, so it does not
/// read the many files that each test writes.
/// The end of a stand-in: it takes its own folder out of the PATH and runs
/// the real program of the name that follows.
const real_program_lines =
  "here=$(cd \"$(dirname \"$0\")\" && pwd)
rest=$(printf '%s' \"$PATH\" | tr ':' '\\n' | grep -vx \"$here\" | paste -sd: -)
PATH=$rest exec "

const hook_folder = "build/hooks.noindex"

/// The folder of the template repository.
const template = "build/hooks.noindex/test-hook-template"

/// Makes the template repository. Each test of the hooks copies it.
pub fn create_hook_template() -> Result(Nil, String) {
  // A run that stopped before its last step can leave the folders of its
  // tests, such as a remote, and Git then pushes to an old remote. So the
  // folders of an earlier run go first, one time.
  let assert #(0, _) = run_steps(".", "rm -rf " <> hook_folder)
  let assert Ok(Nil) = copy_directory("src", template <> "/dev")
  let assert Ok(Nil) = create_directory_all(template <> "/src/shop")
  let dependencies = create_template_dependencies()
  each(dependencies.copied, copy_dependency_source)
  save_file(template <> "/gleam.toml", dependencies.gleam_toml)
  save_file(template <> "/manifest.toml", dependencies.manifest)
  save_file(template <> "/dev/our_standards.gleam", shop_standards)
  save_file(template <> "/STANDARDS.md", shop_document)
  save_file(template <> "/.gitignore", "build\n")
  case run_steps(template, template_steps) {
    #(0, _) -> Ok(Nil)
    #(_, output) -> Error("the template of the hook tests: " <> output)
  }
}

/// Deletes the repositories of the hook tests, after the last test. The
/// shell deletes them, because a delete file by file from Erlang takes
/// longer than the time of a hook of the tests.
pub fn delete_hook_repositories() -> Result(Nil, String) {
  case run_steps(".", "rm -rf " <> hook_folder) {
    #(0, _) -> Ok(Nil)
    #(_, output) -> Error("the repositories of the hook tests: " <> output)
  }
}

/// Copies the template repository to `build/hooks.noindex/test-hook-<name>`,
/// and gives its folder. The folder must not be there. On APFS the copy
/// shares the blocks of the template.
pub fn create_hooked_repository(name: String) -> String {
  let root = hook_folder <> "/test-hook-" <> name
  require_new_folder(root)
  let assert #(0, _) = run_steps(".", "copy " <> template <> " " <> root)
  let assert #(0, _) = run_steps(root, place_steps)
  get_current_directory() <> "/" <> root
}

/// The shell function `copy`, which copies a folder. On APFS, `cp -c`
/// makes a copy that shares the blocks of the first. Where `cp` has no
/// `-c`, a plain copy runs, with no part of the first try left over.
const copy_function =
  "copy() { cp -Rc \"$1\" \"$2\" 2> /dev/null || { rm -rf \"$2\" && cp -R \"$1\" \"$2\"; }; }"

/// Writes the path of the private folder of a copy into the folder.
const place_steps =
  "printf '%s\\n' \"$(git rev-parse --absolute-git-dir)/dream_quality/%2F\" > .git/dream_quality/%2F/place"

/// Runs `steps` with `sh` in `root`, with the Git settings of the tests
/// and the shell functions of `prelude`. Gives the exit code, and the
/// output with the errors.
pub fn run_steps(root: String, steps: String) -> #(Int, String) {
  run_program(
    "sh",
    arguments: [
      "-c",
      join(
        [
          prelude,
          "tool_root='" <> get_current_directory() <> "'",
          copy_function,
          steps,
        ],
        "\n",
      ),
    ],
    folder: root,
  )
}

/// A folder for the PATH of the run with links to only the programs that
/// it needs: `dirname` for the script `erl`, and `mkdir` for a stand-in
/// `gleam`. So no `gleam` and no `git` of the machine is on it, wherever
/// they are.
pub fn create_program_folder(root: String) -> String {
  let folder = get_current_directory() <> "/" <> root <> "-bin"
  create_empty_directory(folder)
  link_program(folder, "dirname")
  link_program(folder, "mkdir")
  folder
}

/// A folder whose `build/packages` holds the downloaded packages of
/// `files`, as #(path under build/packages, text), for a test kit that runs
/// in that folder. Returns the full path of the folder.
pub fn create_downloaded_packages(
  name: String,
  files files: List(#(String, String)),
) -> String {
  let root = "build/test-types-downloaded-" <> name
  create_project_folder(root)
  each(files, save_downloaded_file(_, root))
  get_current_directory() <> "/" <> root
}

/// Makes the folder of a new project, with `require_new_folder` first.
fn create_new_directory(path: String) -> Nil {
  require_new_folder(path)
  create_directory_if_missing(path)
}

/// Fails when the folder of a new project is there. The run deleted the
/// folders of an earlier run, so a folder that is there belongs to another
/// test with the same name.
fn require_new_folder(path: String) -> Nil {
  case is_directory(path) {
    Ok(False) -> Nil
    Ok(True) ->
      panic as {
        "the folder " <> path <> " is there already: two tests use its name"
      }
    Error(reason) ->
      panic as { "the folder " <> path <> ": " <> describe_error(reason) }
  }
}

fn save_files(root: String, files: List(#(String, String))) -> Nil {
  case files {
    [] -> Nil
    [#(path, content), ..rest] -> {
      let assert Ok(Nil) =
        create_directory_all(get_parent_directory(root <> "/" <> path))
      save_file(root <> "/" <> path, content)
      save_files(root, rest)
    }
  }
}

fn get_parent_directory(path: String) -> String {
  let segments = split(path, "/")
  join(take(segments, length(segments) - 1), "/")
}

fn save_linked(
  root: String,
  name name: String,
  links links: String,
  files files: List(#(String, String)),
) -> Nil {
  let toml = "name = \"" <> name <> "\"\nversion = \"1.0.0\"\n\n" <> links
  each([#("gleam.toml", toml), ..files], save_package_file(_, root))
}

fn save_package_file(file: #(String, String), root: String) -> Nil {
  let path = root <> "/" <> file.0
  let folder =
    split(path, "/")
    |> reverse
    |> drop(1)
    |> reverse
    |> join("/")
  create_directory_if_missing(folder)
  save_file(path, file.1)
}

@external(erlang, "dream_quality_fix", "get_temporary_folder")
fn get_temporary_folder() -> String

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

/// The line of the PATH of the hook, and the number of shells that it
/// starts through.
fn get_hook_start(root: String, hook: Hook) -> #(String, Int) {
  case hook {
    Direct -> #("", 0)
    ThroughShells(count:) -> #("", count)
    LoggedPs -> #("PATH=\"" <> root <> "/bin/logged:$PATH\"; export PATH\n", 0)
    OtherPs -> #("PATH=\"" <> root <> "/bin/other:$PATH\"; export PATH\n", 0)
  }
}

fn create_hook(root: String, hook: Hook) -> String {
  let #(path, shells) = get_hook_start(root, hook)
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

/// Reads the dependencies of the root package and its manifest, and makes
/// the files of the template from them.
fn create_template_dependencies() -> TemplateDependencies {
  let assert Ok(root_text) = read("gleam.toml")
  let assert Ok(root) = parse(root_text)
  let assert Ok(dependencies) = get_table(root, ["dependencies"])
  let from_hex = filter_map(dict.to_list(dependencies), get_hex_range)
  let copied_names = filter_map(dict.to_list(dependencies), get_other_name)
  let assert Ok(manifest_text) = read("manifest.toml")
  let assert Ok(manifest) = parse(manifest_text)
  let assert Ok(packages) = get_array(manifest, ["packages"])
  let requirements = from_list(filter_map(packages, get_requirements))
  let names = map(from_hex, get_first)
  let needed = add_needed(names, requirements:, needed: new())
  // The source of a copied dependency builds only with its own
  // dependencies, so each one must be in the template already.
  let assert [] =
    copied_names
    |> flat_map(get_package_requirements(_, requirements))
    |> filter(is_missing(_, needed))
  TemplateDependencies(
    gleam_toml: "name = \"shop\"\nversion = \"1.0.0\"\n\n[dependencies]\n"
      <> join(map(from_hex, create_dependency_line), "\n")
      <> "\n",
    manifest: create_template_manifest(manifest_text, needed:, names:),
    copied: copied_names,
  )
}

/// The name and the range of versions of a dependency from Hex, whose
/// value is a range, and not a table with `git` or `path`.
fn get_hex_range(
  dependency: #(String, Toml),
) -> Result(#(String, String), Nil) {
  case dependency.1 {
    tom.String(range) -> Ok(#(dependency.0, range))
    _ -> Error(Nil)
  }
}

/// The name of a dependency from Git or a path.
fn get_other_name(dependency: #(String, Toml)) -> Result(String, Nil) {
  case dependency.1 {
    tom.String(_) -> Error(Nil)
    _ -> Ok(dependency.0)
  }
}

/// The first part of a pair.
fn get_first(pair: #(String, String)) -> String {
  pair.0
}

/// The line of `gleam.toml` for a dependency from Hex.
fn create_dependency_line(dependency: #(String, String)) -> String {
  dependency.0 <> " = \"" <> dependency.1 <> "\""
}

/// The name of a package of the manifest, with the names of the packages
/// that it needs.
fn get_requirements(package: Toml) -> Result(#(String, List(String)), Nil) {
  case package {
    InlineTable(fields) -> get_table_requirements(fields)
    _ -> Error(Nil)
  }
}

/// The name and the requirements of one table of the manifest.
fn get_table_requirements(
  fields: Dict(String, Toml),
) -> Result(#(String, List(String)), Nil) {
  use name <- try(replace_error(get_string(fields, ["name"]), Nil))
  use needs <- result.map(replace_error(
    get_array(fields, ["requirements"]),
    Nil,
  ))
  #(name, filter_map(needs, get_text))
}

/// The text of a TOML string.
fn get_text(value: Toml) -> Result(String, Nil) {
  case value {
    tom.String(text) -> Ok(text)
    _ -> Error(Nil)
  }
}

/// Adds each package in `names`, and each package that it needs, to
/// `needed`.
fn add_needed(
  names: List(String),
  requirements requirements: Dict(String, List(String)),
  needed needed: Set(String),
) -> Set(String) {
  case names {
    [] -> needed
    [name, ..rest] -> add_needed_name(name, rest:, requirements:, needed:)
  }
}

/// Adds one package and the packages that it needs, then the rest.
fn add_needed_name(
  name: String,
  rest rest: List(String),
  requirements requirements: Dict(String, List(String)),
  needed needed: Set(String),
) -> Set(String) {
  case contains(needed, name) {
    True -> add_needed(rest, requirements:, needed:)
    False ->
      add_needed(
        append(get_package_requirements(name, requirements), rest),
        requirements:,
        needed: insert(needed, name),
      )
  }
}

/// The packages that one package of the manifest needs.
fn get_package_requirements(
  name: String,
  requirements: Dict(String, List(String)),
) -> List(String) {
  unwrap(get(requirements, name), [])
}

/// Whether a package is not in `needed`.
fn is_missing(name: String, needed: Set(String)) -> Bool {
  !contains(needed, name)
}

/// The manifest of the template: the lines of the root manifest for each
/// needed package, and the requirements of the dependencies from Hex.
fn create_template_manifest(
  manifest: String,
  needed needed: Set(String),
  names names: List(String),
) -> String {
  let lines = split(manifest, "\n")
  "packages = [\n"
  <> join(filter(lines, is_needed_package(_, set.to_list(needed))), "\n")
  <> "\n]\n\n[requirements]\n"
  <> join(filter(lines, is_requirement_of(_, names)), "\n")
  <> "\n"
}

/// Whether a line of the manifest is the table of a needed package.
fn is_needed_package(line: String, needed: List(String)) -> Bool {
  any(needed, is_package_line(line, _))
}

/// Whether a line of the manifest is the table of the package `name`.
fn is_package_line(line: String, name: String) -> Bool {
  starts_with(trim(line), "{ name = \"" <> name <> "\",")
}

/// Whether a line of the manifest is the requirement of one of `names`.
fn is_requirement_of(line: String, names: List(String)) -> Bool {
  any(names, is_requirement_line(line, _))
}

/// Whether a line of the manifest is the requirement of `name`.
fn is_requirement_line(line: String, name: String) -> Bool {
  starts_with(line, name <> " = {")
}

/// Copies the source of a dependency of the root, from the download of the
/// root package, into `dev/` of the template.
fn copy_dependency_source(name: String) -> Nil {
  let assert Ok(Nil) =
    copy_directory("build/packages/" <> name <> "/src", template <> "/dev")
  Nil
}

const shop_standards =
  "import dream_quality.{
  type Message, type MessageFinding, type Settings, Commit, OnMessages,
  create_message_finding, create_rule,
}
import dream_quality/command.{run_command_line}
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
  |> run_command_line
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

@external(erlang, "stand_in_ps_ffi", "get_path")
fn get_test_path() -> String

fn link_program(folder: String, name: String) -> Nil {
  let assert Ok(target) =
    find(["/bin/" <> name, "/usr/bin/" <> name], is_program)
  let assert Ok(Nil) = create_symlink(target, folder <> "/" <> name)
  Nil
}

fn is_program(path: String) -> Bool {
  is_file(path) == Ok(True)
}

fn save_downloaded_file(file: #(String, String), root: String) -> Nil {
  save_nested(root <> "/build/packages/" <> file.0, file.1)
}
