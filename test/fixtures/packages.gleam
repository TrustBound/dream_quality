//// The package trees the CLI and discovery tests lint. Every builder resets
//// its tree first, so a previous run's leftovers never leak into the next,
//// and every builder makes its own directory under build/, so tests running
//// in parallel never share a config file.

import gleam/string
import simplifile

/// The process's current directory, from the Erlang file module: the tests
/// run from the repo root, so an absolute target can be built from it.
@external(erlang, "dream_standards_main", "get_cwd")
pub fn cwd() -> String

/// The directory the discovery fixtures live under.
pub const fixture_root = "build/test-config"

/// Creates a directory, tolerating one that already exists.
pub fn ensure(path: String) -> Nil {
  case simplifile.create_directory(path) {
    Ok(Nil) -> Nil
    Error(simplifile.Eexist) -> Nil
    Error(cause) -> panic as { simplifile.describe_error(cause) }
  }
}

/// Writes a file, failing the test when the write does not land.
pub fn write(path: String, content: String) -> Nil {
  let assert Ok(Nil) = simplifile.write(path, content)
  Nil
}

/// Removes the paths, tolerating ones that do not exist.
pub fn remove(paths: List(String)) -> Nil {
  let assert Ok(Nil) = simplifile.delete_all(paths)
  Nil
}

/// Locks a directory: every stat and read inside it fails.
pub fn lock(path: String) -> Nil {
  let assert Ok(Nil) = simplifile.set_permissions_octal(path, 0o000)
  Nil
}

/// Unlocks a directory again.
pub fn unlock(path: String) -> Nil {
  let assert Ok(Nil) = simplifile.set_permissions_octal(path, 0o755)
  Nil
}

/// Removes and recreates the directory, so the tree starts empty.
pub fn fresh(path: String) -> Nil {
  remove([path])
  ensure(path)
  Nil
}

/// The plain package under build/test-config/: a gleam.toml and an empty
/// src. The root path comes back.
pub fn package(name: String) -> String {
  let root = fixture_root <> "/" <> name
  ensure(fixture_root)
  fresh(root)
  write(root <> "/gleam.toml", "name = \"" <> name <> "\"\n")
  ensure(root <> "/src")
  root
}

/// The package whose config file is a directory: reading the config fails
/// with a read error, not a missing file.
pub fn unreadable_config_package(name: String) -> String {
  let root = package(name)
  let assert Ok(Nil) =
    simplifile.create_directory(root <> "/dream_standards.toml")
  root
}

/// The CLI's kitchen-sink package under build/test-cli-<name>: a path list,
/// a global exclude, NoErrorReasonDiscard off, and NoModulePrefix a warning
/// with its own exclude. mixed.gleam offends twice, whole_file.gleam is the
/// global exclude's target, and named/pool.gleam is the rule exclude's.
pub fn config_package(name: String) -> String {
  let root = "build/test-cli-" <> name
  fresh(root)
  write(root <> "/gleam.toml", "name = \"test-cli\"\n")
  write(
    root <> "/dream_standards.toml",
    "[standards]\n"
      <> "paths = [\"src\"]\n"
      <> "exclude = [\"**/whole_file.gleam\"]\n"
      <> "\n"
      <> "[standards.Lint.NoErrorReasonDiscard]\n"
      <> "severity = \"off\"\n"
      <> "\n"
      <> "[standards.Naming.NoModulePrefix]\n"
      <> "severity = \"warn\"\n"
      <> "exclude = [\"**/named/**\"]\n",
  )
  ensure(root <> "/src")
  ensure(root <> "/src/named")
  write(
    root <> "/src/mixed.gleam",
    "pub fn mixed_open(result: Result(Int, String)) -> Int {\n"
      <> "  case result {\n"
      <> "    Error(_) -> 0\n"
      <> "    Ok(value) -> case value {\n"
      <> "      1 -> 1\n"
      <> "      _ -> 2\n"
      <> "    }\n"
      <> "  }\n"
      <> "}\n",
  )
  write(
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
  write(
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

/// The warning-only package for the warn_fails exit-code tests:
/// NoModulePrefix is a warning, and src/warn.gleam's only offense is that
/// warning. With warn_fails on, the warning fails the run.
pub fn warn_package(name: String, warn_fails: Bool) -> String {
  let root = "build/test-cli-warnfails-" <> name
  fresh(root)
  write(root <> "/gleam.toml", "name = \"warnfails\"\n")
  let settings = case warn_fails {
    True ->
      "[standards]\n"
      <> "warn_fails = true\n"
      <> "\n"
      <> "[standards.Naming.NoModulePrefix]\n"
      <> "severity = \"warn\"\n"
    False -> "[standards.Naming.NoModulePrefix]\n" <> "severity = \"warn\"\n"
  }
  write(root <> "/dream_standards.toml", settings)
  ensure(root <> "/src")
  write(
    root <> "/src/warn.gleam",
    "pub fn warn_open(x: Int) -> Int {\n  x\n}\n",
  )
  root
}

/// The package whose config the strict validator rejects: a key it does not
/// know, at the top of the standards table.
pub fn bad_config_package() -> String {
  let root = "build/test-cli-bad"
  fresh(root)
  write(root <> "/gleam.toml", "name = \"bad\"\n")
  write(root <> "/dream_standards.toml", "[standards]\nnope = true\n")
  root
}

/// The doubly-targeted locked directory: sub/ holds one clean file, and
/// sub/inner is locked, so the walk from the parent and the walk of the
/// target each report it.
pub fn double_locked() -> String {
  let dir = "build/double-locked"
  fresh(dir)
  ensure(dir <> "/sub")
  write(dir <> "/sub/a.gleam", "pub fn a() -> Int {\n  1\n}\n")
  ensure(dir <> "/sub/inner")
  lock(dir <> "/sub/inner")
  dir
}

/// Unlocks and removes the doubly-targeted locked directory.
pub fn clear_double_locked() -> Nil {
  unlock("build/double-locked/sub/inner")
  remove(["build/double-locked"])
  Nil
}

/// The plain file standing where a directory should be: the manifest stat
/// fails with not-a-directory.
pub fn notdir() -> String {
  let file = "build/notdir"
  remove([file])
  write(file, "plain\n")
  file
}

/// Removes the not-a-directory file.
pub fn clear_notdir() -> Nil {
  remove(["build/notdir"])
  Nil
}

/// The locked directory: every stat inside it fails, and the target's
/// discovery stops there. The caller unlocks and removes it after the run.
pub fn locked_dir(path: String) -> Nil {
  fresh(path)
  lock(path)
  Nil
}

/// The locked tree: the manifest sits in the tree's parent, so the tree
/// resolves to the default config and both rules run. locked/ is unreadable,
/// deeplink.gleam symlinks into it, and the files beside them still offend.
pub fn locked_tree() -> String {
  let dir = "build/locked-tree/inner-tree"
  remove(["build/locked-tree"])
  ensure("build/locked-tree")
  write("build/locked-tree/gleam.toml", "name = \"locked_tree\"\n")
  ensure(dir)
  write(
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
  write(
    dir <> "/b.gleam",
    "pub fn sub_b(result: Result(Int, String)) -> Int {\n"
      <> "  case result {\n"
      <> "    Error(_) -> 0\n"
      <> "    Ok(value) -> value\n"
      <> "  }\n"
      <> "}\n",
  )
  ensure(dir <> "/locked")
  write(dir <> "/locked/inner.gleam", "pub fn inner() -> Int {\n  1\n}\n")
  let assert Ok(Nil) =
    simplifile.create_symlink(
      to: "locked/inner.gleam",
      from: dir <> "/deeplink.gleam",
    )
  lock(dir <> "/locked")
  dir
}

/// Unlocks and removes the locked tree.
pub fn clear_locked_tree() -> Nil {
  unlock("build/locked-tree/inner-tree/locked")
  remove(["build/locked-tree"])
  Nil
}

/// The package with a readable but not traversable directory: its gen/ entry
/// is checked against the package-root rule, the stat fails, and the entry
/// is treated as source like any other — which then fails its own stat.
pub fn pkgmix() -> String {
  let dir = "build/pkgmix"
  fresh(dir)
  write(dir <> "/gleam.toml", "name = \"pkgmix\"\n")
  ensure(dir <> "/locked444")
  ensure(dir <> "/locked444/gen")
  write(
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
  let assert Ok(Nil) =
    simplifile.set_permissions_octal(dir <> "/locked444", 0o444)
  dir
}

/// Restores and removes the pkgmix tree.
pub fn clear_pkgmix() -> Nil {
  let assert Ok(Nil) =
    simplifile.set_permissions_octal("build/pkgmix/locked444", 0o755)
  remove(["build/pkgmix"])
  Nil
}

/// The directory whose symlink points back at itself: the walk records each
/// directory's fingerprint and skips the cycle instead of following it.
pub fn cycle() -> String {
  let dir = "build/cycle"
  fresh(dir)
  ensure(dir <> "/dir")
  write(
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
  let assert Ok(Nil) =
    simplifile.create_symlink(to: "..", from: dir <> "/dir/loop")
  dir
}

/// Removes the cycle directory.
pub fn clear_cycle() -> Nil {
  remove(["build/cycle"])
  Nil
}

/// The symlink target whose stat follows into a locked directory: the link
/// exists, but following it fails. The name keeps two tests' pairs apart.
pub fn expand_target(name: String) -> String {
  let locked = "build/locked-expand-" <> name
  let link = "build/expand-target-" <> name
  remove([locked, link])
  ensure(locked)
  write(locked <> "/inner.gleam", "pub fn inner() -> Int {\n  1\n}\n")
  let assert Ok(Nil) =
    simplifile.create_symlink(
      to: "locked-expand-" <> name <> "/inner.gleam",
      from: link,
    )
  lock(locked)
  link
}

/// Unlocks and removes the expand-target pair.
pub fn clear_expand_target(name: String) -> Nil {
  unlock("build/locked-expand-" <> name)
  remove([
    "build/expand-target-" <> name,
    "build/locked-expand-" <> name,
  ])
  Nil
}

/// The target with a component past the filesystem's name limit: its own stat
/// fails with too-long-name, while the ancestor stats for discovery stay
/// short and succeed.
pub fn long_name_target() -> String {
  let target = "build/long/" <> string.repeat("a", 300)
  fresh("build/long")
  target
}

/// Removes the too-long-name tree.
pub fn clear_long_name() -> Nil {
  remove(["build/long"])
  Nil
}
