//// The package trees the CLI and discovery tests lint. Every builder resets
//// its tree first, so a previous run's leftovers never leak into the next,
//// and every builder makes its own directory under build/, so tests running
//// in parallel never share a file.

import gleam/list.{length, take}
import gleam/string.{join, repeat, split}
import simplifile.{
  create_directory_all, create_symlink, delete_all, describe_error,
  set_permissions_octal, write, write_bits,
}

/// The process's current directory, from the Erlang file module: the tests
/// run from the repo root, so an absolute target can be built from it.
@external(erlang, "dream_quality_main", "get_cwd")
pub fn get_current_directory() -> String

/// Stops Git at `build/`, where each package of the tests is. Without it,
/// Git finds the repository of this tool around a package that has no
/// repository of its own, and a full run compares with its branch. Git
/// also reads no settings of this computer, and has a fixed author.
pub fn keep_git_inside_build() -> Nil {
  set_env("GIT_CEILING_DIRECTORIES", get_current_directory() <> "/build")
  set_env("GIT_CONFIG_GLOBAL", "/dev/null")
  set_env("GIT_CONFIG_NOSYSTEM", "1")
  set_env("GIT_AUTHOR_NAME", "Test")
  set_env("GIT_AUTHOR_EMAIL", "test@example.com")
  set_env("GIT_COMMITTER_NAME", "Test")
  set_env("GIT_COMMITTER_EMAIL", "test@example.com")
}

/// The directory the discovery fixtures live under.
pub const fixture_root = "build/test-config"

/// Creates a directory and each missing folder above it, tolerating ones
/// that already exist. Tests run in parallel and in any order, so a test
/// can run first in a new clone, before any other test made its parent.
pub fn create_directory_if_missing(path: String) -> Nil {
  case create_directory_all(path) {
    Ok(Nil) -> Nil
    Error(cause) -> panic as { describe_error(cause) }
  }
}

/// Writes a file, failing the test when the write does not land.
pub fn save_file(path: String, content: String) -> Nil {
  let assert Ok(Nil) = write(path, content)
  Nil
}

/// Writes the bytes to a file, failing the test when the write does not
/// land.
pub fn save_bytes(path: String, bytes: BitArray) -> Nil {
  let assert Ok(Nil) = write_bits(path, bytes)
  Nil
}

/// Makes an empty folder that a run can read and cannot write in. Its
/// parent can still delete it.
pub fn create_read_only_folder(path: String) -> Nil {
  let assert Ok(Nil) = create_directory_all(path)
  let assert Ok(Nil) = set_permissions_octal(path, 0o555)
  Nil
}

/// Makes a link at `at` to `target`, which is relative to the folder of
/// the link.
pub fn create_link(target target: String, at at: String) -> Nil {
  let assert Ok(Nil) = create_symlink(to: target, from: at)
  Nil
}

/// Makes a FIFO at `path`, an entry that is not a file, a folder or a
/// link.
pub fn create_fifo(path: String) -> Nil {
  let assert #(0, _) = run_program("mkfifo", [path], ".")
  Nil
}

/// Removes the paths, tolerating ones that do not exist.
pub fn remove_paths(paths: List(String)) -> Nil {
  let assert Ok(Nil) = delete_all(paths)
  Nil
}

/// Locks a directory: every stat and read inside it fails.
pub fn set_no_permissions(path: String) -> Nil {
  let assert Ok(Nil) = set_permissions_octal(path, 0o000)
  Nil
}

/// Unlocks a directory again.
pub fn set_full_permissions(path: String) -> Nil {
  let assert Ok(Nil) = set_permissions_octal(path, 0o755)
  Nil
}

/// Removes and recreates the directory, so the tree starts empty.
pub fn create_empty_directory(path: String) -> Nil {
  remove_paths([path])
  create_directory_if_missing(path)
  Nil
}

/// The plain package under build/test-config/: a gleam.toml and an empty
/// src. The root path comes back.
pub fn create_package(name: String) -> String {
  let root = fixture_root <> "/" <> name
  create_directory_if_missing(fixture_root)
  create_empty_directory(root)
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
  create_empty_directory(root)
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
  create_empty_directory(root)
  save_file(root <> "/gleam.toml", "name = \"warnfails\"\n")
  create_directory_if_missing(root <> "/src")
  save_file(
    root <> "/src/warn.gleam",
    "pub fn warn_open(x: Int) -> Int {\n  x\n}\n",
  )
  root
}

/// The doubly-targeted locked directory: sub/ holds one clean file, and
/// sub/inner is locked, so the walk from the parent and the walk of the
/// target each report it.
pub fn create_double_locked() -> String {
  let dir = "build/double-locked"
  create_empty_directory(dir)
  create_directory_if_missing(dir <> "/sub")
  save_file(dir <> "/sub/a.gleam", "pub fn a() -> Int {\n  1\n}\n")
  create_directory_if_missing(dir <> "/sub/inner")
  set_no_permissions(dir <> "/sub/inner")
  dir
}

/// Unlocks and removes the doubly-targeted locked directory.
pub fn remove_double_locked() -> Nil {
  set_full_permissions("build/double-locked/sub/inner")
  remove_paths(["build/double-locked"])
  Nil
}

/// The plain file standing where a directory should be: the manifest stat
/// fails with not-a-directory.
pub fn create_notdir() -> String {
  let file = "build/notdir"
  remove_paths([file])
  save_file(file, "plain\n")
  file
}

/// Removes the not-a-directory file.
pub fn remove_notdir() -> Nil {
  remove_paths(["build/notdir"])
  Nil
}

/// The locked directory: every stat inside it fails, and the target's
/// discovery stops there. The caller unlocks and removes it after the run.
pub fn create_locked_directory(path: String) -> Nil {
  create_empty_directory(path)
  set_no_permissions(path)
  Nil
}

/// The locked tree: the manifest sits in the tree's parent, so the tree
/// resolves to the default config and both rules run. locked/ is unreadable,
/// deeplink.gleam symlinks into it, and the files beside them still offend.
pub fn create_locked_tree() -> String {
  let dir = "build/locked-tree/inner-tree"
  remove_paths(["build/locked-tree"])
  create_directory_if_missing("build/locked-tree")
  save_file("build/locked-tree/gleam.toml", "name = \"locked_tree\"\n")
  create_directory_if_missing(dir)
  save_file(
    dir <> "/a.gleam",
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
    dir <> "/b.gleam",
    "pub fn sub_b(result: Result(Int, String)) -> Int {\n"
      <> "  case load(result) {\n"
      <> "    Error(_) -> 0\n"
      <> "    Ok(value) -> value\n"
      <> "  }\n"
      <> "}\n",
  )
  create_directory_if_missing(dir <> "/locked")
  save_file(dir <> "/locked/inner.gleam", "pub fn inner() -> Int {\n  1\n}\n")
  let assert Ok(Nil) =
    create_symlink(to: "locked/inner.gleam", from: dir <> "/deeplink.gleam")
  set_no_permissions(dir <> "/locked")
  dir
}

/// Unlocks and removes the locked tree.
pub fn remove_locked_tree() -> Nil {
  set_full_permissions("build/locked-tree/inner-tree/locked")
  remove_paths(["build/locked-tree"])
  Nil
}

/// The package with a readable but not traversable directory: its gen/ entry
/// is checked against the package-root rule, the stat fails, and the entry
/// is treated as source like any other — which then fails its own stat.
pub fn create_pkgmix() -> String {
  let dir = "build/pkgmix"
  create_empty_directory(dir)
  save_file(dir <> "/gleam.toml", "name = \"pkgmix\"\n")
  create_directory_if_missing(dir <> "/locked444")
  create_directory_if_missing(dir <> "/locked444/gen")
  save_file(
    dir <> "/locked444/gen/y.gleam",
    "pub fn y(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  let assert Ok(Nil) = set_permissions_octal(dir <> "/locked444", 0o444)
  dir
}

/// Restores and removes the pkgmix tree.
pub fn remove_pkgmix() -> Nil {
  let assert Ok(Nil) = set_permissions_octal("build/pkgmix/locked444", 0o755)
  remove_paths(["build/pkgmix"])
  Nil
}

/// The directory whose symlink points back at itself: the walk records each
/// directory's fingerprint and skips the cycle instead of following it.
pub fn create_cycle() -> String {
  let dir = "build/cycle"
  create_empty_directory(dir)
  create_directory_if_missing(dir <> "/dir")
  save_file(
    dir <> "/dir/a.gleam",
    "pub fn a(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  let assert Ok(Nil) = create_symlink(to: "..", from: dir <> "/dir/loop")
  dir
}

/// Removes the cycle directory.
pub fn remove_cycle() -> Nil {
  remove_paths(["build/cycle"])
  Nil
}

/// The symlink target whose stat follows into a locked directory: the link
/// exists, but following it fails. The name keeps two tests' pairs apart.
pub fn create_expand_target(name: String) -> String {
  let locked = "build/locked-expand-" <> name
  let link = "build/expand-target-" <> name
  remove_paths([locked, link])
  create_directory_if_missing(locked)
  save_file(locked <> "/inner.gleam", "pub fn inner() -> Int {\n  1\n}\n")
  let assert Ok(Nil) =
    create_symlink(to: "locked-expand-" <> name <> "/inner.gleam", from: link)
  set_no_permissions(locked)
  link
}

/// Unlocks and removes the expand-target pair.
pub fn remove_expand_target(name: String) -> Nil {
  set_full_permissions("build/locked-expand-" <> name)
  remove_paths([
    "build/expand-target-" <> name,
    "build/locked-expand-" <> name,
  ])
  Nil
}

/// The target with a component past the filesystem's name limit: its own stat
/// fails with too-long-name, while the ancestor stats for discovery stay
/// short and succeed.
pub fn create_long_name_target() -> String {
  let target = "build/long/" <> repeat("a", 300)
  create_empty_directory("build/long")
  target
}

/// Removes the too-long-name tree.
pub fn remove_long_name() -> Nil {
  remove_paths(["build/long"])
  Nil
}

/// A package under build/test-cli-<name> with the given source files, each a path under the root and its content. The root
/// comes back.
pub fn create_package_with(
  name: String,
  files: List(#(String, String)),
) -> String {
  let root = "build/test-cli-" <> name
  create_empty_directory(root)
  save_file(root <> "/gleam.toml", "name = \"" <> name <> "\"\n")
  save_files(root, files)
  root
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

/// A module whose only problem is a recovered Error(_) discard on line 3.
pub const discard_source =
  "pub fn read(result: Result(Int, String)) -> Int {\n"
  <> "  case load(result) {\n"
  <> "    Error(_) -> 0\n"
  <> "    Ok(value) -> value\n"
  <> "  }\n"
  <> "}\n"

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_test_ffi", "set_env")
fn set_env(name: String, value: String) -> Nil
