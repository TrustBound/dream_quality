//// The folders that the tool never reads: the outputs of a build and the
//// dependencies. Each search for files uses this one list: the walk of
//// the Gleam files, the walk of the texts, and the targets of a run.
////
//// The source folders `src`, `test` and `dev` beside a `gleam.toml` are
//// code of the package at any depth: Gleam compiles each module in them,
//// so a folder such as `src/app/gen` is code, not output.

import gleam/list.{any, contains}
import gleam/pair.{new}
import gleam/result.{map_error, try}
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
pub fn is_root_check_needed(entries: List(String), in_source: Bool) -> Bool {
  !in_source && any(entries, contains(source_names, _))
}

/// Tells whether the folder holds a `gleam.toml`. A check that fails is
/// passed up, so the walk reports it.
pub fn load_gleam_toml_presence(folder: String) -> Result(Bool, FileError) {
  exists(filepath: folder <> "/gleam.toml", follow_links: False)
}

/// Loads the place of the folder at the end of `folders`, the names of
/// the folders from `root` down to it: it looks for the `gleam.toml` of
/// each folder whose name a package root gives a meaning.
/// Gives the `gleam.toml` that it could not check, with the cause, when
/// the place depends on it.
pub fn load_place(
  root root: String,
  folders folders: List(String),
) -> Result(Place, #(String, FileError)) {
  get_place_from(root, folders:, in_source: False)
}

fn get_place_from(
  folder: String,
  folders folders: List(String),
  in_source in_source: Bool,
) -> Result(Place, #(String, FileError)) {
  case folders {
    [] -> Ok(Read(in_source:))
    [name, ..rest] -> get_child_place(folder, name:, rest:, in_source:)
  }
}

fn get_child_place(
  folder: String,
  name name: String,
  rest rest: List(String),
  in_source in_source: Bool,
) -> Result(Place, #(String, FileError)) {
  case is_skipped_folder(name, in_source:) {
    True -> Ok(Skipped(name))
    False -> {
      use is_root <- try(load_root_presence(folder, name:, in_source:))
      get_place_from(
        folder <> "/" <> name,
        folders: rest,
        in_source: is_source_folder(
          name,
          parent_in_source: in_source,
          parent_is_root: is_root,
        ),
      )
    }
  }
}

/// Whether the folder is the root of a package, checked only when the
/// name is one that a root gives a meaning.
fn load_root_presence(
  folder: String,
  name name: String,
  in_source in_source: Bool,
) -> Result(Bool, #(String, FileError)) {
  case is_root_check_needed([name], in_source) {
    False -> Ok(False)
    True ->
      load_gleam_toml_presence(folder)
      |> map_error(new(folder <> "/gleam.toml", _))
  }
}

fn is_source_name_at_root(
  name: String,
  parent_is_root parent_is_root: Bool,
) -> Bool {
  parent_is_root && contains(source_names, name)
}
