//// The files of a package for the checks of texts: each file under the
//// root, also in hidden folders, except in the folders of outputs and of
//// dependencies that `skipped_folders` names. A link to a folder is not followed, so a circle cannot
//// happen. The tool does not read `.gitignore`, so the same folder gives
//// the same files with Git and without it.

import dream_quality/internal/files/skipped_folders.{
  type Place, Skipped, is_root_check_needed, is_skipped_folder, is_source_folder,
  load_gleam_toml_presence, load_place,
}
import gleam/list.{append, fold, length, map, sort, take}
import gleam/option.{type Option, None, Some}
import gleam/result.{try}
import gleam/string.{compare, split}
import simplifile.{
  type FileError, type FileType, Directory, Enoent, File, Symlink, file_info,
  file_info_type, is_file, link_info, read_directory,
}

/// The files that a walk found, as paths relative to the root, and each
/// folder that it could not read, with the reason.
pub type Walked {
  Walked(paths: List(String), unread: List(#(String, FileError)))
}

/// One entry of a folder: where it is, its path from the root, its name,
/// and whether it is in a source folder of the package.
type Entry {
  Entry(full: String, path: String, name: String, in_source: Bool)
}

/// A folder of the walk: where it is, its path from the root, and whether
/// it is in a source folder of the package.
type Folder {
  Folder(full: String, relative: String, in_source: Bool)
}

/// Walks the package from its root. The paths are in order.
pub fn walk_package(root: String) -> Walked {
  let walked = walk_folder(Folder(full: root, relative: "", in_source: False))
  Walked(..walked, paths: sort(walked.paths, compare))
}

/// Walks a path that a run names, relative to the root, when it is in a
/// folder that the walk of the package skips: a target is the choice of
/// the team for one run, so its files are read. The walk below it skips
/// those folders again. Any other path gives nothing here, because the
/// walk of the package has its files.
pub fn walk_named(root: String, path: String) -> Walked {
  case load_named_entry(root, path) {
    Ok(#(kind, place)) -> walk_named_entry(kind, place:, root:, path:)
    Error(unread) -> Walked([], [unread])
  }
}

/// What the named path is, or `None` when it is not there, and the place
/// of its folder. One look at the path comes first: when it can see the
/// path, it can see each folder above it too.
fn load_named_entry(
  root: String,
  path: String,
) -> Result(#(Option(FileType), Place), #(String, FileError)) {
  let full = root <> "/" <> path
  use kind <- try(load_named_kind(full))
  let segments = split(path, "/")
  let folders = case kind {
    Some(Directory) -> segments
    _ -> take(segments, length(segments) - 1)
  }
  use place <- try(load_place(root:, folders:))
  Ok(#(kind, place))
}

fn load_named_kind(
  full: String,
) -> Result(Option(FileType), #(String, FileError)) {
  case file_info(full) {
    Ok(info) -> Ok(Some(file_info_type(info)))
    Error(Enoent) -> Ok(None)
    Error(cause) -> Error(#(full, cause))
  }
}

/// A named folder or file in a folder that the walk skips gives its
/// files. Any other path gives nothing here: the walk of the package has
/// its files, or it is not there.
fn walk_named_entry(
  kind: Option(FileType),
  place place: Place,
  root root: String,
  path path: String,
) -> Walked {
  case kind, place {
    Some(Directory), Skipped(_) ->
      walk_folder(Folder(
        full: root <> "/" <> path,
        relative: path,
        in_source: False,
      ))
    Some(File), Skipped(_) -> Walked([path], [])
    _, _ -> Walked([], [])
  }
}

fn walk_folder(folder: Folder) -> Walked {
  case read_directory(at: folder.full) {
    Ok(entries) -> walk_entries(folder, entries)
    Error(cause) -> Walked([], [#(folder.full, cause)])
  }
}

/// The entries of a folder. When an entry is named `src`, `test` or
/// `dev`, the walk checks for a `gleam.toml` first; a check that fails is
/// an unread file, and the folder counts as no package root.
fn walk_entries(folder: Folder, entries: List(String)) -> Walked {
  let #(is_root, unread) = case
    is_root_check_needed(entries, folder.in_source)
  {
    False -> #(False, [])
    True -> load_root_presence(folder.full)
  }
  entries
  |> map(walk_entry(_, folder:, is_root:))
  |> fold(Walked([], unread), add_walked)
}

fn add_walked(total: Walked, walked: Walked) -> Walked {
  Walked(
    paths: append(total.paths, walked.paths),
    unread: append(total.unread, walked.unread),
  )
}

fn load_root_presence(folder: String) -> #(Bool, List(#(String, FileError))) {
  case load_gleam_toml_presence(folder) {
    Ok(is_root) -> #(is_root, [])
    Error(cause) -> #(False, [#(folder <> "/gleam.toml", cause)])
  }
}

fn walk_entry(
  name: String,
  folder folder: Folder,
  is_root is_root: Bool,
) -> Walked {
  let full = folder.full <> "/" <> name
  let in_source =
    is_source_folder(
      name,
      parent_in_source: folder.in_source,
      parent_is_root: is_root,
    )
  let entry =
    Entry(full:, path: join_relative(folder.relative, name), name:, in_source:)
  case link_info(full) {
    Ok(info) -> walk_kind(file_info_type(info), entry)
    Error(cause) -> Walked([], [#(full, cause)])
  }
}

/// A folder is walked, a link is read, and a file is a path. An entry
/// that is none of them, such as a FIFO, gives no path. An entry that the
/// walk cannot see any more is unread, with its cause.
fn walk_kind(kind: FileType, entry: Entry) -> Walked {
  case kind {
    Directory -> walk_child_folder(entry)
    Symlink -> walk_link(entry)
    File -> Walked([entry.path], [])
    _ -> Walked([], [])
  }
}

fn walk_child_folder(entry: Entry) -> Walked {
  case is_skipped_folder(entry.name, in_source: entry.in_source) {
    True -> Walked([], [])
    False ->
      walk_folder(Folder(
        full: entry.full,
        relative: entry.path,
        in_source: entry.in_source,
      ))
  }
}

/// A link to a file counts as the file. A link to a folder, or a link to
/// nothing, gives no file.
fn walk_link(entry: Entry) -> Walked {
  case is_file(entry.full) {
    Ok(True) -> Walked([entry.path], [])
    Ok(False) -> Walked([], [])
    Error(cause) -> Walked([], [#(entry.full, cause)])
  }
}

fn join_relative(relative: String, name: String) -> String {
  case relative {
    "" -> name
    _ -> relative <> "/" <> name
  }
}
