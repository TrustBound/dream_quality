//// The package trees the CLI and discovery tests lint. Every builder resets
//// its tree first, so a previous run's leftovers never leak into the next,
//// and every builder makes its own directory under build/, so tests running
//// in parallel never share a file.

import gleam/string.{repeat}
import simplifile.{
  create_directory_all, create_symlink, delete_all, describe_error,
  set_permissions_octal, write, write_bits,
}

/// The process's current directory, from the Erlang file module: the tests
/// run from the repo root, so an absolute target can be built from it.
@external(erlang, "dream_quality_main", "get_current_folder")
pub fn get_current_directory() -> String

/// Stops Git at `build/`, where each package of the tests is. Without it,
/// Git finds the repository of this tool around a package that has no
/// repository of its own, and a full run compares with its branch. Git
/// also reads no settings of this computer, and has a fixed author.
pub fn keep_git_inside_build() -> Nil {
  set_environment(
    "GIT_CEILING_DIRECTORIES",
    get_current_directory() <> "/build",
  )
  set_environment("GIT_CONFIG_GLOBAL", "/dev/null")
  set_environment("GIT_CONFIG_NOSYSTEM", "1")
  set_environment("GIT_AUTHOR_NAME", "Test")
  set_environment("GIT_AUTHOR_EMAIL", "test@example.com")
  set_environment("GIT_COMMITTER_NAME", "Test")
  set_environment("GIT_COMMITTER_EMAIL", "test@example.com")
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

/// The doubly-targeted locked directory: sub/ holds one clean file, and
/// sub/inner is locked, so the walk from the parent and the walk of the
/// target each report it.
pub fn create_double_locked() -> String {
  let scratch_folder = "build/double-locked"
  create_empty_directory(scratch_folder)
  create_directory_if_missing(scratch_folder <> "/sub")
  save_file(scratch_folder <> "/sub/a.gleam", "pub fn a() -> Int {\n  1\n}\n")
  create_directory_if_missing(scratch_folder <> "/sub/inner")
  set_no_permissions(scratch_folder <> "/sub/inner")
  scratch_folder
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

/// Unlocks and removes the locked tree.
pub fn remove_locked_tree() -> Nil {
  set_full_permissions("build/locked-tree/inner-tree/locked")
  remove_paths(["build/locked-tree"])
  Nil
}

/// Restores and removes the pkgmix tree.
pub fn remove_pkgmix() -> Nil {
  let assert Ok(Nil) = set_permissions_octal("build/pkgmix/locked444", 0o755)
  remove_paths(["build/pkgmix"])
  Nil
}

/// The directory whose symlink points back at itself: the walk never
/// follows a link to a directory, so the circle gives nothing.
pub fn create_cycle() -> String {
  let scratch_folder = "build/cycle"
  create_empty_directory(scratch_folder)
  create_directory_if_missing(scratch_folder <> "/dir")
  save_file(
    scratch_folder <> "/dir/a.gleam",
    "pub fn a(x: Int) -> Int {\n"
      <> "  case x {\n"
      <> "    1 -> case x {\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "    _ -> 3\n"
      <> "  }\n"
      <> "}\n",
  )
  let assert Ok(Nil) =
    create_symlink(to: "..", from: scratch_folder <> "/dir/loop")
  scratch_folder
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
fn set_environment(name: String, value: String) -> Nil
