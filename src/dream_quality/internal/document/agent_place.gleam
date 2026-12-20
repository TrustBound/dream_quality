//// Where the section for agents is: the name of the package, which is in
//// its markers, and the command that checks the rules, run from the folder
//// of the file. The file can be outside the package, such as `../AGENTS.md`
//// at the root of a repository with more than one package.

import dream_quality/internal/syntax/shell.{serialize_shell_text}
import dream_quality/internal/system/failure.{
  type Failure, get_toml_text, load_text, parse_toml,
}
import gleam/list.{all, append, drop, first, fold, length, repeat, reverse}
import gleam/option.{None, Some}
import gleam/result.{try, unwrap}
import gleam/string.{contains, join, split, to_graphemes}

/// The command of the standards. The run does not know the module that
/// started it, so it gives the module that `init` and the hooks name by
/// default.
const check_command = "gleam run -m our_standards"

/// The name of the package in its `gleam.toml`. A package that has no
/// name there has the name of its folder.
pub fn load_package_name(root: String) -> Result(String, Failure) {
  let path = get_full_path(root) <> "/gleam.toml"
  use text <- try(load_text(path))
  use toml <- try(parse_toml(text, path:))
  use name <- try(get_toml_text(toml, key: ["name"], path:))
  case name {
    Some(name) -> Ok(name)
    None -> Ok(get_last_name(get_full_path(root)))
  }
}

/// The command that checks the rules, for a person or an agent in the
/// folder of the file at `path` under `root`.
pub fn get_check_command(root: String, path path: String) -> String {
  let package = get_segments(get_full_path(root))
  let file = get_segments(get_full_path(root) <> "/" <> path)
  case get_relative_path(from: reverse(drop(reverse(file), 1)), to: package) {
    "" -> check_command
    folder -> "cd " <> serialize_shell_folder(folder) <> " && " <> check_command
  }
}

/// The characters that a shell never reads in a path.
const plain_characters =
  "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_./-"

/// The folder as a shell reads it. A folder with any other character goes
/// in single quotes, and each single quote in it ends the quotes, adds an
/// escaped quote, and starts them again, so that an agent can copy the line
/// and run it.
fn serialize_shell_folder(folder: String) -> String {
  case all(to_graphemes(folder), contains(plain_characters, _)) {
    True -> folder
    False -> serialize_shell_text(folder)
  }
}

fn get_full_path(root: String) -> String {
  case root {
    "/" <> _ -> root
    _ -> get_current_folder() <> "/" <> root
  }
}

/// The last name of the path. The root folder `/` has none, so it is its
/// own name.
fn get_last_name(path: String) -> String {
  get_segments(path)
  |> reverse
  |> first
  |> unwrap(path)
}

/// The names of a full path, with `.` and `..` resolved.
fn get_segments(path: String) -> List(String) {
  split(path, "/")
  |> fold([], add_segment)
  |> reverse
}

fn add_segment(found: List(String), segment: String) -> List(String) {
  case segment, found {
    "", _ | ".", _ -> found
    "..", _ -> drop(found, 1)
    name, _ -> [name, ..found]
  }
}

/// The path from one folder to another, both as lists of names from the
/// root of the disk. The same folder gives an empty text.
fn get_relative_path(from from: List(String), to to: List(String)) -> String {
  case from, to {
    [first, ..from_rest], [other, ..to_rest] if first == other ->
      get_relative_path(from: from_rest, to: to_rest)
    _, _ -> join(append(repeat("..", length(from)), to), "/")
  }
}

@external(erlang, "dream_quality_main", "get_current_folder")
fn get_current_folder() -> String
