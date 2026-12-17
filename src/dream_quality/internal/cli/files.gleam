//// The files of a run: the targets in their canonical form, and the Gleam
//// files that they expand to. A walk skips build output, version control
//// and hidden entries, and it never follows a symlink cycle. A path that
//// cannot be read is a diagnostic, and the walk goes on.

import dream_quality/result.{type Diagnostic, Diagnostic}
import gleam/list
import gleam/option.{None}
import gleam/string
import simplifile

/// The files a set of targets expands to, and what went wrong on the way.
pub type Expansion {
  Expansion(files: List(String), diagnostics: List(Diagnostic))
}

/// A directory walk so far: the files, the diagnostics, and the directories
/// already walked.
type Walk {
  Walk(files: List(String), diagnostics: List(Diagnostic), stamps: List(Stamp))
}

/// The directories a walk never enters: build artifacts and version
/// control, not source.
const skipped_directories = ["build", "ebin", "gen", "_build", ".git", "deps"]

pub fn get_target_files(targets: List(String)) -> Expansion {
  case targets {
    [] -> Expansion(files: [], diagnostics: [])
    [first, ..rest] -> {
      let here = get_files(first)
      let others = get_target_files(rest)
      Expansion(
        files: list.append(here.files, others.files),
        diagnostics: list.append(here.diagnostics, others.diagnostics),
      )
    }
  }
}

/// The canonical form of a target path: its segments without the empty ones
/// and the single dots, joined with slashes. "." stays ".", ".." stays, and
/// an absolute path keeps its leading slash.
pub fn get_canonical_path(path: String) -> String {
  let absolute = string.starts_with(path, "/")
  let segments =
    path
    |> string.split("/")
    |> list.filter(is_path_segment)
  case segments {
    [] -> get_empty_target(absolute)
    _ -> segments_to_path(absolute, segments)
  }
}

fn is_path_segment(segment: String) -> Bool {
  segment != "" && segment != "."
}

fn get_empty_target(absolute: Bool) -> String {
  case absolute {
    True -> "/"
    False -> "."
  }
}

fn segments_to_path(absolute: Bool, segments: List(String)) -> String {
  case absolute {
    True -> "/" <> string.join(segments, "/")
    False -> string.join(segments, "/")
  }
}

/// Expands one target path into the files it stands for. A file is itself,
/// a directory is walked, and a path that is neither is a diagnostic.
pub fn get_files(target: String) -> Expansion {
  case simplifile.exists(filepath: target, follow_links: False) {
    Error(cause) -> Expansion([], [create_read_diagnostic(target, cause)])
    Ok(False) ->
      Expansion([], [
        Diagnostic(path: target, place: None, message: "no such file or folder"),
      ])
    Ok(True) -> get_existing_files(target)
  }
}

/// A path that exists is a directory to walk or a file to lint; a stat that
/// fails is a diagnostic carrying the path.
fn get_existing_files(target: String) -> Expansion {
  case simplifile.is_directory(target) {
    Ok(True) -> {
      let walk = walk_directory(target, [])
      Expansion(files: walk.files, diagnostics: walk.diagnostics)
    }
    Ok(False) -> get_file(target)
    Error(cause) -> Expansion([], [create_read_diagnostic(target, cause)])
  }
}

/// An explicit file target is a Gleam file to lint or a diagnostic: the tool
/// lints Gleam source, and a file named otherwise is not linted.
fn get_file(target: String) -> Expansion {
  case string.ends_with(target, ".gleam") {
    True -> Expansion([target], [])
    False ->
      Expansion([], [
        Diagnostic(path: target, place: None, message: "not a Gleam file"),
      ])
  }
}

pub fn create_read_diagnostic(
  target: String,
  cause: simplifile.FileError,
) -> Diagnostic {
  Diagnostic(
    path: target,
    place: None,
    message: "could not read: " <> simplifile.describe_error(cause),
  )
}

/// A walked directory's fingerprint: the device and inode its stat reports.
/// Two paths with the same fingerprint are the same directory; walking it
/// twice would follow a symlink cycle forever.
type Stamp {
  Stamp(device: Int, inode: Int)
}

fn get_stamp(info: simplifile.FileInfo) -> Stamp {
  Stamp(device: info.dev, inode: info.inode)
}

/// Walks a directory for Gleam source, skipping the build artifacts, the
/// version control, hidden entries, and anything that is not `.gleam`. The
/// files are sorted, so runs are deterministic. A directory that cannot be
/// read is a diagnostic carrying the path, and the walk moves on to the next
/// target. The stamps are the directories already walked in this run: a
/// directory whose stamp appears again is a symlink cycle, and the walk
/// skips it.
fn walk_directory(directory: String, stamps: List(Stamp)) -> Walk {
  case simplifile.read_directory(at: directory) {
    Error(cause) -> Walk([], [create_read_diagnostic(directory, cause)], stamps)
    Ok(entries) -> walk_entries(directory, entries, stamps)
  }
}

/// The entries of one directory, each a file or a directory to walk. The
/// build artifacts are skipped only at a package root, so the root check
/// runs once, and only when an entry has an artifact name. A root check that
/// fails is a diagnostic, and the walk treats the directory as not a root.
fn walk_entries(
  directory directory: String,
  entries entries: List(String),
  stamps stamps: List(Stamp),
) -> Walk {
  case list.any(entries, list.contains(skipped_directories, _)) {
    False -> walk_sorted(directory, entries, False, Walk([], [], stamps))
    True -> walk_with_root_check(directory, entries, stamps)
  }
}

fn walk_with_root_check(
  directory directory: String,
  entries entries: List(String),
  stamps stamps: List(Stamp),
) -> Walk {
  case is_package_root(directory) {
    Ok(is_root) ->
      walk_sorted(directory, entries, is_root, Walk([], [], stamps))
    Error(cause) -> {
      let diagnostic =
        create_read_diagnostic(get_entry_path(directory, "gleam.toml"), cause)
      walk_sorted(directory, entries, False, Walk([], [diagnostic], stamps))
    }
  }
}

fn walk_sorted(
  directory directory: String,
  entries entries: List(String),
  is_root is_root: Bool,
  walk walk: Walk,
) -> Walk {
  let walked = add_entries(directory, entries, is_root, walk)
  Walk(..walked, files: list.sort(walked.files, string.compare))
}

fn add_entries(
  directory directory: String,
  entries entries: List(String),
  is_root is_root: Bool,
  walk walk: Walk,
) -> Walk {
  case entries {
    [] -> walk
    [entry, ..rest] -> {
      let found = add_entry(directory, entry, is_root, walk.stamps)
      add_entries(
        directory,
        rest,
        is_root,
        Walk(
          files: list.append(walk.files, found.files),
          diagnostics: list.append(walk.diagnostics, found.diagnostics),
          stamps: found.stamps,
        ),
      )
    }
  }
}

/// An entry's path: the directory joined with the entry, except that the
/// repo root "." contributes no prefix, so the config's excludes, which are
/// relative to the repo root, match walked paths too.
fn get_entry_path(directory: String, entry: String) -> String {
  case directory {
    "." -> entry
    _ -> directory <> "/" <> entry
  }
}

/// One entry of a directory: a subdirectory to walk, a Gleam file to keep,
/// and everything else dropped. Hidden entries are skipped anywhere. The
/// build artifacts are skipped only at a package root, where build, ebin,
/// gen, _build, and deps are the package's own artifacts; a directory with
/// an artifact name elsewhere is source like any other.
fn add_entry(
  directory directory: String,
  entry entry: String,
  is_root is_root: Bool,
  stamps stamps: List(Stamp),
) -> Walk {
  case
    string.starts_with(entry, ".")
    || { is_root && list.contains(skipped_directories, entry) }
  {
    True -> Walk([], [], stamps)
    False -> walk_entry(get_entry_path(directory, entry), entry, stamps)
  }
}

/// Whether the directory holds a gleam.toml. A check that fails is passed
/// up, so the walk reports it instead of guessing.
fn is_package_root(directory: String) -> Result(Bool, simplifile.FileError) {
  simplifile.exists(filepath: directory <> "/gleam.toml", follow_links: False)
}

/// A kept entry is a directory to walk or a Gleam file to keep; a stat that
/// fails is a diagnostic carrying the entry's path, and the walk continues
/// over the entries beside it.
fn walk_entry(
  path path: String,
  entry entry: String,
  stamps stamps: List(Stamp),
) -> Walk {
  case simplifile.file_info(path) {
    Error(cause) -> Walk([], [create_read_diagnostic(path, cause)], stamps)
    Ok(info) -> walk_entry_info(path, entry, info, stamps)
  }
}

fn walk_entry_info(
  path path: String,
  entry entry: String,
  info info: simplifile.FileInfo,
  stamps stamps: List(Stamp),
) -> Walk {
  case simplifile.file_info_type(info) {
    simplifile.Directory -> walk_subdirectory(path, get_stamp(info), stamps)
    _ -> Walk(get_gleam_file(path, entry), [], stamps)
  }
}

/// The subdirectory joins the walk unless its fingerprint says it was
/// already walked through another path: that is a symlink cycle, and the
/// walk skips it instead of following it forever.
fn walk_subdirectory(
  path path: String,
  stamp stamp: Stamp,
  stamps stamps: List(Stamp),
) -> Walk {
  case list.contains(stamps, stamp) {
    True -> Walk([], [], stamps)
    False -> walk_directory(path, [stamp, ..stamps])
  }
}

fn get_gleam_file(path: String, entry: String) -> List(String) {
  case string.ends_with(entry, ".gleam") {
    True -> [path]
    False -> []
  }
}

/// The path relative to the repo root: the root and its slash dropped from
/// the front. The root "." leaves the path as it is. Every linted path
/// starts with the root: discovery finds the root at the target or among its
/// ancestors, and every file is the target joined with walked entries, so
/// the strip always lands on the root's boundary.
pub fn get_repo_relative_path(root: String, path: String) -> String {
  case root {
    "." -> path
    _ -> string.drop_start(path, string.length(root) + 1)
  }
}
