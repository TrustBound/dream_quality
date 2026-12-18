//// The folders that the tool never reads: the outputs of a build and the
//// dependencies. Each search for files uses this one list: the walk of
//// the Gleam files, the walk of the texts, and the targets of a run.
////
//// The source folders `src`, `test` and `dev` beside a `gleam.toml` are
//// code of the package at any depth: Gleam compiles each module in them,
//// so a folder such as `src/app/gen` is code, not output.

import gleam/list.{any, contains}
import gleam/result.{unwrap}
import simplifile.{type FileError, exists}

/// Where a folder of the package is: in a folder that the tool never
/// reads, which it names, or read, in a source folder or not.
pub type Place {
  Skipped(folder: String)
  Read(in_source: Bool)
}

/// The names of the folders of outputs and dependencies.
const skipped_names = [
  "build", "ebin", "gen", "_build", "deps", "node_modules", ".git",
]

/// The folders beside a `gleam.toml` whose files Gleam compiles.
const source_names = ["src", "test", "dev"]

/// Tells whether a walk skips the folder `name`. A folder under a source
/// folder of the package is code, so the walk enters it.
pub fn is_skipped_folder(name: String, in_source in_source: Bool) -> Bool {
  !in_source && contains(skipped_names, name)
}

/// Tells whether the folder `name` is in a source folder: its parent is,
/// or it is `src`, `test` or `dev` beside a `gleam.toml`.
pub fn is_source_folder(
  name: String,
  parent_in_source parent_in_source: Bool,
  parent_is_root parent_is_root: Bool,
) -> Bool {
  parent_in_source || is_source_name_at_root(name, parent_is_root:)
}

/// Tells whether a folder with these entries needs the check for a
/// `gleam.toml`: only a folder outside the source folders, with an entry
/// named `src`, `test` or `dev`.
pub fn needs_root_check(entries: List(String), in_source: Bool) -> Bool {
  !in_source && any(entries, contains(source_names, _))
}

/// Tells whether the folder holds a `gleam.toml`. A check that fails is
/// passed up, so the walk reports it.
pub fn load_gleam_toml_presence(folder: String) -> Result(Bool, FileError) {
  exists(filepath: folder <> "/gleam.toml", follow_links: False)
}

/// Gets the place of the folder at the end of `folders`, the names of the
/// folders from `root` down to it. A folder whose `gleam.toml` cannot be
/// checked counts as no package root.
pub fn get_place(root root: String, folders folders: List(String)) -> Place {
  get_place_from(root, folders:, in_source: False)
}

fn get_place_from(
  folder: String,
  folders folders: List(String),
  in_source in_source: Bool,
) -> Place {
  case folders {
    [] -> Read(in_source:)
    [name, ..rest] -> get_child_place(folder, name:, rest:, in_source:)
  }
}

fn get_child_place(
  folder: String,
  name name: String,
  rest rest: List(String),
  in_source in_source: Bool,
) -> Place {
  case is_skipped_folder(name, in_source:) {
    True -> Skipped(name)
    False ->
      get_place_from(
        folder <> "/" <> name,
        folders: rest,
        in_source: is_source_folder(
          name,
          parent_in_source: in_source,
          parent_is_root: needs_root_check([name], in_source)
            && is_root_folder(folder),
        ),
      )
  }
}

fn is_root_folder(folder: String) -> Bool {
  unwrap(load_gleam_toml_presence(folder), False)
}

fn is_source_name_at_root(
  name: String,
  parent_is_root parent_is_root: Bool,
) -> Bool {
  parent_is_root && contains(source_names, name)
}
