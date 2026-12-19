//// `hook install` and `hook remove`: the Git hooks of the standards. A
//// person runs `hook install`, and nothing else does. It writes four
//// scripts for the package in the Git folder, in
//// `dream_quality-hooks/<package>`, a runner for each hook in
//// `dream_quality-hooks`, which runs the script of each package, and a
//// small hook for each that runs its runner. Each package of a repository
//// keeps its scripts. It never changes a hook that is there already, and
//// never changes a setting of Git: then it shows the one line to add.
//// `hook remove` deletes only the files that are exactly as `hook install`
//// writes them, and the private folders of the package.

import dream_quality/internal/baseline/branch.{load_package_file_presence}
import dream_quality/internal/syntax/shell.{serialize_shell_text}
import dream_quality/internal/system/failure.{format_failure}
import gleam/bit_array.{from_string, to_string as bits_to_string}
import gleam/int.{to_base16}
import gleam/list.{
  all, any, append, find, flat_map, flatten, map, try_each, try_map,
}
import gleam/option.{type Option, None, Some}
import gleam/result.{map_error, try}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, length, pad_start, replace,
  split, starts_with, to_graphemes,
}
import simplifile.{
  type FileError, Enoent, create_directory_all, delete, describe_error,
  is_directory, read, read_directory, set_permissions_octal, write,
}

/// What a command of the hooks prints, and its exit code.
/// One line of `hook remove`: a step that it did, or one that it could
/// not do.
type Removal {
  Removed(line: String)
  RemoveFailed(line: String)
}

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
    /// The common Git folder, which linked worktrees share.
    common: String,
    /// The name of the folder of the package, in the folder of the scripts
    /// and in the private folder of each worktree: its path from the top
    /// folder with a `/` before it, where each byte that is not a letter, a
    /// digit, `.`, `_` or `-` is `%` and two hex digits. The root is `%2F`.
    room: String,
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
    ["install"] -> run_hook_install(root, module: "our_standards")
    ["install", "--module=" <> module] -> run_hook_install(root, module:)
    ["remove"] -> remove_hooks(root)
    _ -> HookAnswer(exit_code: 2, output: hook_usage)
  }
}

const hook_usage =
  "hook takes install or remove. install takes --module=<name> when the module of the standards is not our_standards, such as --module=tools/standards"

/// The names of the hooks, in the order of the output.
const hook_names = ["pre-commit", "post-commit", "commit-msg", "pre-push"]

fn run_hook_install(root: String, module module: String) -> HookAnswer {
  case validate_install(root, module) {
    Ok(place) -> save_hooks(place, module:)
    Error(message) -> HookAnswer(exit_code: 2, output: message)
  }
}

fn validate_install(root: String, module: String) -> Result(HookPlace, String) {
  use Nil <- try(validate_module_name(module))
  use Nil <- try(validate_module_file(root, module))
  find_hook_place(root, "hook install")
}

/// A module name goes into a shell script, so only the letters of a Gleam
/// module are allowed: parts of `a` to `z`, `0` to `9` and `_`, which
/// start with a letter, between `/`.
fn validate_module_name(module: String) -> Result(Nil, String) {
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

fn validate_module_file(root: String, module: String) -> Result(Nil, String) {
  let files = ["dev/" <> module <> ".gleam", "src/" <> module <> ".gleam"]
  use found <- try(
    try_map(files, load_package_file_presence(_, root))
    |> map_error(format_failure),
  )
  case any(found, is_true) {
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

fn is_true(value: Bool) -> Bool {
  value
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
  use shared <- try(load_hooks_path(root, who:))
  Ok(HookPlace(
    top:,
    hooks:,
    scripts: common <> "/dream_quality-hooks",
    common:,
    room: serialize_room(package),
    package:,
    shared:,
  ))
}

/// The `core.hooksPath` of Git, or `None` when it is not set: `git config
/// --get` ends with the exit code 1 for a key with no value.
fn load_hooks_path(
  root: String,
  who who: String,
) -> Result(Option(String), String) {
  case
    run_program(
      "git",
      arguments: ["config", "--get", "core.hooksPath"],
      folder: root,
    )
  {
    #(0, output) -> Ok(Some(trim_line_end(output)))
    #(1, _output) -> Ok(None)
    #(_status, output) ->
      Error(who <> " works in a Git repository. Git says: " <> output)
  }
}

/// The output of a Git command without its last line end.
fn run_git(
  root: String,
  arguments arguments: List(String),
  who who: String,
) -> Result(String, String) {
  case run_program("git", arguments:, folder: root) {
    #(0, output) -> Ok(trim_line_end(output))
    #(_status, output) ->
      Error(who <> " works in a Git repository. Git says: " <> output)
  }
}

/// Git ends each answer of `rev-parse` and `config --get` with a line end.
fn trim_line_end(output: String) -> String {
  drop_end(output, 1)
}

fn save_hooks(place: HookPlace, module module: String) -> HookAnswer {
  case save_scripts(place, module) {
    Ok(Nil) ->
      HookAnswer(
        exit_code: 0,
        output: [format_install_intro(place, module), ..get_hook_lines(place)]
          |> add_line(format_scripts_line(place))
          |> join("\n"),
      )
    Error(message) -> HookAnswer(exit_code: 2, output: message)
  }
}

fn add_line(lines: List(String), line: String) -> List(String) {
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
  <> get_shown_path(place.scripts <> "/" <> place.room, place)
  <> ". hook remove deletes them."
}

/// A path in the repository from its top folder, else the full path.
fn get_shown_path(path: String, place: HookPlace) -> String {
  case starts_with(path, place.top <> "/") {
    True -> drop_start(path, length(place.top) + 1)
    False -> path
  }
}

fn save_scripts(place: HookPlace, module: String) -> Result(Nil, String) {
  let folder = place.scripts <> "/" <> place.room
  use Nil <- try(
    create_directory_all(folder) |> map_error(create_file_message(_, folder)),
  )
  use Nil <- try(try_each(hook_names, save_runner(_, place)))
  try_each(hook_names, save_script(_, place:, module:))
}

fn save_runner(name: String, place: HookPlace) -> Result(Nil, String) {
  save_program(place.scripts <> "/" <> name, runner_script)
}

fn save_script(
  name: String,
  place place: HookPlace,
  module module: String,
) -> Result(Nil, String) {
  let path = place.scripts <> "/" <> place.room <> "/" <> name
  save_program(path, create_script(name, module:, package: place.package))
}

fn save_program(path: String, text: String) -> Result(Nil, String) {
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
    None -> map(hook_names, save_hook(_, place))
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

fn save_hook(name: String, place: HookPlace) -> String {
  let path = place.hooks <> "/" <> name
  let shown = get_shown_path(path, place)
  case read(path) {
    Ok(text) -> format_hook_state(text, name:, shown:)
    Error(error) -> save_missing_hook(error, name:, path:, shown:)
  }
}

/// Writes the hook when there is none. Another error of the read is told.
fn save_missing_hook(
  error: FileError,
  name name: String,
  path path: String,
  shown shown: String,
) -> String {
  case error {
    Enoent -> save_new_hook(name, path:, shown:)
    _ -> create_file_message(error, shown)
  }
}

fn save_new_hook(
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
  save_program(path, create_hook(name))
}

/// A hook that runs the script, or that has its line, needs nothing.
fn format_hook_state(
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
  |> replace("@PACKAGE@", serialize_shell_text(package))
  |> replace("@ROOM@", serialize_room(package))
}

/// The name of the folder of a package: `shop/` gives `%2Fshop`, and the
/// root gives `%2F`.
fn serialize_room(package: String) -> String {
  let path = "/" <> trim_trailing_slash(package)
  serialize_bytes(from_string(path), "")
}

fn trim_trailing_slash(package: String) -> String {
  case ends_with(package, "/") {
    True -> drop_end(package, 1)
    False -> package
  }
}

fn serialize_bytes(bytes: BitArray, done: String) -> String {
  case bytes {
    <<byte, rest:bytes>> -> serialize_bytes(rest, done <> serialize_byte(byte))
    _ -> done
  }
}

fn serialize_byte(byte: Int) -> String {
  case bits_to_string(<<byte>>) {
    Ok(letter) -> serialize_letter(letter, byte)
    Error(Nil) -> format_byte(byte)
  }
}

fn serialize_letter(letter: String, byte: Int) -> String {
  case contains(plain_letters, letter) {
    True -> letter
    False -> format_byte(byte)
  }
}

const plain_letters =
  "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._"

fn format_byte(byte: Int) -> String {
  "%" <> pad_start(to_base16(byte), 2, "0")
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
fn remove_hooks(root: String) -> HookAnswer {
  case find_hook_place(root, "hook remove") {
    Ok(place) -> create_removed_answer(delete_hooks(place))
    Error(message) -> HookAnswer(exit_code: 2, output: message)
  }
}

/// A step of `hook remove` that it could not do makes the exit code 2.
fn create_removed_answer(removals: List(Removal)) -> HookAnswer {
  let exit_code = case any(removals, is_failed) {
    True -> 2
    False -> 0
  }
  HookAnswer(exit_code:, output: format_removed(map(removals, get_line)))
}

fn is_failed(removal: Removal) -> Bool {
  case removal {
    RemoveFailed(_) -> True
    Removed(_) -> False
  }
}

fn get_line(removal: Removal) -> String {
  removal.line
}

fn format_removed(lines: List(String)) -> String {
  case lines {
    [] -> "hook remove found no file of hook install."
    _ -> join(lines, "\n")
  }
}

/// Deletes the scripts and the private folders of the package. The
/// runners and the hooks of Git go with the last package.
fn delete_hooks(place: HookPlace) -> List(Removal) {
  let scripts = flat_map(hook_names, delete_script(_, place))
  let room =
    delete_empty_folder(place.scripts <> "/" <> place.room, shown: place.room)
  let rooms = delete_rooms(place)
  flatten([scripts, room, rooms, delete_last(place)])
}

/// The runners and the hooks of Git, when no package has scripts. A folder
/// of scripts that is not there has none.
fn delete_last(place: HookPlace) -> List(Removal) {
  case read_directory(place.scripts) {
    Ok(names) -> delete_last_when_alone(any(names, is_package_folder), place:)
    Error(Enoent) -> delete_shared(place)
    Error(error) -> [
      create_failed("read", shown: get_shown_path(place.scripts, place), error:),
    ]
  }
}

fn delete_last_when_alone(
  has_package: Bool,
  place place: HookPlace,
) -> List(Removal) {
  case has_package {
    True -> []
    False -> delete_shared(place)
  }
}

fn delete_shared(place: HookPlace) -> List(Removal) {
  let hooks = flat_map(hook_names, delete_hook(_, place))
  let runners = flat_map(hook_names, delete_runner(_, place))
  let folder =
    delete_empty_folder(
      place.scripts,
      shown: get_shown_path(place.scripts, place),
    )
  flatten([hooks, runners, folder])
}

fn is_package_folder(name: String) -> Bool {
  !list.contains(hook_names, name)
}

fn delete_runner(name: String, place: HookPlace) -> List(Removal) {
  let path = place.scripts <> "/" <> name
  let shown = get_shown_path(path, place)
  delete_if_there(path, shown:, expected: get_runner_script)
}

fn get_runner_script(_text: String) -> String {
  runner_script
}

/// The private folder of the package in the Git folder of each worktree:
/// the main one, and each linked one. A repository with no linked
/// worktree has no `worktrees` folder.
fn delete_rooms(place: HookPlace) -> List(Removal) {
  let worktrees = place.common <> "/worktrees"
  read_directory(worktrees) |> delete_listed_rooms(worktrees:, place:)
}

/// A repository with no linked worktree has only its own room.
fn delete_listed_rooms(
  listed: Result(List(String), FileError),
  worktrees worktrees: String,
  place place: HookPlace,
) -> List(Removal) {
  case listed {
    Ok(names) ->
      [place.common, ..map(names, join_folder_path(worktrees <> "/", _))]
      |> flat_map(delete_room(_, place))
    Error(Enoent) -> delete_room(place.common, place)
    Error(error) -> [
      create_failed("read", shown: get_shown_path(worktrees, place), error:),
      ..delete_room(place.common, place)
    ]
  }
}

fn join_folder_path(folder: String, name: String) -> String {
  folder <> name
}

fn delete_room(git_folder: String, place: HookPlace) -> List(Removal) {
  let rooms = git_folder <> "/dream_quality"
  let room = rooms <> "/" <> place.room
  let shown = get_shown_path(room, place)
  is_directory(room) |> delete_found_room(room:, rooms:, shown:, place:)
}

fn delete_found_room(
  found: Result(Bool, FileError),
  room room: String,
  rooms rooms: String,
  shown shown: String,
  place place: HookPlace,
) -> List(Removal) {
  case found {
    Ok(True) -> [
      create_deleted(delete(room), shown),
      ..delete_empty_folder(rooms, shown: get_shown_path(rooms, place))
    ]
    Ok(False) -> []
    Error(error) -> [create_failed("read", shown:, error:)]
  }
}

fn delete_hook(name: String, place: HookPlace) -> List(Removal) {
  let path = place.hooks <> "/" <> name
  let shown = get_shown_path(path, place)
  delete_if_there(path, shown:, expected: get_hook(_, name))
}

fn get_hook(_text: String, name: String) -> String {
  create_hook(name)
}

/// A script is deleted when it is exactly the script that `hook install`
/// writes for the module and the package that it names.
fn delete_script(name: String, place: HookPlace) -> List(Removal) {
  let path = place.scripts <> "/" <> place.room <> "/" <> name
  delete_if_there(
    path,
    shown: get_shown_path(path, place),
    expected: create_named_script(_, name:, package: place.package),
  )
}

/// The script that `hook install` writes for the module that `text` names.
fn create_named_script(
  text: String,
  name name: String,
  package package: String,
) -> String {
  create_script(name, module: get_value(text, "module="), package:)
}

/// Deletes the file when its text is the one that `hook install` writes.
/// A file that is not there needs nothing.
fn delete_if_there(
  path: String,
  shown shown: String,
  expected expected: fn(String) -> String,
) -> List(Removal) {
  case read(path) {
    Ok(text) -> [delete_exact(text, path:, expected: expected(text), shown:)]
    Error(Enoent) -> []
    Error(error) -> [create_failed("read", shown:, error:)]
  }
}

/// The rest of the first line of `text` that starts with `key`, or an
/// empty text when no line does: such a script is not one that `hook
/// install` writes, so it stays.
fn get_value(text: String, key: String) -> String {
  case find(split(text, "\n"), starts_with(_, key)) {
    Ok(line) -> drop_start(line, length(key))
    Error(Nil) -> ""
  }
}

fn delete_exact(
  text: String,
  path path: String,
  expected expected: String,
  shown shown: String,
) -> Removal {
  case text == expected {
    True -> create_deleted(delete(path), shown)
    False ->
      Removed(
        "Kept "
        <> shown
        <> ", because it is not the file that hook install writes.",
      )
  }
}

fn create_deleted(deleted: Result(Nil, FileError), shown: String) -> Removal {
  case deleted {
    Ok(Nil) -> Removed("Deleted " <> shown)
    Error(error) -> create_failed("delete", shown:, error:)
  }
}

fn create_failed(
  verb: String,
  shown shown: String,
  error error: FileError,
) -> Removal {
  RemoveFailed(
    "hook remove cannot "
    <> verb
    <> " "
    <> shown
    <> ": "
    <> describe_error(error),
  )
}

/// Deletes the folder when it is empty. A folder that is not there needs
/// nothing.
fn delete_empty_folder(folder: String, shown shown: String) -> List(Removal) {
  case read_directory(folder) |> try(delete_when_empty(_, folder)) {
    Ok(Nil) | Error(Enoent) -> []
    Error(error) -> [create_failed("delete", shown:, error:)]
  }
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

/// The `pre-commit` script of one package: it checks the staged files in
/// a private copy, and not the files on disk. With the words `push`, a
/// commit and a branch, it checks that commit for the `pre-push` script,
/// and only tells.
const pre_commit_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# It checks the staged files of one package in a private copy, and not the files on disk.
module=@MODULE@
package=@PACKAGE@

say() { printf 'dream_quality: %s\\n' \"$*\" >&2; }
git_dir=$(git rev-parse --absolute-git-dir) || { say \"this is not a Git repository. Git goes on without the check, and CI checks it.\"; exit 0; }
room=\"$git_dir/dream_quality/@ROOM@\"
# A build holds the full path of its folder, so a moved or copied
# repository starts with an empty private folder.
[ \"$(cat \"$room/place\" 2> /dev/null)\" = \"$room\" ] || rm -rf \"$room\"
mkdir -p \"$room\" && rm -f \"$room/result\" \"$room/ready\" \"$room/said\" \"$room/updated\" || exit 0
where=; [ -n \"$package\" ] && where=\" of the package in ${package%/}\"
# The commit-msg script says nothing more when this script said why it did not check.
skip() { say \"$*. Git goes on without the check, and CI checks it.\"; : > \"$room/said\"; exit 0; }
# With more than one package, each report starts with the name of its package.
show() {
  if [ -n \"${dream_quality_several:-}\" ]; then
    if [ -n \"$package\" ]; then printf 'The package in %s:\\n' \"${package%/}\"; else printf 'The package at the root:\\n'; fi
  fi
  cat \"$1\"
} >&2
command -v gleam > /dev/null || skip \"the command gleam is missing\"
top=$(git rev-parse --show-toplevel) || skip \"Git finds no work tree\"
word= head= branch= range= files=yes
case $1 in
  push) tree=$2; word=check; head=--head=$2; branch=--branch=$3 ;;
  *)
    tree=$(git write-tree) || skip \"Git cannot read the staged files\"
    # The messages of earlier commits are not judged at a commit: they cannot change here. check and CI judge them.
    git rev-parse -q --verify HEAD > /dev/null && range=--commits=HEAD..HEAD
    # Only the packages with a changed file are checked. A commit that changes no file checks each package.
    base=$(git rev-parse -q --verify 'HEAD^{tree}') || base=$(git hash-object -t tree /dev/null)
    if [ -n \"$package\" ] && ! git diff-tree -r --quiet \"$base\" \"$tree\"; then
      git diff-tree -r --quiet \"$base\" \"$tree\" -- \":(top,literal)$package\" && files=no
    fi ;;
esac
git cat-file -e \"$tree:${package}gleam.toml\" 2> /dev/null || { say \"the package in ${package:-the root} is not in this commit, so it is not checked. If it moved, run hook remove in its old folder and hook install in the new one.\"; : > \"$room/said\"; exit 0; }

# Copies the content to the private folder, builds it, and runs the tool
# there. It is true only when the tool saved a result, so a crash is never
# an answer. A package with no changed file is only built, for the
# commit-msg script.
ask() {
  why=\"Git cannot copy the staged files\"
  mkdir -p \"$room/tree\" || return 1
  printf '%s\\n' \"$room\" > \"$room/place\" || return 1
  GIT_INDEX_FILE=\"$room/index\" git --git-dir=\"$git_dir\" --work-tree=\"$room/tree\" \\
    read-tree --reset -u \"$tree\" > \"$room/report.txt\" 2>&1 || return 1
  # Gleam reads the path of a local dependency from the folder of the
  # package, and the copy is in another folder. So in the copy, each
  # relative path of a local dependency gets the full path of the folder
  # on disk: in a table of dependencies of gleam.toml, and in
  # manifest.toml, which Gleam writes with the same paths. A path of a Git
  # dependency is a folder of that repository, and stays as it is.
  for config in gleam.toml manifest.toml; do
    file=\"$room/tree/${package}$config\"
    [ -f \"$file\" ] || continue
    awk -v real=\"$top${package:+/${package%/}}\" -v kind=\"$config\" '
      function trim(text) { gsub(/^[ \\t]+|[ \\t]+$/, \"\", text); return text }
      function local_line(line,   base, dot) {
        if (kind == \"manifest.toml\") return 1
        base = section; dot = index(section, \".\")
        if (dot > 0) base = substr(section, 1, dot - 1)
        if (base != \"dependencies\" && base != \"dev-dependencies\" && base != \"dev_dependencies\") return 0
        if (dot == 0) return line !~ /[{,][ \\t]*git[ \\t]*=/
        return !(section in git)
      }
      function resolve(line, pattern,   start) {
        if (!match(line, pattern)) return line
        start = RSTART + RLENGTH
        if (substr(line, start, 1) == \"/\") return line
        return substr(line, 1, start - 1) real \"/\" substr(line, start)
      }
      FNR == 1 { pass++; section = \"\" }
      { text = trim($0); if (text ~ /^\\[.*\\]$/) section = trim(substr(text, 2, length(text) - 2)) }
      pass == 1 { if (index(section, \".\") > 0 && $0 ~ /^[ \\t]*git[ \\t]*=/) git[section] = 1; next }
      local_line($0) {
        if (kind == \"gleam.toml\" && index(section, \".\") > 0) $0 = resolve($0, \"^[ \\t]*path[ \\t]*=[ \\t]*[\\\"\\047]\")
        else $0 = resolve($0, \"[{,][ \\t]*path[ \\t]*=[ \\t]*[\\\"\\047]\")
      }
      { print }
    ' \"$file\" \"$file\" > \"$file.new\" && mv -- \"$file.new\" \"$file\" || return 1
  done
  (
    # A program of this hook must not find the repository through the variables of Git.
    unset $(git rev-parse --local-env-vars)
    cd \"$room/tree/$package\" || exit 3
    gleam build > \"$room/build.txt\" 2>&1 || exit 3
    [ $files = yes ] || exit 0
    exec gleam run --no-print-progress -m \"$module\" -- $word ${head:+\"$head\"} ${branch:+\"$branch\"} $range \\
      --git-dir=\"$git_dir\" --package-path=\"$package\" --hook-lines=\"$room/result\"
  ) > \"$room/report.txt\" 2>&1
  code=$?
  why=\"the tool saved no result\"
  [ $code = 3 ] && why=\"the private copy of the staged files does not build, so the code or the copy is wrong. Gleam says: $(sed -n '/^error/{p;q;}' \"$room/build.txt\")\"
  [ $code = 2 ] && why=\"the tool could not check the staged files, so this commit is not checked. The tool says: $(sed -n '/./{p;q;}' \"$room/report.txt\")\"
  [ $code != 3 ] && { [ $files = no ] || [ -f \"$room/result\" ]; }
}

if ! ask; then
  # Exit code 2 is an answer: a part of the run did not happen. A new private folder cannot change it.
  [ $code = 2 ] && { show \"$room/report.txt\"; skip \"$why\"; }
  # The private folder can be broken when the code is correct.
  rm -rf \"$room\" && mkdir -p \"$room\"
  ask || { show \"$room/report.txt\" 2> /dev/null; skip \"$why\"; }
fi
: > \"$room/ready\"
[ $files = yes ] || exit 0
if [ \"$1\" = push ]; then
  pushed=; [ -n \"$package\" ] && pushed=\", for the package in ${package%/}\"
  if [ $code != 0 ]; then
    show \"$room/report.txt\"
    # Only a full run writes a file of the standards. It repairs nothing else.
    if grep -q ' is out of date. A full run writes it.' \"$room/report.txt\"; then
      say \"CI will fail for $3$pushed. Run \\\"gleam run -m $module\\\", and commit the files.\"
    else
      say \"CI will fail for $3$pushed.\"
    fi
  fi
  grep -qx 'checklist pull-request' \"$room/result\" && say \"if this branch has a pull request, look at its checklist again: this push can touch an item.\"
  exit 0
fi
# The script of the hooks says one time that the commit stops, for each package that has a problem.
[ $code = 0 ] || { show \"$room/report.txt\"; printf '%s' \"$where\" > \"$room/stopped\"; exit 1; }
# A person who commits cannot give --branch, so the hook leaves out that part.
grep -e '^Before this branch' -e '^Git checked out no branch' \"$room/report.txt\" | sed 's/ Give its name with --branch=<name>\\.$//' >&2

# Puts the files that the tool changed, added or deleted in this commit.
in_room() { GIT_INDEX_FILE=\"$room/index\" git --git-dir=\"$git_dir\" --work-tree=\"$room/tree\" \"$@\"; }
# A file of the package can be outside its folder, such as ../AGENTS.md. Git
# does not resolve .. in a pathspec, so each dir/.. goes here. A path that
# leaves the repository is false.
resolve() {
  out=
  set -f
  old_ifs=$IFS
  IFS=/
  for part in $1; do
    case $part in
      ''|.) ;;
      ..) [ -n \"$out\" ] || { IFS=$old_ifs; set +f; return 1; }
        case $out in */*) out=${out%/*} ;; *) out= ;; esac ;;
      *) out=${out:+$out/}$part ;;
    esac
  done
  IFS=$old_ifs
  set +f
  printf '%s' \"$out\"
}
while IFS= read -r line; do
  case $line in
    \"file \"*)
      path=$(resolve \"$package${line#file }\") || exit 1
      [ -e \"$room/tree/$path\" ] || in_room ls-files --error-unmatch -- \":(top,literal)$path\" > /dev/null 2>&1 || continue
      in_room add -A -- \":(top,literal)$path\" || exit 1 ;;
  esac
done < \"$room/result\"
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

/// The `post-commit` script of one package: after `git commit <path>`, the
/// normal index gets the files that the `pre-commit` script put in the
/// commit.
const post_commit_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# \"git commit <path>\" commits from an index of its own, so the normal index
# gets the files that the pre-commit hook put in the commit.
room=\"$(git rev-parse --absolute-git-dir)/dream_quality/@ROOM@\"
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

/// The `pre-push` script of one package: it checks the last commit of each
/// branch that the push sends, with the name of the branch on the remote,
/// and only tells.
const pre_push_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# A rebase, a cherry-pick and a clean merge run no commit hook, so this hook
# checks the last commit of each branch that the push sends, as CI will. It
# only tells, and never stops a push. A tag starts no check in CI.
module=@MODULE@
package=@PACKAGE@
check=\"$(dirname -- \"$0\")/pre-commit\"
while read -r _ new remote _; do
  case $remote in refs/heads/*) ;; *) continue ;; esac
  case $new in *[!0]*) \"$check\" push \"$new\" \"${remote#refs/heads/}\" ;; esac
done
exit 0
"

/// The `commit-msg` script of one package: it checks the message with the
/// rules of the package. When only the checklist of the commit fails it,
/// it leaves the items for the runner, which asks one question for all
/// packages.
const commit_message_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# It checks the message with the rules of one package, and leaves the items
# of its checklist for the commit-msg runner.
module=@MODULE@
package=@PACKAGE@

say() { printf 'dream_quality: %s\\n' \"$*\" >&2; }
git_dir=$(git rev-parse --absolute-git-dir) || exit 0
room=\"$git_dir/dream_quality/@ROOM@\"
where=; [ -n \"$package\" ] && where=\" of the package in ${package%/}\"
[ -f \"$room/said\" ] && exit 0
# With more than one package, each report starts with the name of its package.
show() {
  if [ -n \"${dream_quality_several:-}\" ]; then
    if [ -n \"$package\" ]; then printf 'The package in %s:\\n' \"${package%/}\"; else printf 'The package at the root:\\n'; fi
  fi
  cat \"$1\"
} >&2
[ -f \"$room/ready\" ] || { say \"the message was not checked, because the pre-commit hook saved no result. Git goes on, and CI checks it.\"; exit 0; }
case $1 in
  /*) message=$1 ;;
  *) message=\"$(pwd)/$1\" ;;
esac
rm -f \"$room/message-result\"
# The private index holds the files of this commit, also for \"git commit -a\"
# and \"git commit <path>\", where Git commits from another index.
tree=$(GIT_INDEX_FILE=\"$room/index\" git --git-dir=\"$git_dir\" write-tree) || tree=
(
  unset $(git rev-parse --local-env-vars)
  cd \"$room/tree/$package\" || exit 3
  exec gleam run --no-print-progress -m \"$module\" -- message \"$message\" ${tree:+\"--tree=$tree\"} \\
    --git-dir=\"$git_dir\" --package-path=\"$package\" --hook-lines=\"$room/message-result\"
) > \"$room/message.txt\" 2>&1
code=$?
[ $code = 0 ] && exit 0
if [ $code = 1 ] && grep -qx 'checklist commit' \"$room/message-result\" 2> /dev/null; then
  named=\"at the root\"; [ -n \"$package\" ] && named=\"in ${package%/}\"
  # The script of the hooks gives one heading, and asks one time at the end.
  { printf 'The checklist of the package %s:\\n' \"$named\"
    awk '/^Do these checks\\. Then add the line / { next }
      { kept[count++] = $0 }
      END { while (count > 0 && kept[count - 1] == \"\") count--; for (at = 0; at < count; at++) print kept[at] }' \"$room/message.txt\"
  } > \"$room/checklist.txt\"
  exit 0
fi
show \"$room/message.txt\"
[ $code = 1 ] && { say \"the commit stops for its message$where. Git keeps the message in $message\"; exit 1; }
say \"the message was not checked. Git goes on, and CI checks it.\"
exit 0
"

/// The runner of each hook: it runs the script of the hook of each
/// package that `hook install` set up. A `pre-push` hook reads its lines
/// one time, and gives them to each package. After the `commit-msg`
/// scripts, it shows the items of the checklist of each package, and asks
/// one question.
const runner_script =
  "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
# It runs the script of this hook for each package that \"hook install\" set up.
name=$(basename -- \"$0\")
scripts=$(dirname -- \"$0\")
say() { printf 'dream_quality: %s\\n' \"$*\" >&2; }
git_dir=$(git rev-parse --absolute-git-dir) || exit 0
rooms=\"$git_dir/dream_quality\"
case $name in
  pre-push) input=$(cat) ;;
  pre-commit) rm -f \"$rooms\"/*/stopped ;;
  commit-msg) rm -f \"$rooms\"/*/checklist.txt ;;
esac
# With more than one package, the script of each package names its package.
count=0
for script in \"$scripts\"/*/\"$name\"; do
  [ -x \"$script\" ] && count=$((count + 1))
done
[ $count -gt 1 ] && export dream_quality_several=yes
failed=
for script in \"$scripts\"/*/\"$name\"; do
  [ -x \"$script\" ] || continue
  case $name in
    pre-push) printf '%s\\n' \"$input\" | \"$script\" \"$@\" || exit 1 ;;
    # Each package shows its report, so that one commit tells each problem.
    pre-commit) \"$script\" \"$@\" || failed=yes ;;
    *) \"$script\" \"$@\" || exit 1 ;;
  esac
done
if [ -n \"$failed\" ]; then
  stops=0
  for mark in \"$rooms\"/*/stopped; do
    [ -f \"$mark\" ] && stops=$((stops + 1))
  done
  if [ $stops -le 1 ]; then
    say \"the commit stops. The report is about the staged files$(cat \"$rooms\"/*/stopped 2> /dev/null).\"
  else
    list=
    for mark in \"$rooms\"/*/stopped; do
      [ -f \"$mark\" ] || continue
      where=$(cat \"$mark\")
      [ -n \"$where\" ] || where=\" of the package at the root\"
      list=\"$list${list:+ and}$where\"
    done
    say \"the commit stops. The reports are about the staged files$list.\"
  fi
  exit 1
fi
[ \"$name\" = commit-msg ] || exit 0
count=0
for list in \"$rooms\"/*/checklist.txt; do
  [ -f \"$list\" ] && count=$((count + 1))
done
[ $count = 0 ] && exit 0
for list in \"$rooms\"/*/checklist.txt; do
  [ -f \"$list\" ] || continue
  # The name of the package helps only when more than one package asks.
  if [ $count = 1 ]; then
    sed 1d \"$list\" >&2
  else
    # The heading of the package takes the place of the heading of the commit.
    awk '!dropped && $0 == \"The checklist of this commit:\" { dropped = 1; next } { print }' \"$list\" >&2
    printf '\\n' >&2
  fi
done
case $1 in
  /*) message=$1 ;;
  *) message=\"$(pwd)/$1\" ;;
esac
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
"
