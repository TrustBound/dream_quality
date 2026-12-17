//// `hook install` and `hook remove`: the Git hooks of the standards. A
//// person runs `hook install`, and nothing else does. It writes four
//// scripts in the Git folder, in `dream_quality-hooks`, and a small hook
//// for each that runs its script. It never changes a hook that is there
//// already, and never changes a setting of Git: then it shows the one line
//// to add. `hook remove` deletes only the files that are exactly as
//// `hook install` writes them.

import gleam/list.{all, any, append, filter_map, find, map, try_each}
import gleam/option.{type Option, None, Some, from_result}
import gleam/result.{map_error, replace_error, try, unwrap}
import gleam/string.{
  contains, drop_end, drop_start, join, length, replace, split, starts_with,
  to_graphemes,
}
import simplifile.{
  type FileError, Enoent, create_directory_all, delete, describe_error, is_file,
  read, read_directory, set_permissions_octal, write,
}

/// What a command of the hooks prints, and its exit code.
pub type HookAnswer {
  /// The exit code is 0 when the command did its work, and 2 when it wrote
  /// nothing because of a wrong argument or no Git repository.
  HookAnswer(exit_code: Int, output: String)
}

/// Where the hooks of a package go.
type HookPlace {
  HookPlace(
    /// The top folder of the work tree.
    top: String,
    /// The folder of the hooks that Git runs.
    hooks: String,
    /// The folder of the scripts, in the common Git folder.
    scripts: String,
    /// The folder of the package in the repository: empty for the root,
    /// else it ends with `/`.
    package: String,
    /// The value of `core.hooksPath`, when it is set.
    shared: Option(String),
  )
}

/// Runs the words after `hook` for the package in `root`: `install`, with
/// `--module=<name>` when the module of the standards is not
/// `our_standards`, or `remove`.
pub fn run_hook_command(words: List(String), root: String) -> HookAnswer {
  case words {
    ["install"] -> install_hooks(root, module: "our_standards")
    ["install", "--module=" <> module] -> install_hooks(root, module:)
    ["remove"] -> remove_hooks(root)
    _ -> HookAnswer(exit_code: 2, output: hook_usage)
  }
}

const hook_usage =
  "hook takes install or remove. install takes --module=<name> when the module of the standards is not our_standards, such as --module=tools/standards"

/// The names of the hooks, in the order of the output.
const hook_names = ["pre-commit", "post-commit", "commit-msg", "pre-push"]

fn install_hooks(root: String, module module: String) -> HookAnswer {
  case prepare_install(root, module) {
    Ok(place) -> write_hooks(place, module:)
    Error(message) -> HookAnswer(exit_code: 2, output: message)
  }
}

fn prepare_install(root: String, module: String) -> Result(HookPlace, String) {
  use Nil <- try(check_module_name(module))
  use Nil <- try(check_module_file(root, module))
  find_hook_place(root, "hook install")
}

/// A module name goes into a shell script, so only the letters of a Gleam
/// module are allowed: parts of `a` to `z`, `0` to `9` and `_`, which
/// start with a letter, between `/`.
fn check_module_name(module: String) -> Result(Nil, String) {
  case all(split(module, "/"), is_module_part) {
    True -> Ok(Nil)
    False ->
      Error(
        "--module="
        <> module
        <> " is not the name of a Gleam module, such as our_standards or tools/standards",
      )
  }
}

fn is_module_part(part: String) -> Bool {
  case to_graphemes(part) {
    [first, ..rest] -> is_lower(first) && all(rest, is_module_letter)
    [] -> False
  }
}

fn is_module_letter(letter: String) -> Bool {
  contains("abcdefghijklmnopqrstuvwxyz0123456789_", letter)
}

fn is_lower(letter: String) -> Bool {
  contains("abcdefghijklmnopqrstuvwxyz", letter)
}

fn check_module_file(root: String, module: String) -> Result(Nil, String) {
  let files = ["dev/" <> module <> ".gleam", "src/" <> module <> ".gleam"]
  case any(files, is_package_file(_, root)) {
    True -> Ok(Nil)
    False ->
      Error(
        "hook install found no dev/"
        <> module
        <> ".gleam and no src/"
        <> module
        <> ".gleam, so it wrote nothing. For a module with another name, run: gleam run -m <module> -- hook install --module=<module>",
      )
  }
}

fn is_package_file(path: String, root: String) -> Bool {
  is_file(root <> "/" <> path) == Ok(True)
}

fn find_hook_place(root: String, who: String) -> Result(HookPlace, String) {
  use top <- try(run_git(
    root,
    arguments: ["rev-parse", "--show-toplevel"],
    who:,
  ))
  use package <- try(run_git(
    root,
    arguments: ["rev-parse", "--show-prefix"],
    who:,
  ))
  use common <- try(run_git(
    root,
    arguments: ["rev-parse", "--path-format=absolute", "--git-common-dir"],
    who:,
  ))
  use hooks <- try(run_git(
    root,
    arguments: ["rev-parse", "--path-format=absolute", "--git-path", "hooks"],
    who:,
  ))
  Ok(HookPlace(
    top:,
    hooks:,
    scripts: common <> "/dream_quality-hooks",
    package:,
    shared: run_git(
      root,
      arguments: ["config", "--get", "core.hooksPath"],
      who:,
    )
      |> from_result,
  ))
}

/// The output of a Git command without its last line end.
fn run_git(
  root: String,
  arguments arguments: List(String),
  who who: String,
) -> Result(String, String) {
  case run_program("git", arguments:, folder: root) {
    #(0, output) -> Ok(drop_line_end(output))
    #(_status, output) ->
      Error(who <> " works in a Git repository. Git says: " <> output)
  }
}

/// Git ends each answer of `rev-parse` and `config --get` with a line end.
fn drop_line_end(output: String) -> String {
  drop_end(output, 1)
}

fn write_hooks(place: HookPlace, module module: String) -> HookAnswer {
  case write_scripts(place, module) {
    Ok(Nil) ->
      HookAnswer(
        exit_code: 0,
        output: [format_install_intro(place, module), ..get_hook_lines(place)]
          |> append_line(format_scripts_line(place))
          |> join("\n"),
      )
    Error(message) -> HookAnswer(exit_code: 2, output: message)
  }
}

fn append_line(lines: List(String), line: String) -> List(String) {
  append(lines, [line])
}

fn format_install_intro(place: HookPlace, module: String) -> String {
  "hook install wrote the hooks of the module "
  <> module
  <> ", for the package "
  <> format_package(place.package)
  <> "."
}

fn format_package(package: String) -> String {
  case package {
    "" -> "at the root of the repository"
    _ -> "in " <> drop_end(package, 1)
  }
}

fn format_scripts_line(place: HookPlace) -> String {
  "The scripts are in "
  <> get_shown_path(place.scripts, place)
  <> ". hook remove deletes them."
}

/// A path in the repository from its top folder, else the full path.
fn get_shown_path(path: String, place: HookPlace) -> String {
  case starts_with(path, place.top <> "/") {
    True -> drop_start(path, length(place.top) + 1)
    False -> path
  }
}

fn write_scripts(place: HookPlace, module: String) -> Result(Nil, String) {
  use Nil <- try(
    create_directory_all(place.scripts)
    |> map_error(create_file_message(_, place.scripts)),
  )
  try_each(hook_names, write_script(_, place:, module:))
}

fn write_script(
  name: String,
  place place: HookPlace,
  module module: String,
) -> Result(Nil, String) {
  let path = place.scripts <> "/" <> name
  write_program(path, create_script(name, module:, package: place.package))
}

fn write_program(path: String, text: String) -> Result(Nil, String) {
  use Nil <- try(write(path, text) |> map_error(create_file_message(_, path)))
  set_permissions_octal(path, 0o755)
  |> map_error(create_file_message(_, path))
}

fn create_file_message(error: FileError, path: String) -> String {
  "hook install cannot write " <> path <> ": " <> describe_error(error)
}

/// With `core.hooksPath`, other people can share the folder of the hooks,
/// so the command writes nothing there and shows the lines to add.
fn get_hook_lines(place: HookPlace) -> List(String) {
  case place.shared {
    Some(folder) -> [format_shared_lines(folder)]
    None -> map(hook_names, write_hook(_, place))
  }
}

fn format_shared_lines(folder: String) -> String {
  "core.hooksPath is "
  <> folder
  <> ". Other people can share that folder, so hook install wrote nothing there. Add each line at the end of the hook of its name, so that it runs after the other checks:\n"
  <> join(map(hook_names, format_named_line), "\n")
}

fn format_named_line(name: String) -> String {
  name <> ": " <> create_hook_line(name)
}

fn write_hook(name: String, place: HookPlace) -> String {
  let path = place.hooks <> "/" <> name
  let shown = get_shown_path(path, place)
  case read(path) {
    Ok(text) -> describe_hook(text, name:, shown:)
    Error(error) -> write_missing_hook(error, name:, path:, shown:)
  }
}

/// Writes the hook when there is none. Another error of the read is told.
fn write_missing_hook(
  error: FileError,
  name name: String,
  path path: String,
  shown shown: String,
) -> String {
  case error {
    Enoent -> write_new_hook(name, path:, shown:)
    _ -> create_file_message(error, shown)
  }
}

fn write_new_hook(
  name: String,
  path path: String,
  shown shown: String,
) -> String {
  case create_hook_file(name, path) {
    Ok(Nil) -> "Wrote " <> shown
    Error(message) -> message
  }
}

fn create_hook_file(name: String, path: String) -> Result(Nil, String) {
  let folder = drop_end(path, length(name) + 1)
  use Nil <- try(
    create_directory_all(folder) |> map_error(create_file_message(_, folder)),
  )
  write_program(path, create_hook(name))
}

/// A hook that runs the script, or that has its line, needs nothing.
fn describe_hook(
  text: String,
  name name: String,
  shown shown: String,
) -> String {
  case contains(text, create_hook_line(name)) {
    True -> shown <> " runs the script already."
    False ->
      shown
      <> " is there already, and hook install did not change it. Add this line at its end, so that it runs after the other checks:\n"
      <> create_hook_line(name)
  }
}

/// The small hook that Git runs: it runs the script of its name, when the
/// script is there.
fn create_hook(name: String) -> String {
  "#!/bin/sh\n# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.\n"
  <> create_hook_line(name)
  <> "\n"
}

/// The one line that runs the script of the hook `name`.
fn create_hook_line(name: String) -> String {
  "dream_quality_hook=\"$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/"
  <> name
  <> "\"; [ ! -x \"$dream_quality_hook\" ] || \"$dream_quality_hook\" \"$@\" || exit 1"
}

/// The script of the hook `name`, for `module` and the package in the
/// folder `package` of the repository.
fn create_script(
  name: String,
  module module: String,
  package package: String,
) -> String {
  get_template(name)
  |> replace("@MODULE@", module)
  |> replace("@PACKAGE@", quote_shell(package))
}

fn get_template(name: String) -> String {
  case name {
    "pre-commit" -> pre_commit_script
    "post-commit" -> post_commit_script
    "commit-msg" -> commit_message_script
    _ -> pre_push_script
  }
}

/// A text in single quotes for the shell, where each `'` is `'\''`.
fn quote_shell(text: String) -> String {
  "'" <> replace(text, "'", "'\\''") <> "'"
}

/// The text of `quote_shell`. A text that it did not write gives another
/// file than the tool writes, so `hook remove` keeps that file.
fn unquote_shell(text: String) -> String {
  case text {
    "'" <> quoted -> quoted |> drop_end(1) |> replace("'\\''", "'")
    _ -> text
  }
}

fn remove_hooks(root: String) -> HookAnswer {
  case find_hook_place(root, "hook remove") {
    Ok(place) ->
      HookAnswer(exit_code: 0, output: format_removed(delete_hooks(place)))
    Error(message) -> HookAnswer(exit_code: 2, output: message)
  }
}

fn format_removed(lines: List(String)) -> String {
  case lines {
    [] -> "hook remove found no file of hook install."
    _ -> join(lines, "\n")
  }
}

fn delete_hooks(place: HookPlace) -> List(String) {
  let hooks = filter_map(hook_names, delete_hook(_, place))
  let scripts = filter_map(hook_names, delete_script(_, place))
  let _deleted = delete_empty_folder(place.scripts)
  append(hooks, scripts)
}

fn delete_hook(name: String, place: HookPlace) -> Result(String, Nil) {
  let path = place.hooks <> "/" <> name
  read(path)
  |> replace_error(Nil)
  |> result.map(delete_exact(
    _,
    path:,
    expected: create_hook(name),
    shown: get_shown_path(path, place),
  ))
}

/// A script is deleted when it is exactly the script that `hook install`
/// writes for the module and the package that it names.
fn delete_script(name: String, place: HookPlace) -> Result(String, Nil) {
  let path = place.scripts <> "/" <> name
  read(path)
  |> replace_error(Nil)
  |> result.map(delete_named_script(_, name:, path:, place:))
}

fn delete_named_script(
  text: String,
  name name: String,
  path path: String,
  place place: HookPlace,
) -> String {
  delete_exact(
    text,
    path:,
    expected: create_script(
      name,
      module: get_value(text, "module="),
      package: unquote_shell(get_value(text, "package=")),
    ),
    shown: get_shown_path(path, place),
  )
}

/// The rest of the first line of `text` that starts with `key`.
fn get_value(text: String, key: String) -> String {
  split(text, "\n")
  |> find(starts_with(_, key))
  |> result.map(drop_start(_, length(key)))
  |> unwrap("")
}

fn delete_exact(
  text: String,
  path path: String,
  expected expected: String,
  shown shown: String,
) -> String {
  case text == expected {
    True -> format_deleted(delete(path), shown)
    False ->
      "Kept "
      <> shown
      <> ", because it is not the file that hook install writes."
  }
}

fn format_deleted(deleted: Result(Nil, FileError), shown: String) -> String {
  case deleted {
    Ok(Nil) -> "Deleted " <> shown
    Error(error) ->
      "hook remove cannot delete " <> shown <> ": " <> describe_error(error)
  }
}

fn delete_empty_folder(folder: String) -> Result(Nil, FileError) {
  read_directory(folder) |> try(delete_when_empty(_, folder))
}

fn delete_when_empty(
  entries: List(String),
  folder: String,
) -> Result(Nil, FileError) {
  case entries {
    [] -> delete(folder)
    _ -> Ok(Nil)
  }
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

/// The `pre-commit` script: it checks the staged files in the private folder,
/// and puts the files that the tool changed in the commit.
const pre_commit_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# It checks the staged files in a private copy, and not the files on disk.
module=@MODULE@
package=@PACKAGE@

say() { printf 'dream_quality: %s\\n' \"$*\" >&2; }
skip() { say \"$*. Git goes on without the check, and CI checks it.\"; exit 0; }

git_dir=$(git rev-parse --absolute-git-dir) || skip \"this is not a Git repository\"
room=\"$git_dir/dream_quality\"
command -v gleam > /dev/null || skip \"the command gleam is missing\"
word=
case $1 in
  push) tree=$2; word=check ;;
  *) tree=$(git write-tree) || skip \"Git cannot read the staged files\" ;;
esac

# Copies the content to the private folder, and runs the tool there. It is
# true only when the tool saved a result, so a crash is never an answer.
ask() {
  why=\"Git cannot copy the staged files\"
  mkdir -p \"$room/tree\" && rm -f \"$room/result\" \"$room/updated\" || return 1
  printf '%s\\n' \"$room\" > \"$room/place\" || return 1
  GIT_INDEX_FILE=\"$room/index\" git --git-dir=\"$git_dir\" --work-tree=\"$room/tree\" \\
    read-tree --reset -u \"$tree\" > \"$room/report.txt\" 2>&1 || return 1
  (
    # A program of this hook must not find the repository through the variables of Git.
    unset $(git rev-parse --local-env-vars)
    cd \"$room/tree/$package\" || exit 3
    gleam build > \"$room/build.txt\" 2>&1 || exit 3
    exec gleam run --no-print-progress -m \"$module\" -- $word \\
      --git-dir=\"$git_dir\" --package-path=\"$package\" --save-result=\"$room/result\"
  ) > \"$room/report.txt\" 2>&1
  code=$?
  why=\"the tool saved no result\"
  [ $code = 3 ] && why=\"the staged code does not build: $(sed -n '/^error/{p;q;}' \"$room/build.txt\")\"
  [ -f \"$room/result\" ]
}

# A build holds the full path of its folder, so a moved or copied
# repository starts with an empty private folder.
[ \"$(cat \"$room/place\" 2> /dev/null)\" = \"$room\" ] || rm -rf \"$room\"
if ! ask; then
  # The private folder can be broken when the code is correct.
  rm -rf \"$room\"
  ask || { cat \"$room/report.txt\" >&2 2> /dev/null; skip \"$why\"; }
fi
if [ \"$1\" = push ]; then
  [ $code = 0 ] || { cat \"$room/report.txt\" >&2; say \"CI will fail for this push. Run \\\"gleam run -m $module\\\", and commit the files.\"; }
  grep -qx 'checklist pull-request' \"$room/result\" && say \"if this branch has a pull request, look at its checklist again: this push can touch an item.\"
  exit 0
fi
[ $code = 0 ] || { cat \"$room/report.txt\" >&2; say \"the commit stops. The report is about the staged files.\"; exit 1; }
grep '^Before this branch' \"$room/report.txt\" >&2

# Puts the files that the tool changed, added or deleted in this commit.
in_room() { GIT_INDEX_FILE=\"$room/index\" git --git-dir=\"$git_dir\" --work-tree=\"$room/tree\" \"$@\"; }
while IFS= read -r line; do
  case $line in
    \"file \"*)
      path=\"$package${line#file }\"
      [ -e \"$room/tree/$path\" ] || in_room ls-files --error-unmatch -- \":(top,literal)$path\" > /dev/null 2>&1 || continue
      in_room add -A -- \":(top,literal)$path\" || exit 1 ;;
  esac
done < \"$room/result\"
top=$(git rev-parse --show-toplevel) || exit 1
in_room diff-index --cached --name-only -z --no-renames \"$tree\" > \"$room/changed\" || exit 1
export room tree top git_dir
# The file on disk gets the new text too, but only when it has no changes of its own.
xargs -0 sh -c '
for path do
  old=$(git rev-parse -q --verify \"$tree:$path\") || old=none
  new=$(GIT_INDEX_FILE=\"$room/index\" git --git-dir=\"$git_dir\" rev-parse -q --verify \":$path\") || new=none
  on_disk=$(git hash-object --path=\"$path\" -- \"$top/$path\" 2> /dev/null) || on_disk=none
  if [ \"$new\" = none ]; then
    git update-index --force-remove -- \"$path\" || exit 1
  else
    git update-index --add --cacheinfo \"100644,$new,$path\" || exit 1
  fi
  if [ \"$on_disk\" = \"$old\" ]; then
    if [ \"$new\" = none ]; then
      rm -f -- \"$top/$path\"
    else
      mkdir -p -- \"$(dirname -- \"$top/$path\")\" && cp -- \"$room/tree/$path\" \"$top/$path\" || exit 1
    fi
    printf \"dream_quality: updated %s in this commit\\n\" \"$path\" >&2
  else
    printf \"dream_quality: updated %s in this commit. Your file on disk has other changes, so it stays as it is\\n\" \"$path\" >&2
  fi
  printf \"%s %s %s\\0\" \"$old\" \"$new\" \"$path\" >> \"$room/updated\"
done' dream_quality < \"$room/changed\" || exit 1
exit 0
"

/// The `post-commit` script: after `git commit <path>`, the normal index
/// gets the files that the `pre-commit` script put in the commit.
const post_commit_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# \"git commit <path>\" commits from an index of its own, so the normal index
# gets the files that the pre-commit hook put in the commit.
room=\"$(git rev-parse --absolute-git-dir)/dream_quality\"
[ -f \"$room/updated\" ] || exit 0
xargs -0 sh -c '
for record do
  old=${record%% *}; rest=${record#* }; new=${rest%% *}; path=${rest#* }
  here=$(git rev-parse -q --verify \":$path\") || here=none
  [ \"$here\" = \"$old\" ] || continue
  there=$(git rev-parse -q --verify \"HEAD:$path\") || there=none
  [ \"$there\" = \"$new\" ] || continue
  if [ \"$new\" = none ]; then
    git update-index --force-remove -- \"$path\"
  else
    git update-index --add --cacheinfo \"100644,$new,$path\"
  fi
done' dream_quality < \"$room/updated\"
rm -f \"$room/updated\"
exit 0
"

/// The `pre-push` script: it checks the last commit of each push, and only
/// tells.
const pre_push_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# A rebase, a cherry-pick and a clean merge run no commit hook, so this hook
# checks the last commit of each push. It only tells, and never stops a push.
check=\"$(dirname -- \"$0\")/pre-commit\"
while read -r _ new _ _; do
  case $new in *[!0]*) \"$check\" push \"$new\" ;; esac
done
exit 0
"

/// The `commit-msg` script: it checks the message with the rules of the
/// staged files. When the run fails only for the checklist of the commit,
/// it asks the author on a terminal, and adds the line `Checklist: done`
/// for a yes.
const commit_message_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# It checks the message with the rules of the staged files, and asks for the
# checklist when the standards ask for it at each commit.
module=@MODULE@
package=@PACKAGE@

say() { printf 'dream_quality: %s\\n' \"$*\" >&2; }

git_dir=$(git rev-parse --absolute-git-dir) || exit 0
room=\"$git_dir/dream_quality\"
[ -f \"$room/result\" ] || { say \"the message was not checked, because the pre-commit hook saved no result. Git goes on, and CI checks it.\"; exit 0; }
case $1 in
  /*) message=$1 ;;
  *) message=\"$(pwd)/$1\" ;;
esac
rm -f \"$room/message-result\"
(
  unset $(git rev-parse --local-env-vars)
  cd \"$room/tree/$package\" || exit 3
  exec gleam run --no-print-progress -m \"$module\" -- message \"$message\" \\
    --git-dir=\"$git_dir\" --package-path=\"$package\" --save-result=\"$room/message-result\"
) > \"$room/message.txt\" 2>&1
code=$?
[ $code = 0 ] && exit 0
cat \"$room/message.txt\" >&2
if [ $code = 1 ] && grep -qx 'checklist commit' \"$room/message-result\" 2> /dev/null; then
  if ( : < /dev/tty ) 2> /dev/null; then
    printf 'Did you do these checks? [y/N] ' > /dev/tty
    read -r answer < /dev/tty
    case $answer in
      y|Y|yes|Yes)
        # The line goes above the scissors line of \"git commit -v\", because Git cuts the text below it.
        awk '!put && / ------------------------ >8 ------------------------$/ { print \"\"; print \"Checklist: done\"; put = 1 }
          { print }
          END { if (!put) { print \"\"; print \"Checklist: done\" } }' \"$message\" > \"$message.new\" &&
          mv -- \"$message.new\" \"$message\" && exit 0
        say \"the line Checklist: done could not be added to $message\"; exit 1 ;;
    esac
    say \"the commit stops. Do the checks, then commit again. Git keeps the message in $message\"
    exit 1
  fi
  say \"the commit stops. Do the checks, then commit again with the line Checklist: done in the message. Git keeps the message in $message\"
  exit 1
fi
[ $code = 1 ] && { say \"the commit stops for its message. Git keeps the message in $message\"; exit 1; }
say \"the message was not checked. Git goes on, and CI checks it.\"
exit 0
"
