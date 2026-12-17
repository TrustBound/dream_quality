//// The files of a package for the checks of texts: each file under the
//// root, also in hidden folders, except in the folders of outputs and of
//// dependencies. A link to a folder is not followed, so a circle cannot
//// happen. The tool does not read `.gitignore`, so the same folder gives
//// the same files with Git and without it.

import gleam/list.{append, contains, fold, map, sort}
import gleam/result.{map as map_result, unwrap}
import gleam/string.{compare}
import simplifile.{
  type FileError, type FileType, Directory, File, Other, Symlink, file_info_type,
  is_file, link_info, read_directory,
}

/// The folders that a walk never enters, at any depth: outputs and
/// dependencies.
const never_folders = [
  "build", "ebin", "gen", "_build", "deps", "node_modules", ".git",
]

/// The files that a walk found, as paths relative to the root, and each
/// folder that it could not read, with the reason.
pub type Walked {
  Walked(paths: List(String), unread: List(#(String, FileError)))
}

/// One entry of a folder: where it is, its path from the root, and its
/// name.
type Entry {
  Entry(full: String, path: String, name: String)
}

/// Walks the package from its root. The paths are in order.
pub fn walk_package(root: String) -> Walked {
  let walked = walk_folder(root, relative: "")
  Walked(..walked, paths: sort(walked.paths, compare))
}

fn walk_folder(folder: String, relative relative: String) -> Walked {
  case read_directory(at: folder) {
    Ok(entries) ->
      entries
      |> map(walk_entry(_, folder:, relative:))
      |> fold(Walked([], []), add_walked)
    Error(cause) -> Walked([], [#(folder, cause)])
  }
}

fn add_walked(total: Walked, walked: Walked) -> Walked {
  Walked(
    paths: append(total.paths, walked.paths),
    unread: append(total.unread, walked.unread),
  )
}

fn walk_entry(
  name: String,
  folder folder: String,
  relative relative: String,
) -> Walked {
  let full = folder <> "/" <> name
  let entry = Entry(full:, path: join_relative(relative, name), name:)
  link_info(full)
  |> map_result(file_info_type)
  |> unwrap(Other)
  |> walk_kind(entry)
}

/// A folder is walked, a link is read, and a file is a path. An entry
/// that is none of them, such as a FIFO, or that the walk cannot see any
/// more, gives no path.
fn walk_kind(kind: FileType, entry: Entry) -> Walked {
  case kind {
    Directory -> walk_child_folder(entry)
    Symlink -> walk_link(entry)
    File -> Walked([entry.path], [])
    _ -> Walked([], [])
  }
}

fn walk_child_folder(entry: Entry) -> Walked {
  case contains(never_folders, entry.name) {
    True -> Walked([], [])
    False -> walk_folder(entry.full, relative: entry.path)
  }
}

/// A link to a file counts as the file. A link to a folder, or a link to
/// nothing, gives no file.
fn walk_link(entry: Entry) -> Walked {
  case is_file(entry.full) |> unwrap(False) {
    True -> Walked([entry.path], [])
    False -> Walked([], [])
  }
}

fn join_relative(relative: String, name: String) -> String {
  case relative {
    "" -> name
    _ -> relative <> "/" <> name
  }
}
