//// The path of a file under the root of the package. With the root `.`,
//// the path stays as it is, so that no message prints `./` before it.

import gleam/list.{drop, reverse}
import gleam/string.{join, split}

/// The path of `path` under `root`.
pub fn join_root(root: String, path: String) -> String {
  case root {
    "." -> path
    _ -> root <> "/" <> path
  }
}

/// The folder of a file: its path without the last name. A file with no
/// folder gives an empty text.
pub fn get_folder(file: String) -> String {
  split(file, "/")
  |> reverse
  |> drop(1)
  |> reverse
  |> join("/")
}
