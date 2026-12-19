//// The files of a run: the targets in their canonical form, and the Gleam
//// files that they expand to. A walk skips the folders of outputs and
//// dependencies that `skipped_folders` names, and hidden entries, and it
//// never follows a link to a directory. A path that cannot be read is a
//// diagnostic, and the walk goes on.

import dream_quality/internal/files/skipped_folders.{
  type Place, Read, is_root_check_needed, is_skipped_folder, is_source_folder,
  load_gleam_toml_presence, load_place,
}
import dream_quality/result.{type Diagnostic, Diagnostic}
import gleam/list.{append, filter, sort}
import gleam/option.{None}
import gleam/result.{map as map_result, try} as _
import gleam/string.{
  compare, drop_start, ends_with, join, length, split, starts_with,
}
import simplifile.{
  type FileError, type FileInfo, type FileType, Directory, Symlink,
  describe_error, exists, file_info, file_info_type, is_directory, link_info,
  read_directory,
}

/// The files a set of targets expands to, and what went wrong on the way.
pub type Expansion {
  Expansion(files: List(String), diagnostics: List(Diagnostic))
}

/// A directory walk so far: the files and the diagnostics.
type Walk {
  Walk(files: List(String), diagnostics: List(Diagnostic))
}

/// What an entry gets from its directory: whether the directory is in a
/// source folder of the package, and whether it holds a `gleam.toml`.
type Parent {
  Parent(in_source: Bool, is_root: Bool)
}

/// The type of an entry, after a link, and whether it was a link.
type Followed {
  Followed(kind: FileType, is_link: Bool)
}

/// The targets of a run in the package at `root`. A target that you name
/// is read, also inside a folder of outputs or dependencies; the walk
/// below it skips those folders, as every walk does.
pub fn load_target_files(
  targets: List(String),
  root root: String,
) -> Expansion {
  case targets {
    [] -> Expansion(files: [], diagnostics: [])
    [first, ..rest] -> {
      let here = load_files(first, root:)
      let others = load_target_files(rest, root:)
      Expansion(
        files: append(here.files, others.files),
        diagnostics: append(here.diagnostics, others.diagnostics),
      )
    }
  }
}

/// The canonical form of a target path: its segments without the empty ones
/// and the single dots, joined with slashes. "." stays ".", ".." stays, and
/// an absolute path keeps its leading slash.
pub fn get_canonical_path(path: String) -> String {
  let absolute = starts_with(path, "/")
  let segments =
    path
    |> split("/")
    |> filter(is_path_segment)
  case segments {
    [] -> get_empty_target(absolute)
    _ -> segments_to_path(absolute, segments)
  }
}

/// Expands one target path into the files it stands for. A file is itself,
/// a directory is walked from the place that it has in the package, and a
/// path that is neither is a diagnostic. The place comes first: a folder
/// under a source folder is code at any depth.
pub fn load_files(target: String, root root: String) -> Expansion {
  case load_target_in_source(target, root:) {
    Ok(in_source) -> load_present_files(target, in_source:)
    Error(#(path, cause)) ->
      Expansion(files: [], diagnostics: [create_read_diagnostic(path, cause)])
  }
}

pub fn create_read_diagnostic(target: String, cause: FileError) -> Diagnostic {
  Diagnostic(
    path: target,
    place: None,
    message: "could not read: " <> describe_error(cause),
  )
}

/// The path relative to the repo root: the root and its slash dropped from
/// the front. The root "." leaves the path as it is. Every linted path
/// starts with the root: discovery finds the root at the target or among its
/// ancestors, and every file is the target joined with walked entries, so
/// the strip always lands on the root's boundary.
pub fn get_repository_relative_path(root: String, path: String) -> String {
  case root {
    "." -> path
    _ -> drop_start(path, length(root) + 1)
  }
}

fn load_present_files(target: String, in_source in_source: Bool) -> Expansion {
  case exists(filepath: target, follow_links: False) {
    Error(cause) -> Expansion([], [create_read_diagnostic(target, cause)])
    Ok(False) ->
      Expansion([], [
        Diagnostic(path: target, place: None, message: "no such file or folder"),
      ])
    Ok(True) -> load_target_kind(target, in_source:)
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
    True -> "/" <> join(segments, "/")
    False -> join(segments, "/")
  }
}

/// A path that is there is a directory to walk or a file to lint. A link
/// to a place that it cannot see is a diagnostic carrying the path.
fn walk_target(target: String, in_source in_source: Bool) -> Expansion {
  let walk = walk_directory(target, in_source:)
  Expansion(files: walk.files, diagnostics: walk.diagnostics)
}

fn load_target_kind(target: String, in_source in_source: Bool) -> Expansion {
  case is_directory(target) {
    Ok(True) -> walk_target(target, in_source:)
    Ok(False) -> get_file(target)
    Error(cause) -> Expansion([], [create_read_diagnostic(target, cause)])
  }
}

/// An explicit file target is a Gleam file to lint. Any other file is a
/// text: the run reads it when a rule of texts names it, and else gives a
/// diagnostic.
fn get_file(target: String) -> Expansion {
  case ends_with(target, ".gleam") {
    True -> Expansion([target], [])
    False -> Expansion([], [])
  }
}

/// Walks a directory for Gleam source, skipping the folders of outputs
/// and dependencies, hidden entries, and anything that is not `.gleam`.
/// The files are sorted, so runs are deterministic. A directory that
/// cannot be read is a diagnostic carrying the path, and the walk moves
/// on. A link to a directory is not followed, so a circle cannot happen.
fn walk_directory(directory: String, in_source in_source: Bool) -> Walk {
  case read_directory(at: directory) {
    Error(cause) -> Walk([], [create_read_diagnostic(directory, cause)])
    Ok(entries) -> walk_entries(directory, entries, in_source:)
  }
}

/// The entries of one directory. When an entry is named `src`, `test` or
/// `dev`, the walk checks for a `gleam.toml` first. A root check that
/// fails is a diagnostic, and the walk treats the directory as not a root.
fn walk_entries(
  directory: String,
  entries: List(String),
  in_source in_source: Bool,
) -> Walk {
  case is_root_check_needed(entries, in_source) {
    False ->
      walk_sorted(
        directory,
        entries,
        parent: Parent(in_source:, is_root: False),
      )
    True -> walk_with_root_check(directory, entries)
  }
}

fn walk_with_root_check(directory: String, entries: List(String)) -> Walk {
  case load_gleam_toml_presence(directory) {
    Ok(is_root) ->
      walk_sorted(
        directory,
        entries,
        parent: Parent(in_source: False, is_root:),
      )
    Error(cause) -> {
      let diagnostic =
        create_read_diagnostic(get_entry_path(directory, "gleam.toml"), cause)
      let walk =
        walk_sorted(
          directory,
          entries,
          parent: Parent(in_source: False, is_root: False),
        )
      Walk(..walk, diagnostics: [diagnostic, ..walk.diagnostics])
    }
  }
}

fn walk_sorted(
  directory: String,
  entries: List(String),
  parent parent: Parent,
) -> Walk {
  let walked = add_entries(directory, entries, parent:, walk: Walk([], []))
  Walk(..walked, files: sort(walked.files, compare))
}

fn add_entries(
  directory: String,
  entries: List(String),
  parent parent: Parent,
  walk walk: Walk,
) -> Walk {
  case entries {
    [] -> walk
    [entry, ..rest] -> {
      let found = add_entry(directory, entry, parent:)
      add_entries(
        directory,
        rest,
        parent:,
        walk: Walk(
          files: append(walk.files, found.files),
          diagnostics: append(walk.diagnostics, found.diagnostics),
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

/// Whether a target directory is under a source folder of the package. A
/// target outside the root is not.
fn load_target_in_source(
  target: String,
  root root: String,
) -> Result(Bool, #(String, FileError)) {
  case is_outside_root(target, root:) {
    True -> Ok(False)
    False ->
      load_place(
        root:,
        folders: split(get_repository_relative_path(root, target), "/"),
      )
      |> map_result(is_in_source)
  }
}

fn is_in_source(place: Place) -> Bool {
  place == Read(in_source: True)
}

/// One entry of a directory: hidden entries and the folders of outputs
/// and dependencies are skipped by name, so a walk never reads inside
/// them; the rest is a directory to walk or a Gleam file to keep.
/// Whether the target is the root itself, or not under it.
fn is_outside_root(target: String, root root: String) -> Bool {
  target == root || is_not_under(target, root:)
}

fn is_not_under(target: String, root root: String) -> Bool {
  !starts_with(target, root <> "/") && root != "."
}

fn add_entry(directory: String, entry: String, parent parent: Parent) -> Walk {
  let in_source =
    is_source_folder(
      entry,
      parent_in_source: parent.in_source,
      parent_is_root: parent.is_root,
    )
  case is_skipped_entry(entry, in_source:) {
    True -> Walk([], [])
    False -> walk_entry(get_entry_path(directory, entry), entry, in_source:)
  }
}

/// Whether the walk skips the entry: it is hidden, or a skipped folder.
fn is_skipped_entry(entry: String, in_source in_source: Bool) -> Bool {
  starts_with(entry, ".") || is_skipped_folder(entry, in_source:)
}

/// A kept entry is a directory to walk or a Gleam file to keep. A link to
/// a directory gives nothing. A stat that fails is a diagnostic carrying
/// the entry's path, and the walk continues over the entries beside it.
fn walk_entry(path: String, entry: String, in_source in_source: Bool) -> Walk {
  case link_info(path) |> try(load_followed_type(_, path)) {
    Error(cause) -> Walk([], [create_read_diagnostic(path, cause)])
    Ok(Followed(Directory, False)) -> walk_directory(path, in_source:)
    Ok(Followed(Directory, True)) -> Walk([], [])
    Ok(_) -> Walk(get_gleam_file(path, entry), [])
  }
}

fn load_followed_type(
  info: FileInfo,
  path: String,
) -> Result(Followed, FileError) {
  case file_info_type(info) {
    Symlink -> file_info(path) |> map_result(create_link_target)
    kind -> Ok(Followed(kind, False))
  }
}

fn create_link_target(info: FileInfo) -> Followed {
  Followed(file_info_type(info), True)
}

fn get_gleam_file(path: String, entry: String) -> List(String) {
  case ends_with(entry, ".gleam") {
    True -> [path]
    False -> []
  }
}
